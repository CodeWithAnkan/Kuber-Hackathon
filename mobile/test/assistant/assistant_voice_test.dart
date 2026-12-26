import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_screen.dart';
import 'package:kuberai_mobile/assistant/assistant_voice.dart';
import 'package:kuberai_mobile/carbon.dart';

import 'assistant_controller_test.dart' show TestStore;
import 'assistant_languages_test.dart' show wav;

class FakeAudio implements VoiceSession {
  bool allowed = true, failed = false;
  int started = 0, closed = 0, played = 0, stopped = 0;
  Completer<void>? playback;
  VoidCallback? interrupt;
  @override
  Future<bool> permission() async => allowed;
  @override
  Future<void> start(VoidCallback interrupted) async {
    interrupt = interrupted;
    started++;
  }

  @override
  Stream<double> get levels => const Stream.empty();
  @override
  Future<VoiceClip> stop() async {
    stopped++;
    return VoiceClip(wav());
  }

  @override
  Future<Duration?> load(SpeechAudio audio, VoidCallback failed) async {
    if (this.failed) throw StateError('player');
    return const Duration(seconds: 3);
  }

  @override
  Stream<Duration> get position => const Stream.empty();
  @override
  Future<void> play() {
    played++;
    playback = Completer<void>();
    return playback!.future;
  }

  @override
  Future<void> pause() async {
    playback?.complete();
    playback = null;
  }

  @override
  Future<void> close() async {
    closed++;
    await pause();
  }
}

void main() {
  late FakeAudio audio;
  late AssistantController chat;
  late AssistantVoice voice;
  late List<Map> speech, turns;
  late List<String> recordings;
  int status = 200;
  Future<void> setup() async {
    audio = FakeAudio();
    final store = TestStore();
    final config = AssistantConfig.resolve(
      enabled: true,
      url: 'https://test.invalid',
    )!;
    speech = [];
    turns = [];
    recordings = [];
    status = 200;
    chat = AssistantController(
      config,
      preferences: store,
      device: AssistantDevice(
        config,
        storage: store,
        createClient: () => MockClient((request) async {
          http.Response json(Object data) => http.Response.bytes(
            utf8.encode(jsonEncode(data)),
            200,
            headers: {'content-type': 'application/json'},
          );
          if (request.url.path.endsWith('/session'))
            return json({'accessToken': 'token', 'expiresIn': 900});
          if (request.headers['authorization'] != 'Bearer token')
            throw StateError('missing bearer');
          if (request.url.path.endsWith('/transcribe')) {
            recordings.add(latin1.decode(request.bodyBytes));
            if (status != 200) return http.Response('', status);
            return json({
              'requestId': 't',
              'languageCode': 'bn-IN',
              'transcript': 'চা ২০',
            });
          }
          final data = jsonDecode(utf8.decode(request.bodyBytes));
          if (request.url.path.endsWith('/speak')) {
            speech.add(data);
            if (status != 200) return http.Response('', status);
            return http.Response.bytes(
              wav(),
              200,
              headers: {'content-type': 'audio/wav', 'x-request-id': 's'},
            );
          }
          turns.add(data);
          return json({
            'requestId': 'chat',
            'assistantMessage': {'role': 'assistant', 'content': 'चाय'},
            'finishReason': 'stop',
          });
        }),
      ),
    );
    await chat.load();
    await chat.enable(consentGranted: true);
    voice = AssistantVoice(chat, create: () => audio);
  }

  bool ownedByScreen = false;
  tearDown(() {
    voice.dispose();
    if (!ownedByScreen) chat.dispose();
    ownedByScreen = false;
  });
  test('permission denial and recording interruption never upload', () async {
    await setup();
    audio.allowed = false;
    await voice.record();
    expect(voice.error, contains('permission'));
    expect(audio.started, 0);
    audio.allowed = true;
    await voice.record();
    audio.interrupt!();
    await Future<void>.delayed(Duration.zero);
    expect(audio.closed, 2);
    expect(recordings, isEmpty);
    expect(voice.busy, isFalse);
  });
  testWidgets('automatic 25 second stop only transcribes and releases audio', (
    tester,
  ) async {
    await setup();
    await chat.setDetection(false);
    await chat.setLanguage(AssistantLanguage.hindi);
    await voice.record();
    await tester.pump(const Duration(seconds: 25));
    for (var i = 0; i < 30 && voice.busy; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(voice.stage, VoiceStage.idle, reason: chat.notice ?? voice.error);
    expect(recordings, hasLength(1), reason: chat.notice ?? voice.error);
    expect(recordings.single, contains('hi-IN'));
    expect(audio.stopped, 1);
    expect(audio.closed, 1);
    expect(voice.transcript?.transcript, 'চা ২০');
    expect(turns, isEmpty);
    expect(chat.language, AssistantLanguage.hindi);
  });
  test(
    'transcription and playback failures release sessions without retries',
    () async {
      await setup();
      status = 402;
      await voice.record();
      await voice.transcribe();
      expect(chat.notice, contains('allowance'));
      expect(audio.closed, 1);
      expect(recordings, hasLength(1));
      status = 503;
      await voice.listen('hello');
      expect(chat.notice, contains('unavailable'));
      expect(speech, hasLength(1));
      status = 200;
      audio.failed = true;
      await voice.listen('hello');
      await Future<void>.delayed(Duration.zero);
      expect(voice.error, contains('Playback'));
      expect(audio.closed, 3);
    },
  );
  test(
    'one active operation, pause, stop and cached replay by language',
    () async {
      await setup();
      await chat.setLanguage(AssistantLanguage.bengali);
      final first = voice.listen('চা');
      await voice.record();
      await voice.listen('duplicate');
      await Future<void>.delayed(Duration.zero);
      expect(audio.started, 0);
      expect(audio.played, 1);
      expect(speech.single, {'language': 'bn-IN', 'text': 'চা'});
      await voice.togglePause();
      await first;
      expect(voice.stage, VoiceStage.paused);
      final resume = voice.togglePause();
      await voice.cancel();
      await resume;
      final again = voice.listen('চা');
      await Future<void>.delayed(Duration.zero);
      await voice.cancel();
      await again;
      expect(audio.played, 3);
      expect(speech, hasLength(1));
      await chat.setLanguage(AssistantLanguage.english);
      final english = voice.listen('চা');
      await Future<void>.delayed(Duration.zero);
      await voice.cancel();
      await english;
      expect(speech.last['language'], 'en-IN');
      expect(audio.closed, 3);
    },
  );
  testWidgets(
    'cancel, edit transcript, explicit send, read aloud and background stop',
    (tester) async {
      await setup();
      ownedByScreen = true;
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: AssistantScreen(
            config: chat.config,
            create: () => chat,
            audio: () => audio,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.byTooltip('Voice input'));
      await tap(find.text('Record'));
      await tap(find.text('Cancel'));
      expect(recordings, isEmpty);
      await tap(find.byTooltip('Voice input'));
      await tap(find.text('Record'));
      await tap(find.text('Stop'));
      expect(recordings.single, contains('unknown'));
      expect(turns, isEmpty);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'চা ২০',
      );
      await tester.enterText(find.byType(TextField), 'চা ৩০');
      await tap(find.text('Review message'));
      expect(turns, isEmpty);
      await tap(find.text('Confirm & send'));
      expect(turns.single['messages'].single['content'], 'চা 30');
      expect(speech, isEmpty);
      await tap(find.text('Listen'));
      expect(speech, isEmpty);
      await tap(find.text('Play'));
      expect(speech.single['text'], 'चाय');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      expect(audio.closed, 3);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
