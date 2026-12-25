import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'assistant_config.dart';
import 'assistant_models.dart';
import 'assistant_tools.dart';

/// One instance per controller. The credential provider is injected by the host.
/// The controller persists the returned session and clears it on disable/revoke.
abstract interface class AssistantTransport {
  Future<String> demoCode();
  Future<AssistantSession> redeemSession(String accessCode);
  Future<void> revokeSession();
  Future<Transcript> transcribe(VoiceClip clip, String language);
  Future<AssistantReply> chat(ChatTurn request);
  Future<SpeechAudio> speak(String text, String language);
  void cancel();
}

/// Only an authenticated gateway's pre-provider rejection permits replay.
/// Every other failure needs a new user action. Never renew to sign out.
final class RenewingTransport implements AssistantTransport {
  RenewingTransport(this.inner, this.current, this.renew, this.now);
  final AssistantTransport inner;
  @override
  Future<String> demoCode() => inner.demoCode();
  final AssistantSession? Function() current;
  final Future<void> Function() renew;
  final DateTime Function() now;
  Future<void>? _pending;
  int _generation = 0;

  Future<T> _protected<T>(Future<T> Function() send) async {
    final generation = _generation;
    final initial = current();
    if (initial != null &&
        initial.expiresAt.isAfter(now().add(const Duration(seconds: 5)))) {
      try {
        return await send();
      } on AssistantFailure catch (error) {
        if (error.code != FailureCode.authRequired) rethrow;
      }
    }
    void checkActive() {
      if (generation != _generation)
        throw const AssistantFailure(FailureCode.cancelled);
    }

    checkActive();
    if (identical(initial, current())) {
      await (_pending ??= renew().whenComplete(() {
        if (generation == _generation) _pending = null;
      }));
    }
    checkActive();
    return send();
  }

  @override
  Future<AssistantReply> chat(ChatTurn turn) =>
      _protected(() => inner.chat(turn));
  @override
  Future<Transcript> transcribe(VoiceClip clip, String language) =>
      _protected(() => inner.transcribe(clip, language));
  @override
  Future<SpeechAudio> speak(String text, String language) =>
      _protected(() => inner.speak(text, language));
  @override
  Future<AssistantSession> redeemSession(String code) =>
      inner.redeemSession(code);
  @override
  Future<void> revokeSession() => inner.revokeSession();
  @override
  void cancel() {
    _generation++;
    _pending = null;
    inner.cancel();
  }
}

/// Each call owns its client. The host supplies the active session in memory
/// after consent and controls when a reviewed transcript is sent to chat.
final class HttpAssistantTransport implements AssistantTransport {
  HttpAssistantTransport(
    this.config, {
    required this.session,
    this.createClient = http.Client.new,
    this.now = DateTime.now,
  });
  final AssistantConfig config;
  final AssistantSession? Function() session;
  final http.Client Function() createClient;
  final DateTime Function() now;
  final _active = <Completer<void>>{};

  @override
  void cancel() {
    for (final stop in _active) {
      if (!stop.isCompleted) stop.complete();
    }
  }

  @override
  Future<String> demoCode() async {
    final data = await _request('demo-code');
    final code = data['accessCode'];
    if (data.length != 1 ||
        code is! String ||
        !RegExp(r'^KUBER-[A-Z0-9-]{4,24}$').hasMatch(code))
      throw _bad;
    return code;
  }

  @override
  Future<AssistantSession> redeemSession(String accessCode) async {
    if (accessCode.isEmpty || accessCode.length > 256) throw _invalid;
    final start = now().toUtc();
    final data = await _request('session', body: {'accessCode': accessCode});
    if (data['expiresIn'] != 900) throw _bad;
    final token = _required(data['accessToken']);
    if (!RegExp(r'^[a-zA-Z0-9._~-]+$').hasMatch(token)) throw _bad;
    return AssistantSession(token, start.add(const Duration(seconds: 900)));
  }

  @override
  Future<void> revokeSession() async {
    await _request('revoke');
  }

  @override
  Future<Transcript> transcribe(VoiceClip clip, String language) async {
    if (language != AssistantLanguage.detectSpeech) _checkLanguage(language);
    _checkWav(clip.wav, recording: true);
    final data = await _request(
      'transcribe',
      clip: clip,
      body: {'language': language},
    );
    final languageCode = data['languageCode'];
    final probability = data['languageProbability'];
    if (!data.containsKey('languageCode') ||
        (languageCode != null &&
            (languageCode is! String ||
                !RegExp(r'^[a-z]{2,3}-[A-Z]{2}$').hasMatch(languageCode))) ||
        (probability != null &&
            (probability is! num || probability < 0 || probability > 1)))
      throw _bad;
    return Transcript(
      _required(data['requestId']),
      _required(data['transcript']),
      languageCode as String?,
      languageProbability: (probability as num?)?.toDouble(),
    );
  }

  @override
  Future<AssistantReply> chat(ChatTurn request) async {
    _checkLanguage(request.language);
    if (request.messages.isEmpty) throw _invalid;
    if (request.messages.length > maxMessages) throw _large;
    final data = await _request('chat', body: request.toJson());
    final id = _required(data['requestId']);
    final message = data['assistantMessage'];
    if (message is! Map<String, dynamic> || message['role'] != 'assistant')
      throw _bad;
    final reason = data['finishReason'];
    final calls = message['tool_calls'];
    if (reason == 'stop' && calls == null) {
      return AssistantReply(
        id,
        AssistantMessage(_required(message['content'])),
        'stop',
      );
    }
    if (reason != 'tool_calls' || calls is! List || calls.length != 1)
      throw _bad;
    final call = calls.single;
    if (call is! Map || call['type'] != 'function' || call['function'] is! Map)
      throw _bad;
    final fn = call['function'] as Map;
    final parsed = AssistantToolCall(
      _required(call['id']),
      _required(fn['name']),
      _required(fn['arguments']),
    );
    try {
      validateTool(parsed, now());
    } on FormatException {
      throw _bad;
    }
    return AssistantReply(
      id,
      AssistantMessage(null, calls: [parsed]),
      'tool_calls',
    );
  }

  @override
  Future<SpeechAudio> speak(String text, String language) async {
    _checkLanguage(language);
    if (text.trim().isEmpty || text.length > 1000) throw _invalid;
    final data = await _request(
      'speak',
      body: {'text': text, 'language': language},
    );
    return SpeechAudio(_required(data['requestId']), data['wav'] as Uint8List);
  }

  Future<Map<String, dynamic>> _request(
    String route, {
    Map<String, Object?>? body,
    VoiceClip? clip,
  }) async {
    final url = config.origin.resolve('/api/v1/$route');
    final stop = Completer<void>();
    final http.BaseRequest request;
    if (clip != null) {
      request =
          http.AbortableMultipartRequest('POST', url, abortTrigger: stop.future)
            ..fields['language'] = body!['language'] as String
            ..files.add(
              http.MultipartFile.fromBytes(
                'file',
                clip.wav,
                filename: 'clip.wav',
                contentType: http.MediaType('audio', 'wav'),
              ),
            );
    } else {
      final json = http.AbortableRequest(
        route == 'demo-code' ? 'GET' : 'POST',
        url,
        abortTrigger: stop.future,
      );
      if (body != null) {
        json.headers['content-type'] = 'application/json; charset=utf-8';
        json.bodyBytes = utf8.encode(jsonEncode(body));
        if (json.bodyBytes.length > maxTextBytes) throw _large;
      }
      request = json;
    }
    request.followRedirects = false;
    if (route != 'session' && route != 'demo-code') {
      final auth = session();
      if (auth == null || !auth.expiresAt.isAfter(now()))
        throw const AssistantFailure(FailureCode.authRequired);
      request.headers['authorization'] = 'Bearer ' + auth.accessToken;
    }
    final client = createClient();
    _active.add(stop);
    try {
      final result = await Future.any([
        _send(client, request, route),
        stop.future.then<Map<String, dynamic>>((_) {
          throw const AssistantFailure(FailureCode.cancelled);
        }),
      ]).timeout(Duration(seconds: route == 'chat' ? 30 : 20));
      return result;
    } on TimeoutException {
      if (!stop.isCompleted) stop.complete();
      throw const AssistantFailure(FailureCode.timeout);
    } on http.ClientException {
      throw AssistantFailure(
        stop.isCompleted ? FailureCode.cancelled : FailureCode.offline,
      );
    } on FormatException {
      throw _bad;
    } finally {
      _active.remove(stop);
      client.close();
    }
  }

  Future<Map<String, dynamic>> _send(
    http.Client client,
    http.BaseRequest request,
    String route,
  ) async {
    final r = await client.send(request);
    if (r.statusCode != (route == 'revoke' ? 204 : 200)) {
      // Reject intermediary 401s. Only Kuber's auth middleware emits this
      // envelope before the provider is called.
      if (r.statusCode == 401) {
        final id = r.headers['x-request-id'];
        if (id == null ||
            id.isEmpty ||
            r.headers['content-type']?.split(';').first != 'application/json')
          throw _bad;
        final buffer = BytesBuilder();
        await for (final part in r.stream) {
          if (buffer.length + part.length > 2048) throw _bad;
          buffer.add(part);
        }
        final data = jsonDecode(utf8.decode(buffer.takeBytes()));
        final error = data is Map ? data['error'] : null;
        if (error is! Map ||
            error['code'] != 'AUTH_REQUIRED' ||
            error['requestId'] != id)
          throw _bad;
      }
      final code = switch (r.statusCode) {
        400 => FailureCode.validation,
        401 => FailureCode.authRequired,
        402 => FailureCode.quotaExhausted,
        403 => FailureCode.forbidden,
        413 => FailureCode.tooLarge,
        429 => FailureCode.rateLimited,
        504 => FailureCode.timeout,
        500 || 503 => FailureCode.unavailable,
        _ => FailureCode.upstreamBadResponse,
      };
      final seconds = int.tryParse(r.headers['retry-after'] ?? '');
      throw AssistantFailure(
        code,
        requestId: r.headers['x-request-id'],
        retryAfter: seconds != null && seconds >= 0 && seconds <= 86400
            ? Duration(seconds: seconds)
            : null,
        retryable: [429, 503, 504].contains(r.statusCode),
      );
    }
    if (route == 'revoke') return {};
    final audio = route == 'speak';
    final type = r.headers['content-type']
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    if (type != (audio ? 'audio/wav' : 'application/json')) throw _bad;
    final limit = route == 'demo-code'
        ? 256
        : audio
        ? 6 * 1024 * 1024
        : 128 * 1024;
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in r.stream) {
      if (buffer.length + chunk.length > limit) throw _large;
      buffer.add(chunk);
    }
    final bytes = buffer.takeBytes();
    if (audio) {
      _checkWav(bytes, recording: false);
      return {'requestId': r.headers['x-request-id'], 'wav': bytes};
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, dynamic>) throw _bad;
    return data;
  }
}

const _invalid = AssistantFailure(FailureCode.validation);
const _bad = AssistantFailure(FailureCode.upstreamBadResponse);
const _large = AssistantFailure(FailureCode.tooLarge);

String _required(Object? value) {
  if (value is! String || value.trim().isEmpty) throw _bad;
  return value;
}

void _checkLanguage(String code) {
  if (AssistantLanguage.fromCode(code) == null) throw _invalid;
}

// Walk RIFF chunks so metadata cannot disguise the actual recording duration.
void _checkWav(Uint8List bytes, {required bool recording}) {
  final error = recording ? _invalid : _bad;
  if (recording && bytes.length > 2 * 1024 * 1024) throw _large;
  final view = ByteData.sublistView(bytes);
  int u32(int offset) => view.getUint32(offset, Endian.little);
  int u16(int offset) => view.getUint16(offset, Endian.little);
  String tag(int offset) => String.fromCharCodes(bytes, offset, offset + 4);
  if (bytes.length < 44 ||
      tag(0) != 'RIFF' ||
      tag(8) != 'WAVE' ||
      u32(4) != bytes.length - 8)
    throw error;
  var format = false, audio = false;
  for (int pos = 12; pos < bytes.length;) {
    if (bytes.length - pos < 8) throw error;
    final length = u32(pos + 4), start = pos + 8;
    final next = start + length + (length % 2);
    if (next > bytes.length) throw error;
    if (tag(pos) == 'fmt ') {
      if (format || length < 16 || u16(start) != 1 || u16(start + 14) != 16)
        throw error;
      if (recording &&
          (u16(start + 2) != 1 ||
              u32(start + 4) != 16000 ||
              u32(start + 8) != 32000 ||
              u16(start + 12) != 2))
        throw error;
      format = true;
    } else if (tag(pos) == 'data') {
      if (audio || !format || length == 0 || length.isOdd) throw error;
      if (recording && length > 25 * 32000) throw _large;
      audio = true;
    }
    pos = next;
  }
  if (!audio) throw error;
}
