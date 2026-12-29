import 'assistant_strings.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'assistant_config.dart';
import 'assistant_controller.dart';
import 'assistant_models.dart';

const recordingLimit = 25;

enum VoiceStage {
  idle,
  permission,
  recording,
  transcribing,
  synthesizing,
  playing,
  paused,
  stopping,
}

abstract interface class VoiceSession {
  Future<bool> permission();
  Future<void> start(VoidCallback interrupted);
  Stream<double> get levels;
  Future<VoiceClip> stop();
  Future<Duration?> load(SpeechAudio audio, VoidCallback failed);
  Stream<Duration> get position;
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration at);
  Future<void> close();
}

// Each operation owns its own files, so a late cleanup cannot erase a new clip.
class DeviceVoiceSession implements VoiceSession {
  AudioRecorder? _mic;
  AudioPlayer? _player;
  File? _file;
  StreamSubscription<RecordState>? _input;
  StreamSubscription<PlayerException>? _errors;
  bool _closed = false;
  static final _active = <String>{};

  static Future<Directory> _directory() async {
    final root = await getTemporaryDirectory();
    return Directory('${root.path}/kuber-ai').create(recursive: true);
  }

  static Future<void> cleanStaleFiles() async {
    try {
      await for (final entry in (await _directory()).list(followLinks: false)) {
        if (entry is File &&
            entry.path.endsWith('.wav') &&
            !_active.contains(entry.path)) {
          await entry.delete();
        }
      }
    } catch (_) {
      // Cache unavailable or already purged. Retry at the next opening.
    }
  }

  Future<File> _newFile() async {
    final directory = await _directory();
    if (_closed) throw const AssistantFailure(FailureCode.cancelled);
    final file = _file = File(
      '${directory.path}/${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    _active.add(file.path);
    return file;
  }

  @override
  Future<bool> permission() => (_mic = AudioRecorder()).hasPermission();

  @override
  Future<void> start(VoidCallback interrupted) async {
    final file = await _newFile();
    final mic = _mic!;
    _input = mic.onStateChanged().listen((state) {
      if (state != RecordState.record) interrupted();
    }, onError: (Object _) => interrupted());
    await mic.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: file.path,
    );
  }

  @override
  Stream<double> get levels => _mic!
      .onAmplitudeChanged(const Duration(milliseconds: 120))
      .map((sample) => ((sample.current + 55) / 55).clamp(0.0, 1.0).toDouble());

  @override
  Future<VoiceClip> stop() async {
    await _input?.cancel();
    if (await _mic!.stop() == null) throw const FormatException();
    final file = _file!;
    try {
      // Android's WAV encoder may finish one buffer beyond the timer.
      const limit = 44 + 25 * 32000;
      final bytes = await file
          .openRead(0, limit)
          .fold<BytesBuilder>(
            BytesBuilder(copy: false),
            (out, part) => out..add(part),
          );
      final wav = bytes.takeBytes();
      if (wav.length == limit && String.fromCharCodes(wav, 36, 40) == 'data') {
        ByteData.sublistView(wav)
          ..setUint32(4, limit - 8, Endian.little)
          ..setUint32(40, limit - 44, Endian.little);
      }
      return VoiceClip(wav);
    } finally {
      await _delete();
    }
  }

  @override
  Future<Duration?> load(SpeechAudio audio, VoidCallback failed) async {
    final file = await _newFile();
    await file.writeAsBytes(audio.wav, flush: true);
    if (_closed) {
      if (await file.exists()) await file.delete();
      throw const AssistantFailure(FailureCode.cancelled);
    }
    final player = _player = AudioPlayer();
    _errors = player.errorStream.listen((_) => failed());
    return player.setFilePath(file.path);
  }

  @override
  Stream<Duration> get position => _player!.positionStream;
  @override
  Future<void> play() => _player!.play();
  @override
  Future<void> pause() => _player!.pause();
  @override
  Future<void> seek(Duration at) => _player!.seek(at);

  Future<void> _delete() async {
    final file = _file;
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } finally {
      _active.remove(file.path);
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    try {
      await Future.wait([
        if (_input != null) _input!.cancel(),
        if (_errors != null) _errors!.cancel(),
        if (_player != null) _player!.dispose(),
        if (_mic != null) _mic!.dispose(),
      ]);
    } finally {
      await _delete();
    }
  }
}

/// The gateway validates 16-bit PCM. Skip optional WAV chunks, then sample
/// a bounded number of points per bar, even for a long reply.
List<double> speechPeaks(Uint8List wav) {
  final data = ByteData.sublistView(wav);
  for (int offset = 12; offset + 8 <= wav.length;) {
    final length = data.getUint32(offset + 4, Endian.little);
    final start = offset + 8;
    if (start + length > wav.length) break;
    if (String.fromCharCodes(wav, offset, offset + 4) == 'data') {
      const count = 64;
      final samples = length ~/ 2;
      final step = 1 + samples ~/ (count * 512);
      return List.generate(count, (i) {
        final end = (i + 1) * samples ~/ count;
        var peak = 0;
        for (int j = i * samples ~/ count; j < end; j += step) {
          final value = data.getInt16(start + 2 * j, Endian.little).abs();
          if (value > peak) peak = value;
        }
        return peak / 32768;
      });
    }
    offset = start + length + length % 2;
  }
  return const [];
}

class AssistantVoice extends ChangeNotifier {
  AssistantVoice(this.chat, {this.create = DeviceVoiceSession.new});
  final AssistantController chat;
  final VoiceSession Function() create;
  VoiceSession? _session;
  Timer? _timer;
  int seconds = 0;
  Duration duration = Duration.zero;
  Stream<Duration>? positions;
  List<double> peaks = const [];
  Stream<double>? levels;
  String? error;
  VoiceStage stage = VoiceStage.idle;
  bool get busy => stage != VoiceStage.idle;
  bool get _ready =>
      !busy &&
      chat.stage == AssistantStage.ready &&
      !chat.coolingDown &&
      !_disposed;
  bool _disposed = false;
  ({String text, String language, SpeechAudio audio})? _cached;
  void forget() => _cached = null;

  void _show(VoiceStage value) {
    if (_disposed) return;
    stage = value;
    notifyListeners();
  }

  Future<void> record() async {
    if (!_ready) return;
    chat.dismissNotice();
    error = null;
    seconds = 0;
    final session = _session = create();
    _show(VoiceStage.permission);
    try {
      final allowed = await session.permission();
      if (_session != session) return;
      if (!allowed) {
        error = chat.language.index == 0
            ? 'Microphone permission denied. Allow microphone access in Android settings or type your message.'
            : chat.language.tr('permission');
        await cancel();
        return;
      }
      await session.start(() {
        if (session == _session && stage == VoiceStage.recording) {
          error = chat.language.index == 0
              ? 'Recording interrupted. Try recording again.'
              : chat.language.tr('clipError');
          unawaited(cancel());
        }
      });
      if (session != _session) return;
      levels = session.levels;
      _show(VoiceStage.recording);
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        seconds = timer.tick;
        if (seconds >= recordingLimit) {
          unawaited(transcribe());
        } else {
          notifyListeners();
        }
      });
    } catch (_) {
      if (session != _session) return;
      error = chat.language.index == 0
          ? 'Could not start recording. Check the microphone or type your message.'
          : chat.language.tr('clipError');
      await cancel();
    }
  }

  Transcript? transcript;
  Future<void> transcribe() async {
    if (stage != VoiceStage.recording) return;
    final session = _session!;
    _timer?.cancel();
    levels = null;
    _show(VoiceStage.transcribing);
    try {
      final clip = await session.stop();
      if (_session != session) return;
      final result = await chat.device.transport.transcribe(
        clip,
        chat.detect ? AssistantLanguage.detectSpeech : chat.language.code,
      );
      if (_session == session) transcript = result;
    } catch (e) {
      if (_session != session) return;
      if (e is AssistantFailure) {
        chat.noteFailure(e);
      } else {
        error = chat.language.index == 0
            ? 'Could not read the recording. Record again or use the keyboard.'
            : chat.language.tr('clipError');
      }
    } finally {
      if (_session == session) await _finish();
    }
  }

  Future<void> listen(String text, {String? code}) async {
    if (!_ready || text.trim().isEmpty || text.length > 1000) return;
    chat.dismissNotice();
    error = null;
    final session = _session = create();
    final language = code ?? chat.language.code;
    _show(VoiceStage.synthesizing);
    try {
      final cached = _cached;
      final audio =
          cached != null && cached.text == text && cached.language == language
          ? cached.audio
          : await chat.device.transport.speak(text, language);
      if (session != _session) return;
      _cached = (text: text, language: language, audio: audio);
      final length = await session.load(audio, () => _playbackError(session));
      if (session != _session) return;
      peaks = speechPeaks(audio.wav);
      duration = length ?? Duration.zero;
      positions = session.position;
      await _play(session);
    } catch (e) {
      if (session != _session) return;
      if (e is AssistantFailure) {
        chat.noteFailure(e);
        await _finish();
      } else {
        _playbackError(session);
      }
    }
  }

  void _playbackError(VoiceSession session) {
    if (_session != session) return;
    error = chat.language.index == 0
        ? 'Playback failed. Your text is still available.'
        : chat.language.tr('clipError');
    unawaited(cancel());
  }

  Future<void> _play(VoiceSession session) async {
    _show(VoiceStage.playing);
    try {
      await session.play();
      if (_session == session && stage == VoiceStage.playing) await _finish();
    } catch (_) {
      _playbackError(session);
    }
  }

  Future<void> seek(double fraction) async {
    final session = _session;
    if (session == null ||
        (stage != VoiceStage.playing && stage != VoiceStage.paused))
      return;
    try {
      await session.seek(duration * fraction.clamp(0.0, 1.0));
    } catch (_) {
      _playbackError(session);
    }
  }

  Future<void> togglePause() async {
    final session = _session;
    if (session == null) return;
    if (stage == VoiceStage.paused) {
      await _play(session);
    } else if (stage == VoiceStage.playing) {
      _show(VoiceStage.paused);
      try {
        await session.pause();
      } catch (_) {
        _playbackError(session);
      }
    }
  }

  Future<void> cancel() async {
    if (_session == null) return;
    if (chat.device.enabled) chat.device.transport.cancel();
    transcript = null;
    await _finish();
  }

  Future<void> _finish() async {
    final session = _session;
    _session = null;
    _timer?.cancel();
    levels = null;
    positions = null;
    peaks = const [];
    duration = Duration.zero;
    _show(VoiceStage.stopping);
    try {
      await session?.close();
    } catch (_) {
      error = chat.language.index == 0
          ? 'Could not finish audio cleanup. Reopen Kuber AI to retry.'
          : chat.language.tr('clipError');
    }
    _show(VoiceStage.idle);
  }

  @override
  void dispose() {
    _disposed = true;
    forget();
    unawaited(cancel());
    super.dispose();
  }
}
