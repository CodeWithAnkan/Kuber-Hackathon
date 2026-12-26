import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_tools.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';

final today = DateTime(2026, 12, 25);
final active = AssistantSession(
  'synthetic',
  today.add(const Duration(minutes: 15)),
);
final config = AssistantConfig.resolve(
  enabled: true,
  url: 'https://assistant.invalid',
)!;

HttpAssistantTransport transport(
  Future<http.Response> Function(http.Request) send, {
  AssistantSession? Function()? session,
}) => HttpAssistantTransport(
  config,
  session: session ?? () => active,
  now: () => today,
  createClient: () => MockClient(send),
);
http.Response json(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Matcher fails(FailureCode code) =>
    throwsA(isA<AssistantFailure>().having((e) => e.code, 'code', code));

Uint8List wav([int size = 3200]) {
  final data = Uint8List(44 + size);
  final v = ByteData.sublistView(data);
  void word(int at, int n) => v.setUint32(at, n, Endian.little);
  void tag(int at, String text) => data.setAll(at, ascii.encode(text));
  tag(0, 'RIFF');
  word(4, 36 + size);
  tag(8, 'WAVEfmt ');
  word(16, 16);
  word(20, 0x10001);
  word(24, 16000);
  word(28, 32000);
  word(32, 0x100002);
  tag(36, 'data');
  word(40, size);
  return data;
}

void main() {
  for (final (language, question, answer, tea) in [
    (
      AssistantLanguage.hindi,
      'आज चाय पर २५.५० रुपये खर्च किए।',
      'समीक्षा के लिए मसौदा',
      'चाय',
    ),
    (
      AssistantLanguage.bengali,
      'আজ চায়ে ২৫.৫০ টাকা খরচ করেছি।',
      'পর্যালোচনার খসড়া',
      'চা',
    ),
    (
      AssistantLanguage.english,
      'Tea today cost ₹25.50',
      'Draft for review',
      'Tea',
    ),
  ]) {
    test(
      language.label +
          ' speech returns editable text before a separate chat request',
      () async {
        var calls = 0;
        final client = transport((request) async {
          calls++;
          expect(request.url.host, 'assistant.invalid');
          expect(request.headers['authorization'], 'Bearer synthetic');
          expect(request.followRedirects, isFalse);
          if (calls == 1) {
            expect(request.url.path, '/api/v1/transcribe');
            final multipart = latin1.decode(request.bodyBytes);
            expect(
              multipart,
              contains('name="language"\r\n\r\n' + language.code),
            );
            expect(multipart, contains('filename="clip.wav"'));
            expect(multipart, contains('audio/wav'));
            return json({
              'requestId': 'a',
              'transcript': question,
              'languageCode': language.code,
              'languageProbability': 0.98,
            });
          }
          expect(request.url.path, '/api/v1/chat');
          final body = jsonDecode(utf8.decode(request.bodyBytes));
          expect(body['messages'][0]['content'], question + ' ✓');
          expect(body['language'], language.code);
          return json({
            'requestId': 'b',
            'finishReason': 'stop',
            'assistantMessage': {'role': 'assistant', 'content': answer},
          });
        });
        final result = await client.transcribe(VoiceClip(wav()), language.code);
        expect(calls, 1);
        expect(result.transcript, question);
        expect(result.languageProbability, 0.98);
        expect(AssistantLanguage.fromCode(result.languageCode), language);
        final reply = await client.chat(
          ChatTurn('turn', language.code, [
            UserMessage(result.transcript + ' ✓'),
          ]),
        );
        expect(reply.assistantMessage.content, answer);
        expect(calls, 2);
      },
    );
    test(
      language.label +
          ' accepts native descriptions and validates integer paise',
      () async {
        final arguments = jsonEncode({
          'date': '2026-12-25',
          'items': [
            {'description': tea, 'category': 'dining', 'amountPaise': 2550},
          ],
        });
        final client = transport(
          (_) async => json({
            'requestId': 'a',
            'finishReason': 'tool_calls',
            'assistantMessage': {
              'role': 'assistant',
              'content': null,
              'tool_calls': [
                {
                  'id': 'c1',
                  'type': 'function',
                  'function': {
                    'name': 'propose_expenses',
                    'arguments': arguments,
                  },
                },
              ],
            },
          }),
        );
        final response = await client.chat(
          ChatTurn('t', language.code, [UserMessage(question)]),
        );
        final call = response.assistantMessage.calls.single;
        expect(call.arguments, arguments);
        final item =
            (validateTool(call, today) as ExpenseArguments).items.single;
        expect(item.amountPaise, 2550);
        expect(item.description, tea);
      },
    );
  }
  final turn = ChatTurn('turn', 'hi-IN', const [UserMessage('आज')]);
  test(
    'automatic language is only an input choice and detection may be absent',
    () async {
      var count = 0;
      final client = transport((r) async {
        count++;
        expect(latin1.decode(r.bodyBytes), contains('unknown'));
        return json({
          'requestId': 'a',
          'transcript': 'आज',
          'languageCode': null,
        });
      });
      final result = await client.transcribe(
        VoiceClip(wav(800000)),
        AssistantLanguage.detectSpeech,
      );
      expect(result.languageCode, isNull);
      expect(result.languageProbability, isNull);
      expect(AssistantLanguage.fromCode('ta-IN'), AssistantLanguage.tamil);
      await expectLater(
        client.chat(ChatTurn('t', 'unknown', turn.messages)),
        fails(FailureCode.validation),
      );
      await expectLater(
        client.transcribe(VoiceClip(wav()), 'xx'),
        fails(FailureCode.validation),
      );
      await expectLater(
        client.transcribe(VoiceClip(wav(800002)), 'hi-IN'),
        fails(FailureCode.tooLarge),
      );
      await expectLater(
        client.transcribe(VoiceClip(wav()..[22] = 2), 'bn-IN'),
        fails(FailureCode.validation),
      );
      await expectLater(
        client.chat(ChatTurn('t', 'bn-IN', [UserMessage('চ' * 6000)])),
        fails(FailureCode.tooLarge),
      );
      await expectLater(
        client.chat(
          ChatTurn('t', 'hi-IN', List.filled(17, turn.messages.first)),
        ),
        fails(FailureCode.tooLarge),
      );
      expect(count, 1);
    },
  );
  test('session is injected, expires locally and is only sent to protected requests', () async {
    AssistantSession? session;
    var count = 0;
    final client = transport((r) async {
      count++;
      if (r.url.path.endsWith('session')) {
        expect(r.headers.containsKey('authorization'), isFalse);
        expect(jsonDecode(r.body), {'deviceSecret': 'a' * 43});
        return json({'accessToken': 'synthetic', 'expiresIn': 900});
      }
      expect(r.headers['authorization'], 'Bearer synthetic');
      return http.Response('', 204);
    }, session: () => session);
    await expectLater(client.chat(turn), fails(FailureCode.authRequired));
    session = await client.redeemSession('a' * 43);
    expect(session.expiresAt, active.expiresAt.toUtc());
    await client.revokeSession();
    session = AssistantSession('expired', today);
    await expectLater(client.chat(turn), fails(FailureCode.authRequired));
    expect(count, 2);
  });
  test('sanitizes errors and never retries or follows a redirect', () async {
    for (final e in {
      302: FailureCode.upstreamBadResponse,
      400: FailureCode.validation,
      // An unstructured 401 cannot establish a safe pre-provider rejection.
      401: FailureCode.upstreamBadResponse,
      402: FailureCode.quotaExhausted,
      403: FailureCode.forbidden,
      413: FailureCode.tooLarge,
      429: FailureCode.rateLimited,
      500: FailureCode.unavailable,
      502: FailureCode.upstreamBadResponse,
      503: FailureCode.unavailable,
      504: FailureCode.timeout,
    }.entries) {
      int calls = 0;
      final client = transport((_) async {
        calls++;
        return http.Response('private', e.key, headers: {'retry-after': '12'});
      });
      await expectLater(client.chat(turn), fails(e.value));
      expect(calls, 1);
    }
  });
  test(
    'malformed replies, large payloads and untrusted model calls are rejected',
    () async {
      for (final response in [
        json({
          'requestId': 'a',
          'finishReason': 'tool_calls',
          'assistantMessage': {
            'role': 'assistant',
            'tool_calls': [
              {
                'id': 'c',
                'type': 'function',
                'function': {'name': 'unknown', 'arguments': '{}'},
              },
            ],
          },
        }),
        json({
          'requestId': 'a',
          'finishReason': 'stop',
          'assistantMessage': {'role': 'assistant', 'content': ' '},
        }),
        http.Response.bytes(
          [255],
          200,
          headers: {'content-type': 'application/json'},
        ),
      ]) {
        await expectLater(
          transport((_) async => response).chat(turn),
          fails(FailureCode.upstreamBadResponse),
        );
      }
      await expectLater(
        transport((_) async => json('x' * 131072)).chat(turn),
        fails(FailureCode.tooLarge),
      );
      await expectLater(
        transport(
          (_) async => json({
            'requestId': 'a',
            'transcript': 'চা',
            'languageCode': 'bn-IN',
            'languageProbability': 1.2,
          }),
        ).transcribe(VoiceClip(wav()), 'bn-IN'),
        fails(FailureCode.upstreamBadResponse),
      );
    },
  );
  test('cancellation and network errors are distinct', () async {
    final pending = Completer<http.Response>();
    final client = transport((_) => pending.future);
    final future = client.chat(turn);
    client.cancel();
    await expectLater(future, fails(FailureCode.cancelled));
    pending.complete(json({}));
    await expectLater(
      transport((_) async => throw http.ClientException('unavailable'))
          .chat(turn),
      fails(FailureCode.offline),
    );
    await expectLater(
      transport((_) async => throw TimeoutException('timeout')).chat(turn),
      fails(FailureCode.timeout),
    );
  });
  test('explicit speech client accepts only WAV with a request ID', () async {
    final headers = {'content-type': 'audio/wav', 'x-request-id': 'r1'};
    final result = await transport(
      (_) async => http.Response.bytes(wav(), 200, headers: headers),
    ).speak('চা', 'bn-IN');
    expect(result.requestId, 'r1');
    await expectLater(
      transport((_) async => http.Response.bytes([0], 200, headers: headers))
          .speak('चाय', 'hi-IN'),
      fails(FailureCode.upstreamBadResponse),
    );
  });
}
