import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'assistant_config.dart';
import 'assistant_intent.dart' show unsafeReply, safeTranslation;
import 'assistant_strings.dart';
import 'assistant_models.dart';
import 'assistant_tools.dart';
import 'insights.dart';
import 'deep_analysis.dart';
import 'dictation.dart';

/// AssistantDevice owns the session and supplies a renewing transport.
abstract interface class AssistantTransport {
  Future<CoachTicket> coach();
  String get documentKey;
  Future<Map<String, dynamic>> uploadDocument(Uint8List bytes, String mime);
  Future<Map<String, dynamic>> readDocument(String id, {bool results = false});
  Future<List<Map<String, dynamic>>> analyseSavings(DeepAnalysisReview review);
  Future<VoiceProposal> dictate(
    VoiceClip clip,
    String language, {
    required bool expense,
  });
  Future<Assessment> assess(
    FinancialSnapshot snapshot, {
    String language = 'en-IN',
  });
  Future<InsightTopic?> intent(String question, String language);
  Future<String> discuss(
    Assessment result,
    String language, {
    String? question,
    List<DiscussionTurn> history = const [],
  });
  Future<AssistantSession> redeemSession(String deviceSecret);
  Future<void> revokeSession();
  Future<Transcript> transcribe(VoiceClip clip, String language);
  Future<AssistantReply> chat(ChatTurn request);
  Future<String> translate(String text, String source, String target);
  Future<SpeechAudio> speak(String text, String language);
  void cancel();
}

/// Only an authenticated gateway's pre-provider rejection permits replay.
/// Every other failure needs a new user action. Never renew to sign out.
final class RenewingTransport implements AssistantTransport {
  RenewingTransport(this.inner, this.current, this.renew, this.now);
  @override
  String get documentKey => inner.documentKey;

  @override
  Future<Map<String, dynamic>> uploadDocument(Uint8List bytes, String mime) =>
      _protected(() => inner.uploadDocument(bytes, mime));
  @override
  Future<Map<String, dynamic>> readDocument(
    String id, {
    bool results = false,
  }) => _protected(() => inner.readDocument(id, results: results));
  @override
  Future<List<Map<String, dynamic>>> analyseSavings(
    DeepAnalysisReview review,
  ) => _protected(() => inner.analyseSavings(review));
  final AssistantTransport inner;
  final AssistantSession? Function() current;
  final Future<void> Function() renew;
  final DateTime Function() now;
  Future<void>? _pending;
  @override
  Future<CoachTicket> coach() => _protected(inner.coach);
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
  Future<VoiceProposal> dictate(
    VoiceClip clip,
    String language, {
    required bool expense,
  }) => _protected(() => inner.dictate(clip, language, expense: expense));
  @override
  Future<Assessment> assess(
    FinancialSnapshot snapshot, {
    String language = 'en-IN',
  }) => _protected(() => inner.assess(snapshot, language: language));
  @override
  Future<InsightTopic?> intent(String question, String language) =>
      _protected(() => inner.intent(question, language));
  @override
  Future<String> discuss(
    Assessment result,
    String language, {
    String? question,
    List<DiscussionTurn> history = const [],
  }) => _protected(
    () => inner.discuss(result, language, question: question, history: history),
  );
  @override
  Future<AssistantReply> chat(ChatTurn turn) =>
      _protected(() => inner.chat(turn));
  @override
  Future<Transcript> transcribe(VoiceClip clip, String language) =>
      _protected(() => inner.transcribe(clip, language));
  @override
  Future<String> translate(String text, String source, String target) =>
      _protected(() => inner.translate(text, source, target));
  @override
  Future<SpeechAudio> speak(String text, String language) =>
      _protected(() => inner.speak(text, language));
  @override
  Future<AssistantSession> redeemSession(String deviceSecret) =>
      inner.redeemSession(deviceSecret);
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
  @override
  String get documentKey => 'kuber.ai.pending.v1.${config.origin.origin}';
  final AssistantSession? Function() session;
  final http.Client Function() createClient;
  final DateTime Function() now;
  final _active = <Completer<void>>{};

  @override
  Future<CoachTicket> coach() async =>
      CoachTicket.parse(await _request('coach', body: const {}));

  @override
  void cancel() {
    for (final stop in _active) {
      if (!stop.isCompleted) stop.complete();
    }
  }

  @override
  Future<AssistantSession> redeemSession(String deviceSecret) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(deviceSecret)) throw _invalid;
    final start = now().toUtc();
    final data = await _request(
      'session',
      body: {'deviceSecret': deviceSecret},
    );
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
  Future<VoiceProposal> dictate(
    VoiceClip clip,
    String language, {
    required bool expense,
  }) async {
    if (language != AssistantLanguage.detectSpeech) _checkLanguage(language);
    _checkWav(clip.wav, recording: true);
    final today = now();
    final data = await _request(
      'dictate',
      clip: clip,
      body: {'language': language, 'kind': expense ? 'expense' : 'bill'},
    );
    _required(data['requestId']);
    if (language != AssistantLanguage.detectSpeech &&
        data['languageCode'] != language)
      throw _bad;
    return VoiceProposal.parse(data, today, expense: expense);
  }

  @override
  Future<Assessment> assess(
    FinancialSnapshot snapshot, {
    String language = 'en-IN',
  }) async {
    _checkLanguage(language);
    final data = await _request(
      'insights/assess',
      body: {...snapshot.toJson(), 'language': language},
    );
    _required(data['requestId']);
    return Assessment.parse(snapshot, data);
  }

  @override
  Future<InsightTopic?> intent(String question, String language) async {
    _checkLanguage(language);
    if (question.trim().isEmpty || question.length > 400) throw _invalid;
    final data = await _request(
      'insights/intent',
      body: {'question': question, 'language': language},
    );
    _required(data['requestId']);
    if (data['topic'] == 'none') return null;
    return InsightTopic.values.firstWhere(
      (t) => t.name == data['topic'],
      orElse: () => throw _bad,
    );
  }

  @override
  Future<String> discuss(
    Assessment result,
    String language, {
    String? question,
    List<DiscussionTurn> history = const [],
  }) async {
    _checkLanguage(language);
    if (question != null && (question.trim().isEmpty || question.length > 400))
      throw _invalid;
    final data = await _request(
      'insights/discuss',
      body: {
        'language': language,
        'snapshot': result.snapshot.toJson(),
        'assessment': result.toJson(),
        if (history.isNotEmpty)
          'history': [
            for (final h in history.skip(
              history.length > 3 ? history.length - 3 : 0,
            ))
              {if (h.question != null) 'question': h.question, 'text': h.text},
          ],
        if (question != null) 'question': question,
      },
    );
    _required(data['requestId']);
    final text = _required(data['text']);
    bool safe(String value) =>
        value.length <= 600 &&
        !RegExp(
          r"\b(?:i|we|i['’]ve|we['’]ve|kuber|app|already|just|successfully|have|has|was|been) recorded\b",
          caseSensitive: false,
        ).hasMatch(value) &&
        !unsafeReply(
          value.replaceAll(
            RegExp(
              r'\b(?:the |your |this )?recorded (?:monthly |category )?(?:budget|spending|expenses|limit|bills|purchases|figures|data|amounts|transactions)\b',
              caseSensitive: false,
            ),
            'ledger details',
          ),
        ) &&
        !RegExp(
          r'\b(?:INR|rupees?|guaranteed|lakh|crore|thousand|hundred|million|percent)\b',
          caseSensitive: false,
        ).hasMatch(value) &&
        !RegExp(
          r'[\p{N}\p{Sc}%\u202a-\u202e\u2066-\u2069]|https?:',
          unicode: true,
          caseSensitive: false,
        ).hasMatch(value);
    if (data['snapshotId'] != result.snapshot.id || !safe(text)) throw _bad;
    final selected = AssistantLanguage.fromCode(language)!;
    if (!selected.matchesScript(text)) {
      if (selected == AssistantLanguage.english ||
          !AssistantLanguage.english.matchesScript(text) ||
          !safeTranslation(text))
        throw _bad;
      // Only the vetted qualitative explanation can be sent for translation.
      final translated = await translate(text, 'en-IN', language);
      if (!safe(translated) || !selected.matchesScript(translated)) throw _bad;
      return translated;
    }
    return text;
  }

  @override
  Future<AssistantReply> chat(ChatTurn request) async {
    _checkLanguage(request.language);
    if (request.messages.isEmpty) throw _invalid;
    if (request.messages.length > maxMessages) throw _large;
    final accept = _checkContext(request, now());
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
    accept(parsed);
    return AssistantReply(
      id,
      AssistantMessage(null, calls: [parsed]),
      'tool_calls',
    );
  }

  @override
  Future<String> translate(String text, String source, String target) async {
    if (source != 'auto') _checkLanguage(source);
    _checkLanguage(target);
    if (text.trim().isEmpty || text.length > 1000 || source == target)
      throw _invalid;
    final data = await _request(
      'translate',
      body: {'text': text, 'source': source, 'target': target},
    );
    _required(data['requestId']);
    final result = _required(data['text']);
    if (result.length > 1000 || data['target'] != target) throw _invalid;
    return result;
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

  @override
  Future<Map<String, dynamic>> uploadDocument(Uint8List bytes, String mime) {
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) throw _large;
    if (mime != 'image/png' && mime != 'image/jpeg') throw _invalid;
    return _request(
      'documents',
      body: {'consent': 'true'},
      image: bytes,
      mime: mime,
    );
  }

  @override
  Future<Map<String, dynamic>> readDocument(String id, {bool results = false}) {
    if (!RegExp(r'^[a-f0-9-]{36}$').hasMatch(id)) throw _invalid;
    return _request(
      'documents/$id' + (results ? '/results' : ''),
      method: 'GET',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> analyseSavings(
    DeepAnalysisReview review,
  ) async {
    final data = await _request(
      'insights/deep-analysis',
      body: review.payload(),
    );
    final rows = data['strategies'];
    if (rows is! List ||
        rows.length != 2 ||
        rows.any((e) => e is! Map<String, dynamic>))
      throw _bad;
    return rows.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> _request(
    String route, {
    Map<String, Object?>? body,
    VoiceClip? clip,
    String method = 'POST',
    Uint8List? image,
    String? mime,
  }) async {
    final url = config.origin.resolve('/api/v1/$route');
    final stop = Completer<void>();
    final http.BaseRequest request;
    if (image != null) {
      request =
          http.AbortableMultipartRequest('POST', url, abortTrigger: stop.future)
            ..fields.addAll(body!.cast<String, String>())
            ..files.add(
              http.MultipartFile.fromBytes(
                'file',
                image,
                filename: mime == 'image/png' ? 'image.png' : 'image.jpg',
                contentType: http.MediaType.parse(mime!),
              ),
            );
    } else if (clip != null) {
      request =
          http.AbortableMultipartRequest('POST', url, abortTrigger: stop.future)
            ..fields.addAll(body!.cast<String, String>())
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
        method,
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
    if (route != 'session') {
      final auth = session();
      if (auth == null || !auth.expiresAt.isAfter(now()))
        throw const AssistantFailure(FailureCode.authRequired);
      request.headers['authorization'] = 'Bearer ' + auth.accessToken;
    }
    final client = createClient();
    _active.add(stop);
    try {
      final result =
          await Future.any([
            _send(client, request, route),
            stop.future.then<Map<String, dynamic>>((_) {
              throw const AssistantFailure(FailureCode.cancelled);
            }),
          ]).timeout(
            Duration(
              seconds: route == 'chat'
                  ? 30
                  : route == 'translate'
                  ? 9
                  : 20,
            ),
          );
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
    final limit = audio ? 6 * 1024 * 1024 : 128 * 1024;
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

/// Only the current reviewed text and its paired calls may leave this device.
/// Return a validator for the next provider call, including the final-round cap.
void Function(AssistantToolCall) _checkContext(ChatTurn turn, DateTime today) {
  final messages = turn.messages;
  final first = messages.first;
  if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(turn.turnId) ||
      first is! UserMessage ||
      first.content.trim().isEmpty)
    throw _invalid;
  final ids = <String>{}, signatures = <String>{};
  final pending = <String, AssistantToolCall>{};
  var rounds = 0;
  void add(AssistantToolCall call, AssistantFailure failure) {
    try {
      final args = validateTool(call, today);
      if (!ids.add(call.id) || !signatures.add(toolSignature(call, args)))
        throw failure;
      pending[call.id] = call;
    } on FormatException {
      throw failure;
    }
  }

  for (final message in messages.skip(1)) {
    if (message is AssistantMessage) {
      if (pending.isNotEmpty || message.calls.isEmpty) throw _invalid;
      if (++rounds > maxToolRounds ||
          ids.length + message.calls.length > maxToolCalls)
        throw _large;
      for (final call in message.calls) {
        add(call, _invalid);
      }
    } else if (message is AssistantToolResult) {
      final call = pending.remove(message.callId);
      if (call == null || !message.matches(turn.turnId, call)) throw _invalid;
    } else {
      throw _invalid;
    }
  }
  if (pending.isNotEmpty) throw _invalid;
  return (call) {
    if (rounds >= maxToolRounds ||
        ids.length >= maxToolCalls ||
        messages.length + 2 > maxMessages)
      throw _bad;
    add(call, _bad);
  };
}

const _invalid = AssistantFailure(FailureCode.validation);

/// Ephemeral SDK input. Never store this with the assistant conversation.
final class CoachTicket {
  CoachTicket._(this.fields);
  final Map<String, Object> fields;
  factory CoachTicket.parse(Map<String, dynamic> data) {
    final url = _required(data['url']);
    final uri = Uri.tryParse(url);
    final version = data['version'];
    if (url.length > 8192 ||
        uri == null ||
        !RegExp(r'^wss://[a-z0-9.-]+\.sarvam\.ai/').hasMatch(url) ||
        uri.hasFragment ||
        uri.userInfo.isNotEmpty ||
        version is! int ||
        version <= 0)
      throw _bad;
    String id(String field) {
      final value = _required(data[field]);
      if (!RegExp(r'^[a-zA-Z0-9_.:-]{1,160}$').hasMatch(value)) throw _bad;
      return value;
    }

    return CoachTicket._(
      Map.unmodifiable({
        for (final key in ['org_id', 'workspace_id', 'app_id', 'reference_id'])
          key: id(key),
        'version': version,
        'url': url,
        'user_identifier': id('requestId'),
      }),
    );
  }
}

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
