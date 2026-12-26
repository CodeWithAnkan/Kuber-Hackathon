import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_screen.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/ledger.dart';

import 'assistant_controller_test.dart' show TestStore;

void main() {
  late Ledger ledger;
  late AssistantController c;
  late TestStore store;
  late List<Map> sent;
  late List<AssistantToolCall> calls;
  const month = AssistantToolCall(
    'm',
    'get_month_summary',
    '{"month":"2026-12"}',
  );
  const categories = AssistantToolCall(
    'c',
    'get_category_breakdown',
    '{"month":"2026-11"}',
  );
  const savings = AssistantToolCall(
    's',
    'propose_savings',
    '{"month":"2026-11","targetPaise":5000,"cuts":[{"category":"dining","proposedReductionPaise":400}]}',
  );

  AssistantController create() {
    final config = AssistantConfig.resolve(
      enabled: true,
      url: 'https://test.invalid',
    )!;
    return AssistantController(
      config,
      preferences: store,
      personalLedger: ledger,
      device: AssistantDevice(
        config,
        storage: store,
        now: () => DateTime(2026, 12, 22),
        createClient: () => MockClient((request) async {
          http.Response json(Object data) => http.Response.bytes(
            utf8.encode(jsonEncode(data)),
            200,
            headers: {'content-type': 'application/json'},
          );
          if (request.url.path.endsWith('/session'))
            return json({'accessToken': 'test', 'expiresIn': 900});
          if (request.headers['authorization'] != 'Bearer test')
            throw StateError('missing bearer');
          sent.add(jsonDecode(utf8.decode(request.bodyBytes)));
          final hasCall = calls.isNotEmpty;
          final message = hasCall
              ? AssistantMessage(null, calls: [calls.removeAt(0)])
              : AssistantMessage('Reviewed.');
          return json({
            'requestId': 'reply',
            'assistantMessage': message.toJson(),
            'finishReason': hasCall ? 'tool_calls' : 'stop',
          });
        }),
      ),
    );
  }

  Future<ConsentSnapshot> nextConsent() {
    final ready = Completer<ConsentSnapshot>();
    void listener() {
      if (c.consent case final snapshot?) {
        c.removeListener(listener);
        ready.complete(snapshot);
      }
    }

    c.addListener(listener);
    return ready.future.timeout(const Duration(seconds: 5));
  }

  Future<void> setup() async {
    ledger = Ledger(NativeDatabase.memory());
    await ledger.spend(
      'private label',
      12345,
      DateTime(2026, 12, 1),
      note: 'private note',
    );
    await ledger.spend(
      'private dinner',
      1000,
      DateTime(2026, 11, 1),
      tags: ['dining'],
    );
    sent = [];
    calls = [month];
    store = TestStore();
    c = create();
    await c.load();
    await c.enable(consentGranted: true);
  }

  bool screenOwnsController = false;
  tearDown(() async {
    if (!screenOwnsController) c.dispose();
    screenOwnsController = false;
    await ledger.close();
  });
  test('reviewed Personal totals round trip once and restore without uploading history', () async {
    await setup();
    final ready = nextConsent();
    final work = c.send('What are my current expenses?');
    final preview = await ready;
    expect(sent, hasLength(1));
    expect(
      jsonDecode(preview.preview)['spentPaise'],
      (await ledger.overview(DateTime(2026, 12))).spent,
    );
    expect(await c.device.history.load(), isEmpty);
    c.decide(preview, true);
    c.decide(preview, false);
    expect(await work, isTrue);
    expect(sent.last['turnId'], sent.first['turnId']);
    expect(sent.last['messages'][1]['tool_calls'].single, month.toJson());
    expect(sent.last['messages'][2], {
      'role': 'tool',
      'tool_call_id': 'm',
      'content': preview.preview,
    });
    expect(jsonEncode(sent), isNot(contains('private')));
    c.dispose();
    c = create();
    await c.load();
    expect(c.exchanges.single.answer, 'Reviewed.');
    await c.send('Next');
    expect(sent.last['messages'], [
      {'role': 'user', 'content': 'Next'},
    ]);
    await c.clear();
    expect(await c.device.history.load(), isEmpty);
  });
  for (final mode in ['deny', 'invalidate', 'cancel', 'change', 'clear']) {
    test('$mode never releases totals', () async {
      await setup();
      final ready = nextConsent();
      final work = c.send('Spending');
      final snapshot = await ready;
      if (mode == 'invalidate') snapshot.invalidate();
      if (mode == 'cancel') c.cancel();
      if (mode == 'clear') await c.clear();
      if (mode == 'change') await ledger.spend('new', 1, DateTime(2026, 12, 1));
      c.decide(snapshot, mode != 'deny');
      await work;
      if (mode == 'deny' || mode == 'invalidate') {
        expect(sent.last['messages'].last['content'], '{"status":"denied"}');
      } else {
        expect(sent, hasLength(1));
        expect(c.exchanges, isEmpty);
      }
      expect(jsonEncode(sent), isNot(contains('spentPaise')));
    });
  }
  test('each savings disclosure requires a separate decision', () async {
    await setup();
    calls = [categories, savings];
    final first = nextConsent();
    final work = c.send('Save 50');
    final baseline = await first;
    c.decide(baseline, true);
    final plan = await nextConsent();
    expect(jsonDecode(plan.preview)['shortfallPaise'], 4600);
    expect(sent, hasLength(2));
    c.decide(plan, true);
    expect(await work, isTrue);
    expect(sent.last['messages'].last['content'], plan.preview);
    expect(c.summaries.values.single, hasLength(2));
  });
  test('draft uses status only and never writes', () async {
    await setup();
    calls = [
      const AssistantToolCall(
        'd',
        'propose_expenses',
        '{"date":"2026-12-22","items":[{"category":"dining","description":"Tea","amountPaise":500}]}',
      ),
    ];
    expect(await c.send('Tea'), isTrue);
    expect(sent.last['messages'].last['content'], '{"status":"draft_ready"}');
    expect(c.drafts.values.single.single.totalPaise, 500);
    expect((await ledger.overview(DateTime(2026, 12))).spent, 12345);
  });
  test('duplicate signature rejected before another decision', () async {
    await setup();
    calls.add(AssistantToolCall('other', month.name, month.arguments));
    final ready = nextConsent();
    final work = c.send('duplicate');
    c.decide(await ready, true);
    expect(await work, isFalse);
    expect(c.exchanges, isEmpty);
    expect(sent, hasLength(2));
  });
  test('a fourth tool round cannot start', () async {
    await setup();
    calls.addAll([
      categories,
      const AssistantToolCall('o', 'get_outstanding_summary', '{}'),
      const AssistantToolCall('r', 'get_recurring_summary', '{}'),
    ]);
    final ready = nextConsent();
    final work = c.send('Overview');
    c.decide(await ready, false);
    c.decide(await nextConsent(), false);
    c.decide(await nextConsent(), false);
    expect(await work, isFalse);
    expect(sent, hasLength(4));
    expect(c.exchanges, isEmpty);
  });

  for (final allow in [true, false]) {
    testWidgets('Personal consent screen and final answer, allow = $allow', (
      tester,
    ) async {
      await setup();
      screenOwnsController = true;
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: AssistantScreen(config: c.config, create: () => c),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'What are my current expenses?',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Review message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('₹123.45'), findsOneWidget);
      expect(sent, hasLength(1));
      final choice = find.text(allow ? 'Allow once' : 'Don’t allow');
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));
      expect(find.text('Reviewed.'), findsOneWidget);
      expect(find.text('₹123.45'), allow ? findsOneWidget : findsNothing);
      expect(await c.device.history.load(), hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('deadline expires during consent with no continuation', (
    tester,
  ) async {
    await setup();
    final ready = nextConsent();
    final work = c.send('Spending');
    final snapshot = await ready;
    await tester.pump(const Duration(seconds: 75));
    c.decide(snapshot, true);
    expect(await work, isFalse);
    expect(c.notice, contains('timed out'));
    expect(sent, hasLength(1));
  });
}
