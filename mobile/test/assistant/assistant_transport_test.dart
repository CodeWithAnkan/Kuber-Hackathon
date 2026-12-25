import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';

import 'demo_fixture.dart';

class _Fake implements AssistantTransport {
  @override
  Future<String> demoCode() async => syntheticDemoCode;
  bool cancelled = false;
  @override
  Future<AssistantSession> redeemSession(String accessCode) async =>
      AssistantSession('synthetic', DateTime.utc(2026, 12, 25, 0, 15));
  @override
  Future<void> revokeSession() async {}
  @override
  Future<Transcript> transcribe(VoiceClip clip, String language) async =>
      const Transcript('stt', 'Tea twenty', null);
  @override
  Future<AssistantReply> chat(ChatTurn request) async => AssistantReply(
    'chat',
    AssistantMessage(
      null,
      calls: [
        const AssistantToolCall(
          'call1',
          'get_month_summary',
          '{"month":"2026-12"}',
        ),
      ],
    ),
    'tool_calls',
  );
  @override
  Future<SpeechAudio> speak(String text, String language) async =>
      SpeechAudio('speak', Uint8List(0));
  @override
  void cancel() {
    cancelled = true;
  }
}

void main() {
  test('code lookup is an anonymous GET and rejects unexpected data', () async {
    for (final value in [
      {'accessCode': syntheticDemoCode},
      {'accessCode': 'private'},
      {'accessCode': syntheticDemoCode, 'extra': true},
    ]) {
      final client = HttpAssistantTransport(
        AssistantConfig.resolve(enabled: true)!,
        session: () => null,
        createClient: () => MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/demo-code');
          expect(request.followRedirects, isFalse);
          expect(request.headers.containsKey('authorization'), isFalse);
          expect(request.body, isEmpty);
          return http.Response(
            jsonEncode(value),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      if (value.length == 1 && value['accessCode'] == syntheticDemoCode) {
        expect(await client.demoCode(), syntheticDemoCode);
      } else {
        await expectLater(client.demoCode(), throwsA(isA<AssistantFailure>()));
      }
    }
  });
  test(
    'all operations share one renewal, including concurrent speech',
    () async {
      int count = 0;
      final pending = Completer<void>();
      final transport = RenewingTransport(_Fake(), () => null, () {
        count++;
        return pending.future;
      }, DateTime.now);
      final a = transport.speak('hi', 'en-IN');
      final b = transport.transcribe(VoiceClip(Uint8List(1)), 'en-IN');
      final c = transport.chat(
        ChatTurn('id', 'en-IN', [const UserMessage('hi')]),
      );
      expect(count, 1);
      pending.complete();
      await Future.wait<Object>([a, b, c]);
      expect(count, 1);
    },
  );
  test('only a matching Kuber 401 permits one recovery', () async {
    for (final status in [401, 403, 429, 502, 504, 503, 0]) {
      var count = 0, renewals = 0;
      final current = AssistantSession(
        'test',
        DateTime.now().add(const Duration(minutes: 10)),
      );
      final raw = HttpAssistantTransport(
        AssistantConfig.resolve(enabled: true)!,
        session: () => current,
        createClient: () => MockClient((r) async {
          count++;
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'AUTH_REQUIRED',
                'requestId': status == 0 ? 'wrong' : 'id',
              },
            }),
            status == 0 ? 401 : status,
            headers: {'content-type': 'application/json', 'x-request-id': 'id'},
          );
        }),
      );
      final client = RenewingTransport(raw, () => current, () async {
        renewals++;
      }, DateTime.now);
      await expectLater(
        client.speak('hi', 'en-IN'),
        throwsA(isA<AssistantFailure>()),
      );
      expect(count, status == 401 ? 2 : 1);
      expect(renewals, status == 401 ? 1 : 0);
    }
  });
  test('Render is the default origin and build settings are overridable', () {
    const configured = String.fromEnvironment(
      'AI_PROXY_URL',
      defaultValue: 'https://kuber-assistant-gateway.onrender.com',
    );
    const enabled = bool.fromEnvironment('KUBER_AI_ENABLED');
    expect(
      AssistantConfig.resolve()?.origin,
      enabled ? Uri.parse(configured) : null,
    );
    expect(
      AssistantConfig.resolve(enabled: true)?.origin,
      Uri.parse(configured),
    );
    expect(AssistantConfig.resolve(enabled: false), isNull);
  });
  test('off by default and requires a clean HTTPS origin', () {
    expect(
      AssistantConfig.resolve(enabled: false, url: 'https://demo.invalid'),
      isNull,
    );
    for (final url in [
      '',
      'http://localhost',
      'https://abc@demo.invalid',
      'https://demo.invalid/x',
      'https://demo.invalid/?a=b',
      'https://demo.invalid/#x',
    ]) {
      expect(AssistantConfig.resolve(enabled: true, url: url), isNull);
    }
    expect(
      AssistantConfig.resolve(
        enabled: true,
        url: 'https://demo.invalid',
      )?.origin.host,
      'demo.invalid',
    );
  });
  test(
    'controller fake preserves nullable content and serialized tool arguments',
    () async {
      final fake = _Fake();
      final messages = <ChatMessage>[const UserMessage('Total?')];
      final turn = ChatTurn('t1', 'en-IN', messages);
      messages.clear();
      expect(turn.messages, hasLength(1));
      final reply = await fake.chat(turn);
      final continuation = ChatTurn('t1', 'en-IN', [
        ...turn.messages,
        reply.assistantMessage,
        const AssistantToolResult.denied('call1'),
      ]);
      final json = jsonDecode(jsonEncode(continuation));
      expect(json['messages'][1]['content'], isNull);
      expect(
        json['messages'][1]['tool_calls'][0]['function']['arguments'],
        '{"month":"2026-12"}',
      );
      expect(json['messages'][2]['tool_call_id'], 'call1');
      fake.cancel();
      expect(fake.cancelled, isTrue);
    },
  );
  test('voice data is copied and immutable', () {
    final bytes = Uint8List.fromList([1]);
    final clip = VoiceClip(bytes);
    bytes[0] = 2;
    expect(clip.wav.first, 1);
    expect(() => clip.wav[0] = 3, throwsUnsupportedError);
  });
}
