import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_preferences.dart';

class TestStore implements FlutterSecureStorage, AssistantPreferences {
  final values = <String, String>{};
  bool failSave = false, failClear = false;
  bool get on => values.containsKey('kuber.ai.session');
  AssistantLanguage selected = AssistantLanguage.english;
  bool automatic = true;
  bool matchLanguage = true;
  @override
  Future<bool> automaticReply() async => matchLanguage;
  @override
  Future<void> autoReply(bool enabled) async {
    matchLanguage = enabled;
  }

  @override
  dynamic noSuchMethod(Invocation i) {
    final key = i.namedArguments[#key] as String;
    if (i.memberName == #read) return Future<String?>.value(values[key]);
    if (i.memberName == #write) {
      if (failSave && key == 'kuber.ai.session') throw StateError('storage');
      values[key] = i.namedArguments[#value] as String;
    } else if (i.memberName == #delete) {
      if (failClear) throw StateError('storage');
      values.remove(key);
    } else {
      return super.noSuchMethod(i);
    }
    return Future<void>.value();
  }

  @override
  Future<bool> detect() async => automatic;
  @override
  Future<AssistantLanguage> language() async => selected;
  @override
  Future<void> select(AssistantLanguage l) async {
    selected = l;
  }

  @override
  Future<void> autoDetect(bool b) async {
    automatic = b;
  }
}

class TestGateway {
  final requests = <ChatTurn>[];
  int redemptions = 0, revocations = 0, rejected = 0;
  bool offline = false, serviceDown = false, withdrawn = false;
  Completer<AssistantSession>? refreshing;
  Completer<AssistantReply>? pending;
  http.Client create() => MockClient((r) async {
    http.Response json(Object data, [int status = 200]) => http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json', 'x-request-id': 'id'},
    );
    if (r.url.path.endsWith('/session')) {
      redemptions++;
      final body = jsonDecode(r.body) as Map;
      expect(body.keys, ['deviceSecret']);
      expect(body['deviceSecret'], hasLength(43));
      if (offline) throw http.ClientException('offline');
      if (withdrawn) return json({}, 403);
      if (refreshing != null) await refreshing!.future;
      return json({'accessToken': 'token$redemptions', 'expiresIn': 900});
    }
    expect(r.headers['authorization'], isNotNull);
    if (r.url.path.endsWith('/revoke')) {
      revocations++;
      if (offline) throw http.ClientException('offline');
      return http.Response('', 204);
    }
    final body = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.url.path.endsWith('/translate')) return json({}, 503);
    final message = body['messages'].single;
    expect(message['role'], 'user');
    requests.add(
      ChatTurn(body['turnId'], body['language'], [
        UserMessage(message['content']),
      ]),
    );
    if (offline) throw http.ClientException('offline');
    if (serviceDown) return json({}, 503);
    if (rejected-- > 0)
      return json({
        'error': {'code': 'AUTH_REQUIRED', 'requestId': 'id'},
      }, 401);
    final response =
        await (pending?.future ??
            Future.value(
              AssistantReply(
                'test',
                AssistantMessage('Start with a weekly limit.'),
                'stop',
              ),
            ));
    return json({
      'requestId': 'test',
      'assistantMessage': response.assistantMessage.toJson(),
      'finishReason': response.finishReason,
    });
  });
}

AssistantController assistantFor(
  TestStore store,
  TestGateway gateway, {
  DateTime Function() now = DateTime.now,
}) {
  final config = AssistantConfig.resolve(
    enabled: true,
    url: 'https://test.invalid',
  )!;
  return AssistantController(
    config,
    preferences: store,
    device: AssistantDevice(
      config,
      now: now,
      storage: store,
      createClient: gateway.create,
    ),
  );
}

void main() {
  late TestStore store;
  late TestGateway gateway;
  late AssistantController controller;
  setUp(() async {
    store = TestStore();
    gateway = TestGateway();
    controller = assistantFor(store, gateway);
    await controller.load();
  });
  tearDown(() => controller.dispose());
  Future<void> start() => controller.enable(consentGranted: true);
  test('disabled and declined consent never contact the gateway', () async {
    await controller.enable(consentGranted: false);
    await controller.send('hello');
    expect(gateway.redemptions, 0);
    expect(gateway.requests, isEmpty);
    expect(store.on, isFalse);
  });
  test('language persists, each turn sends one reviewed message', () async {
    await start();
    await controller.setLanguage(AssistantLanguage.bengali);
    await controller.setDetection(false);
    await controller.send('আজ');
    expect(controller.answer, contains('weekly'));
    await controller.send('পরামর্শ');
    expect(gateway.requests.last.language, 'bn-IN');
    expect(
      (gateway.requests.last.messages.single as UserMessage).content,
      'পরামর্শ',
    );
    expect(gateway.requests.first.turnId, isNot(gateway.requests.last.turnId));
    expect(store.automatic, isFalse);
    controller.clear();
    expect(controller.answer, isNull);
    expect(controller.question, isNull);
  });
  test(
    'duplicate send suppressed, cancellation discards late tool-free response',
    () async {
      await start();
      final delayed = gateway.pending = Completer<AssistantReply>();
      final first = controller.send('first');
      await Future<void>.delayed(Duration.zero);
      await controller.send('duplicate');
      controller.cancel();
      delayed.complete(AssistantReply('id', AssistantMessage('stale'), 'stop'));
      await first;
      expect(controller.answer, isNull);
      expect(gateway.requests, hasLength(1));
    },
  );
  test('tool requests stop before accessing any ledger data', () async {
    await start();
    final delayed = gateway.pending = Completer<AssistantReply>();
    final pending = controller.send('spending');
    delayed.complete(
      AssistantReply(
        'id',
        AssistantMessage(
          null,
          calls: [
            const AssistantToolCall(
              'a',
              'get_month_summary',
              '{"month":"2026-12"}',
            ),
          ],
        ),
        'tool_calls',
      ),
    );
    await pending;
    expect(controller.notice, contains('ledger'));
    expect(controller.answer, isNull);
    expect(gateway.requests, hasLength(1));
  });
  test('offline failure does not retry and disable clears local state even if revoke fails', () async {
    await start();
    gateway.offline = true;
    await controller.send('draft');
    expect(controller.notice, contains('connection'));
    expect(gateway.requests, hasLength(1));
    await controller.disable();
    expect(gateway.revocations, 1);
    expect(store.on, isFalse);
    expect(controller.question, isNull);
    expect(controller.notice, contains('revocation'));
  });
  test('restart renews once and reuses the reviewed turn id', () async {
    await start();
    gateway.rejected = 1;
    await controller.send('question');
    expect(gateway.redemptions, 2);
    expect(gateway.requests, hasLength(2));
    expect(gateway.requests.first.turnId, gateway.requests.last.turnId);
    expect(controller.answer, contains('weekly'));
  });
  test(
    'repeated denial stops after one renewal and keeps previous exchange',
    () async {
      await start();
      await controller.send('first');
      gateway.rejected = 3;
      await controller.send('second');
      expect(gateway.redemptions, 2);
      expect(gateway.requests, hasLength(3));
      expect(controller.question, 'first');
      expect(controller.answer, contains('weekly'));
      expect(controller.stage, AssistantStage.ready);
    },
  );
  test(
    'expired token after restart renews lazily without a second prompt',
    () async {
      await start();
      final key = 'kuber.ai.session';
      final record = jsonDecode(store.values[key]!);
      record['expiry'] = DateTime.utc(2000).toIso8601String();
      store.values[key] = jsonEncode(record);
      final next = assistantFor(store, gateway);
      addTearDown(next.dispose);
      await next.load();
      expect(next.active, isTrue);
      expect(gateway.redemptions, 1);
      await next.send('question');
      expect(gateway.redemptions, 2);
      expect(gateway.requests, hasLength(1));
      expect(store.on, isTrue);
      await next.disable();
      expect(store.on, isFalse);
    },
  );
  test('renewal failure keeps the last exchange and consent', () async {
    await start();
    await controller.send('first');
    gateway.rejected = 1;
    gateway.withdrawn = true;
    await controller.send('next');
    expect(controller.active, true);
    expect(controller.question, 'first');
    expect(store.on, true);
  });
  test(
    'logout during renewal cannot restore access or resubmit work',
    () async {
      await start();
      gateway.rejected = 1;
      final late = gateway.refreshing = Completer<AssistantSession>();
      final work = controller.send('pending');
      await Future<void>.delayed(Duration.zero);
      expect(gateway.redemptions, 2);
      await controller.disable();
      late.complete(
        AssistantSession(
          'late',
          DateTime.now().add(const Duration(minutes: 15)),
        ),
      );
      await work;
      expect(gateway.requests, hasLength(1));
      expect(store.on, isFalse);
      expect(controller.stage, AssistantStage.disabled);
    },
  );
  test('failed secure write revokes the newly issued token', () async {
    store.failSave = true;
    await start();
    expect(gateway.revocations, 1);
    expect(controller.active, false);
    expect(store.on, isFalse);
  });
  test(
    'retry after a failed disable removes the token before any restore',
    () async {
      await start();
      store.failClear = true;
      await controller.disable();
      expect(controller.stage, AssistantStage.unavailable);
      store.failClear = false;
      await controller.load();
      expect(controller.stage, AssistantStage.disabled);
      expect(store.on, isFalse);
    },
  );
  test(
    'expiry during a request keeps the reply and renews only on next send',
    () async {
      var time = DateTime.utc(2026, 12, 25);
      final client = assistantFor(store, gateway, now: () => time);
      addTearDown(client.dispose);
      await client.load();
      await client.enable(consentGranted: true);
      final reply = gateway.pending = Completer<AssistantReply>();
      final first = client.send('before expiry');
      time = time.add(const Duration(minutes: 16));
      reply.complete(AssistantReply('id', AssistantMessage('on time'), 'stop'));
      await first;
      expect(client.answer, 'on time');
      expect(gateway.redemptions, 1);
      gateway.pending = null;
      await client.send('after expiry');
      expect(gateway.redemptions, 2);
      expect(gateway.requests, hasLength(2));
      expect(client.answer, contains('weekly'));
    },
  );
  test(
    'revoked provider key preserves access and last exchange without retry',
    () async {
      await start();
      await controller.send('hello');
      gateway.serviceDown = true;
      await controller.send('next');
      expect(gateway.redemptions, 1);
      expect(gateway.requests, hasLength(2));
      expect(controller.notice, contains('unavailable'));
      expect(controller.question, 'hello');
      expect(controller.active, isTrue);
      expect(store.on, isTrue);
    },
  );
  test(
    'Alpha 1 asks once for translation consent and preserves legacy chat',
    () async {
      await start();
      final record = jsonDecode(store.values['kuber.ai.session']!);
      record['consent'] = 3;
      store.values['kuber.ai.session'] = jsonEncode(record);
      final key = 'kuber.ai.history.v1.${controller.config.origin.origin}';
      store.values[key] = jsonEncode([
        {
          'id': 'legacy',
          'q': 'Old question',
          'a': 'Old answer',
          'at': '2026-12-01T00:00:00Z',
        },
      ]);
      final next = assistantFor(store, gateway);
      addTearDown(next.dispose);
      await next.load();
      expect(next.stage, AssistantStage.disabled);
      expect(gateway.redemptions, 1);
      await next.enable(consentGranted: true);
      expect(next.exchanges.single.answer, 'Old answer');
      expect(gateway.requests, isEmpty);
    },
  );
  test('preview masks common identifiers and preserves amounts', () {
    expect(
      previewText('₹२५.५० / ৪০ name@example.org ABCDE1234F 9876543210'),
      '₹25.50 / 40 [private] [private] [private]',
    );
  });
}
