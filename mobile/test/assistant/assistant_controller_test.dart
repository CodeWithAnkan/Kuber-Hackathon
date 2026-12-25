import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_credentials.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_preferences.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';

import 'demo_fixture.dart';

class TestStore implements AssistantCredentials, AssistantPreferences {
  bool on = false;
  bool failClear = false, failSave = false;
  AssistantSession? current;
  String? savedCode;
  AssistantLanguage selected = AssistantLanguage.english;
  bool automatic = true;
  @override
  Uri get origin => Uri.https('test.invalid');
  @override
  Future<({bool enabled, AssistantSession? session, String? code})> load(
    DateTime now,
  ) async => (enabled: on, session: current, code: savedCode);
  @override
  Future<void> save(AssistantSession? session, {String? code}) async {
    if (failSave && session != null) throw StateError("storage");
    on = true;
    current = session;
    savedCode = code;
  }

  @override
  Future<void> clear() async {
    if (failClear) throw StateError("storage");
    on = false;
    current = null;
    savedCode = null;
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

class TestGateway implements AssistantTransport {
  int lookups = 0;
  bool serviceDown = false;
  @override
  Future<String> demoCode() async {
    lookups++;
    if (offline) throw const AssistantFailure(FailureCode.offline);
    return syntheticDemoCode;
  }

  final requests = <ChatTurn>[];
  int redemptions = 0, revocations = 0;
  bool offline = false;
  int rejected = 0;
  bool withdrawn = false;
  Completer<AssistantSession>? refreshing;
  Completer<AssistantReply>? pending;
  @override
  Future<AssistantSession> redeemSession(String code) async {
    redemptions++;
    if (refreshing != null) return refreshing!.future;
    if (withdrawn || code == 'used')
      throw const AssistantFailure(FailureCode.forbidden);
    return AssistantSession(
      'test',
      DateTime.now().add(const Duration(minutes: 15)),
    );
  }

  @override
  Future<void> revokeSession() async {
    revocations++;
    if (offline) throw const AssistantFailure(FailureCode.offline);
  }

  @override
  Future<AssistantReply> chat(ChatTurn turn) async {
    requests.add(turn);
    if (serviceDown) throw const AssistantFailure(FailureCode.unavailable);
    if (rejected-- > 0) throw const AssistantFailure(FailureCode.authRequired);
    if (offline) throw const AssistantFailure(FailureCode.offline);
    return pending?.future ??
        AssistantReply(
          'test',
          AssistantMessage('Start with a weekly limit.'),
          'stop',
        );
  }

  @override
  void cancel() {}
  @override
  Future<Transcript> transcribe(VoiceClip clip, String language) =>
      throw UnsupportedError('unexpected audio');
  @override
  Future<SpeechAudio> speak(String text, String language) =>
      throw UnsupportedError('unexpected playback');
}

AssistantController assistantFor(TestStore store, TestGateway gateway) =>
    AssistantController(
      AssistantConfig.resolve(enabled: true, url: 'https://test.invalid')!,
      credentials: store,
      preferences: store,
      transport: gateway,
    );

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
  Future<void> start() async {
    await controller.enable();
    await controller.unlock('synthetic');
  }

  test('disabled sends nothing and consent alone never redeems', () async {
    await controller.unlock('synthetic');
    await controller.send('hello');
    await controller.enable();
    await controller.send('hello');
    expect(gateway.redemptions, 0);
    expect(gateway.requests, isEmpty);
    await controller.unlock('used');
    expect(controller.stage, AssistantStage.locked);
    expect(store.current, isNull);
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
    expect(store.current, isNull);
    expect(store.on, false);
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
      store.current = null;
      final next = assistantFor(store, gateway);
      addTearDown(next.dispose);
      await next.load();
      expect(next.active, isTrue);
      expect(gateway.redemptions, 1);
      await next.send('question');
      expect(gateway.redemptions, 2);
      expect(gateway.requests, hasLength(1));
      expect(store.savedCode, 'synthetic');
      await next.disable();
      expect(store.savedCode, isNull);
    },
  );
  test('withdrawn code locks only AI and retains the last exchange', () async {
    await start();
    await controller.send('first');
    gateway.rejected = 1;
    gateway.withdrawn = true;
    await controller.send('second');
    expect(store.current, isNull);
    expect(store.savedCode, isNull);
    expect(controller.stage, AssistantStage.locked);
    expect(controller.question, 'first');
    expect(gateway.requests, hasLength(2));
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
      expect(store.savedCode, isNull);
      expect(controller.stage, AssistantStage.disabled);
    },
  );
  test('failed secure write revokes the newly issued token', () async {
    await controller.enable();
    store.failSave = true;
    await controller.unlock('synthetic');
    expect(gateway.revocations, 1);
    expect(controller.active, false);
    expect(store.current, isNull);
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
      expect(store.current, isNull);
    },
  );
  test(
    'expiry during a request keeps the reply and renews only on next send',
    () async {
      var time = DateTime.utc(2026, 12, 25);
      store.on = true;
      store.savedCode = 'synthetic';
      store.current = AssistantSession(
        'valid',
        time.add(const Duration(seconds: 20)),
      );
      final client = AssistantController(
        controller.config,
        transport: gateway,
        credentials: store,
        preferences: store,
        now: () => time,
      );
      addTearDown(client.dispose);
      await client.load();
      final reply = gateway.pending = Completer<AssistantReply>();
      final first = client.send('before expiry');
      time = time.add(const Duration(seconds: 25));
      reply.complete(AssistantReply('id', AssistantMessage('on time'), 'stop'));
      await first;
      expect(client.answer, 'on time');
      expect(gateway.redemptions, 0);
      gateway.pending = null;
      await client.send('after expiry');
      expect(gateway.redemptions, 1);
      expect(gateway.requests, hasLength(2));
      expect(client.answer, contains('weekly'));
    },
  );
  test('legacy token can finish and requests code once after expiry', () async {
    store.on = true;
    store.current = AssistantSession(
      'legacy',
      DateTime.now().add(const Duration(minutes: 1)),
    );
    final client = assistantFor(store, gateway);
    addTearDown(client.dispose);
    await client.load();
    await client.send('before');
    gateway.rejected = 1;
    await client.send('next');
    expect(client.stage, AssistantStage.locked);
    expect(client.question, 'before');
    expect(gateway.redemptions, 0);
    await client.unlock('synthetic');
    expect(store.savedCode, 'synthetic');
    expect(client.question, 'before');
  });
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
      expect(store.savedCode, isNotNull);
    },
  );
  test('preview masks common identifiers and preserves amounts', () {
    expect(
      previewText('₹२५.५० / ৪০ name@example.org ABCDE1234F 9876543210'),
      '₹25.50 / 40 [private] [private] [private]',
    );
  });
}
