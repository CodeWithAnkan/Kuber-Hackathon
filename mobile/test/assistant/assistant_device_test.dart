import 'dart:convert';

import 'package:drift/native.dart';
import 'package:kuberai_mobile/assistant/assistant_ledger.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';

class _Vault implements FlutterSecureStorage {
  final values = <String, String>{};
  @override
  dynamic noSuchMethod(Invocation i) {
    final key = i.namedArguments[#key] as String;
    if (i.memberName == #read) return Future<String?>.value(values[key]);
    if (i.memberName == #write)
      values[key] = i.namedArguments[#value] as String;
    else if (i.memberName == #delete)
      values.remove(key);
    else
      return super.noSuchMethod(i);
    return Future<void>.value();
  }
}

void main() {
  final config = AssistantConfig.resolve(
    enabled: true,
    url: 'https://demo.invalid',
  )!;
  test('opt in, two isolated installations, restart, token expiry, revoke and clear', () async {
    final a = _Vault(), b = _Vault();
    final identities = <String>[], headers = <String>[];
    var time = DateTime(2026, 12, 26);
    bool reject = false;
    AssistantDevice create(_Vault vault) => AssistantDevice(
      config,
      storage: vault,
      now: () => time,
      createClient: () => MockClient((r) async {
        http.Response json(Object data, [int status = 200]) => http.Response(
          jsonEncode(data),
          status,
          headers: {'content-type': 'application/json', 'x-request-id': 'r'},
        );
        if (r.url.path.endsWith('/session')) {
          expect(r.headers['authorization'], isNull);
          final value = jsonDecode(r.body) as Map;
          expect(value.keys, ['deviceSecret']);
          identities.add(value['deviceSecret']);
          return json({
            'accessToken': 'token-${identities.length}',
            'expiresIn': 900,
          });
        }
        headers.add(r.headers['authorization']!);
        if (r.url.path.endsWith('/revoke')) return http.Response('', 204);
        if (reject) {
          reject = false;
          return json({
            'error': {'code': 'AUTH_REQUIRED', 'requestId': 'r'},
          }, 401);
        }
        expect(r.body, isNot(contains('saved only')));
        return json({
          'requestId': 'r',
          'finishReason': 'stop',
          'assistantMessage': {'role': 'assistant', 'content': 'ok'},
        });
      }),
    );
    final first = create(a), second = create(b);
    expect(await first.restore(), false);
    await expectLater(
      first.activate(consentGranted: false),
      throwsA(isA<AssistantFailure>()),
    );
    expect(identities, isEmpty);
    await Future.wait([
      first.activate(consentGranted: true),
      first.activate(consentGranted: true),
    ]);
    expect(identities, hasLength(1));
    await second.activate(consentGranted: true);
    expect(identities[0], isNot(identities[1]));
    expect(b.values.values.join(), isNot(contains(identities.first)));
    final turn = ChatTurn('t', 'en-IN', [const UserMessage('hello')]);
    await first.transport.chat(turn);
    await second.transport.chat(turn);
    expect(headers, ['Bearer token-1', 'Bearer token-2']);
    await first.history.append(
      turnId: 'a',
      question: 'saved only',
      answer: 'A',
    );
    await second.history.append(
      turnId: 'a',
      question: 'different',
      answer: 'B',
    );
    first.dispose();
    time = time.add(const Duration(minutes: 16));
    final restarted = create(a);
    expect(await restarted.restore(), true);
    expect(identities.length, 2);
    await restarted.transport.chat(turn);
    expect(identities.last, identities.first);
    reject = true;
    await restarted.transport.chat(turn);
    expect(identities.length, 4);
    expect(identities.last, identities.first);
    expect((await restarted.history.load()).single.answer, 'A');
    expect((await second.history.load()).single.answer, 'B');
    expect(await restarted.disable(), true);
    expect(await create(a).restore(), false);
    expect(await restarted.history.load(), isEmpty);
    expect((await second.history.load()).single.answer, 'B');
    expect(headers.last, 'Bearer token-4');
    await second.transport.chat(turn);
    expect(headers.last, 'Bearer token-5');
    expect(identities.last, identities[1]);
  });
  test(
    'bounded local display history deduplicates and clears in order',
    () async {
      final history = AssistantDevice(config, storage: _Vault()).history;
      await Future.wait([
        for (var i = 0; i < 25; i++)
          history.append(turnId: 't$i', question: 'q', answer: 'a'),
      ]);
      await history.append(turnId: 't24', question: 'other', answer: 'ignored');
      expect((await history.load()).length, 20);
      expect((await history.load()).first.turnId, 't5');
      await history.clear();
      expect(await history.load(), isEmpty);
    },
  );

  test('two installations use their own ledger, consent, session and bounded wire context', () async {
    final today = DateTime(2026, 12, 26);
    final sent = <String, List<Map>>{};
    final secrets = <String>{};
    Future<AssistantDevice> run(String id, int amount) async {
      final ledger = Ledger(NativeDatabase.memory());

      await ledger.spend('private-$id', amount, today, tags: ['private tag']);
      final device = AssistantDevice(
        config,
        storage: _Vault(),
        now: () => today,
        createClient: () => MockClient((r) async {
          http.Response json(Object body) => http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
          );
          final body = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
          if (r.url.path.endsWith('/session')) {
            expect(secrets.add(body['deviceSecret']), true);
            return json({'accessToken': 'token$id', 'expiresIn': 900});
          }
          expect(r.headers['authorization'], 'Bearer token$id');
          expect(r.body, isNot(contains('private')));
          for (final secret in secrets) {
            expect(r.body, isNot(contains(secret)));
          }
          final log = sent.putIfAbsent(id, () => []);
          log.add(body);
          if (log.length == 1) {
            expect(body['messages'], [
              {'role': 'user', 'content': 'Total?'},
            ]);
            return json({
              'requestId': 'r',
              'finishReason': 'tool_calls',
              'assistantMessage': {
                'role': 'assistant',
                'content': null,
                'tool_calls': [
                  const AssistantToolCall(
                    'call',
                    'get_month_summary',
                    '{"month":"2026-12"}',
                  ).toJson(),
                ],
              },
            });
          }
          return json({
            'requestId': 'r2',
            'finishReason': 'stop',
            'assistantMessage': {'role': 'assistant', 'content': 'Done $id'},
          });
        }),
      );
      await device.activate(consentGranted: true);
      final dispatcher = PersonalAssistantTools(ledger, now: () => today);
      const user = UserMessage('Total?');
      final reply = await device.transport.chat(ChatTurn(id, 'en-IN', [user]));
      final call = reply.assistantMessage.calls.single;
      final prepared = await dispatcher.prepareCall(id, call);
      expect(prepared.summary!.spentPaise, amount);
      expect(sent[id], hasLength(1));
      final result = prepared.snapshot!.decide(
        activeTurnId: id,
        approved: true,
      );
      final messages = [user, reply.assistantMessage, result];
      final answer = await device.transport.chat(
        ChatTurn(id, 'en-IN', messages),
      );
      final wire = sent[id]!.last['messages'].last;
      expect(wire['content'], prepared.snapshot!.preview);
      expect(jsonDecode(wire['content'])['spentPaise'], amount);
      await device.history.append(
        turnId: id,
        question: user.content,
        answer: answer.assistantMessage.content!,
      );
      for (final invalid in [
        ChatTurn('elsewhere', 'en-IN', messages),
        ChatTurn(id, 'en-IN', [user, reply.assistantMessage]),
        ChatTurn(id, 'en-IN', [...messages, reply.assistantMessage, result]),
        ChatTurn(id, 'en-IN', [user, AssistantMessage('private prior'), user]),
        ChatTurn(id, 'en-IN', [
          user,
          reply.assistantMessage,
          const AssistantToolResult.draftReady('call'),
        ]),
        ChatTurn(id, 'en-IN', [
          user,
          reply.assistantMessage,
          const AssistantToolResult.denied('unrelated'),
        ]),
      ]) {
        await expectLater(
          device.transport.chat(invalid),
          throwsA(isA<AssistantFailure>()),
        );
      }
      dispatcher.discard();
      await expectLater(
        device.transport.chat(ChatTurn(id, 'en-IN', messages)),
        throwsA(isA<AssistantFailure>()),
      );
      expect(sent[id], hasLength(2));
      await ledger.close();
      return device;
    }

    final clients = [await run('A', 12345), await run('B', 56789)];
    expect((await clients.first.history.load()).single.answer, 'Done A');
    expect((await clients.last.history.load()).single.answer, 'Done B');
    expect(jsonEncode(sent['A']), isNot(contains('56789')));
    expect(jsonEncode(sent['B']), isNot(contains('12345')));
    await clients.first.history.clear();
    expect(await clients.last.history.load(), hasLength(1));
  });
}
