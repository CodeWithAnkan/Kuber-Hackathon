import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';
import 'package:kuberai_mobile/assistant/insights.dart';
import 'package:kuberai_mobile/assistant/dictation.dart';
import 'package:kuberai_mobile/assistant/deep_analysis.dart';

class _Fake implements AssistantTransport {
  @override
  Future<CoachTicket> coach() => throw UnimplementedError();
  @override
  String get documentKey => 'test';
  @override
  Future<Map<String, dynamic>> uploadDocument(Uint8List bytes, String mime) =>
      throw UnimplementedError();
  @override
  Future<Map<String, dynamic>> readDocument(
    String id, {
    bool results = false,
  }) => throw UnimplementedError();
  @override
  Future<List<Map<String, dynamic>>> analyseSavings(
    DeepAnalysisReview review,
  ) => throw UnimplementedError();
  @override
  Future<VoiceProposal> dictate(
    VoiceClip clip,
    String language, {
    required bool expense,
  }) => throw UnimplementedError();
  @override
  Future<Assessment> assess(
    FinancialSnapshot snapshot, {
    String language = 'en-IN',
  }) => throw UnimplementedError();
  @override
  Future<InsightTopic?> intent(String question, String language) async =>
      InsightTopic.budget;
  @override
  Future<String> discuss(
    Assessment result,
    String language, {
    String? question,
    List<DiscussionTurn> history = const [],
  }) async => 'Review optional expenses.';
  @override
  Future<String> translate(String text, String source, String target) async =>
      text;
  bool cancelled = false;
  @override
  Future<AssistantSession> redeemSession(String deviceSecret) async =>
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
  test('invalid installation secrets are refused before HTTP', () async {
    final client = HttpAssistantTransport(
      AssistantConfig.resolve(enabled: true)!,
      session: () => null,
      createClient: () => throw StateError('unexpected request'),
    );
    await expectLater(
      client.redeemSession('short'),
      throwsA(isA<AssistantFailure>()),
    );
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
  test(
    'round, call and duplicate caps reject invalid continuations before upload',
    () async {
      var sent = 0;
      final time = DateTime(2026, 12, 26);
      final transport = HttpAssistantTransport(
        AssistantConfig.resolve(enabled: true)!,
        now: () => time,
        session: () =>
            AssistantSession('token', time.add(const Duration(minutes: 5))),
        createClient: () => MockClient((r) async {
          sent++;
          return http.Response(
            jsonEncode({
              'requestId': 'r',
              'finishReason': 'tool_calls',
              'assistantMessage': {
                'role': 'assistant',
                'content': null,
                'tool_calls': [
                  const AssistantToolCall(
                    'more',
                    'get_outstanding_summary',
                    '{}',
                  ).toJson(),
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      ChatTurn turn(List<List<int>> rounds) {
        var index = 0;
        final messages = <ChatMessage>[const UserMessage('Total?')];
        for (final group in rounds) {
          final calls = [
            for (final i in group)
              AssistantToolCall(
                'c${index++}',
                'get_month_summary',
                jsonEncode({'month': '2026-0$i'}),
              ),
          ];
          messages.add(AssistantMessage(null, calls: calls));
          messages.addAll(calls.map((c) => AssistantToolResult.denied(c.id)));
        }
        return ChatTurn('t', 'en-IN', messages);
      }

      for (final rounds in [
        [
          [1],
          [2],
          [3],
          [4],
        ],
        [
          [1, 2, 3],
          [4, 5, 6],
        ],
        [
          [1],
          [1],
        ],
      ]) {
        await expectLater(
          transport.chat(turn(rounds)),
          throwsA(isA<AssistantFailure>()),
        );
      }
      expect(sent, 0);
      await expectLater(
        transport.chat(
          turn([
            [1],
            [2],
            [3],
          ]),
        ),
        throwsA(
          isA<AssistantFailure>().having(
            (e) => e.code,
            'code',
            FailureCode.upstreamBadResponse,
          ),
        ),
      );
      expect(sent, 1);
    },
  );
}
