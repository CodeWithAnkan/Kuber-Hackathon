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

import 'package:kuberai_mobile/assistant/assistant_strings.dart';

import 'assistant_controller_test.dart' show TestStore;

void main() {
  late Ledger ledger;
  late AssistantController c;
  late TestStore store;
  bool screenOwnsController = false;
  late List<Map> sent;
  final translations = <Map>[];
  Completer<void>? waitForTranslation;
  var translation = 'How can I reduce my expenses?';
  var answer = 'Reviewed.';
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
          if (request.url.path.endsWith('/translate')) {
            final body = jsonDecode(utf8.decode(request.bodyBytes)) as Map;
            translations.add(body);
            if (waitForTranslation != null) await waitForTranslation!.future;
            return json({
              'requestId': 'hint',
              'target': body['target'],
              'text': translation,
            });
          }
          sent.add(jsonDecode(utf8.decode(request.bodyBytes)));
          final hasCall = calls.isNotEmpty;
          final message = hasCall
              ? AssistantMessage(null, calls: [calls.removeAt(0)])
              : AssistantMessage(answer);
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
    translations.clear();
    waitForTranslation = null;
    translation = 'How can I reduce my expenses?';
    answer = 'Reviewed.';
    sent = [];
    calls = [month];
    store = TestStore();
    c = create();
    await c.load();
    await c.enable(consentGranted: true);
  }

  testWidgets(
    'Mayura activity follows a real translation and clears on cancellation',
    (t) async {
      await setup();
      screenOwnsController = true;
      calls = [];
      await t.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: AssistantScreen(config: c.config, create: () => c),
        ),
      );
      await t.pumpAndSettle();
      final status = find.text('Mayura v1 · Translating…');
      expect(status, findsNothing);
      await t.tap(find.byTooltip('Reply language'));
      await t.pumpAndSettle();
      expect(find.text('Mayura v1 · Translation'), findsOneWidget);
      expect(status, findsNothing);
      expect(translations, isEmpty);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      waitForTranslation = Completer<void>();
      await t.enterText(find.byType(TextField), 'Bachat kaise badhaun?');
      await t.pump();
      await t.tap(find.byTooltip('Send'));
      await t.pumpAndSettle();
      expect(translations, hasLength(1));
      expect(status, findsOneWidget);
      await t.tap(find.byTooltip('Cancel request'));
      await t.pumpAndSettle();
      expect(status, findsNothing);
      waitForTranslation!.complete();
      await t.pumpAndSettle();
      expect(sent, isEmpty);
      expect(c.translating, isFalse);
      await t.pumpWidget(const SizedBox());
    },
  );
  test('Romanized advice can use a safe optional hint while retaining the question', () async {
    await setup();
    calls = [];
    const query = 'Bachat kaise badhaun?';
    expect(await c.send(query), isTrue);
    expect(translations.single['text'], query);
    expect(
      sent.single['messages'].single['content'],
      contains('Language hint:'),
    );
    expect(c.exchanges.single.question, query);
  });
  test('mixed language uses one optional hint, never the replacement or past context', () async {
    await setup();
    calls = [];
    const query = 'আমার spending কমানোর উপায় কী?';
    expect(await c.send(query), isTrue);
    expect(translations.single, {
      'source': 'auto',
      'target': 'en-IN',
      'text': query,
    });
    expect(
      sent.single['messages'].single['content'],
      query + '\nLanguage hint: ' + translation,
    );
    expect(c.exchanges.single.question, query);
    translation = 'Spend ₹99';
    expect(await c.send(query), isTrue);
    expect(sent.last['messages'].single['content'], query);
    expect(await c.send('আমার budget ₹200?'), isTrue);
    expect(translations, hasLength(2));
  });
  test(
    'localizes figure-free English explanations and rejects changed facts',
    () async {
      await setup();
      calls = [];
      await c.setLanguage(AssistantLanguage.tamil);
      answer = 'Review your optional purchases first.';
      translation = 'முதலில் விருப்பச் செலவுகளைப் பாருங்கள்.';
      await c.send('Help me spend less');
      expect(c.answer, translation);
      expect(translations.single, {
        'text': answer,
        'source': 'en-IN',
        'target': 'ta-IN',
      });
      translation = '₹500';
      await c.send('Help me plan');
      expect(c.answer, answer);
    },
  );
  test(
    'a translated hint cannot propose an expense or leak a fabricated receipt',
    () async {
      await setup();
      calls = [
        const AssistantToolCall(
          'x',
          'propose_expenses',
          '{"date":"2026-12-22","items":[{"category":"dining","description":"Tea","amountPaise":1500}]}',
        ),
      ];
      expect(await c.send('আমার spending কমানোর উপায় কী?'), isFalse);
      expect(c.exchanges, isEmpty);
      expect(c.drafts, isEmpty);
      expect((await ledger.overview(DateTime(2026, 12))).spent, 12345);
    },
  );
  for (final lang in AssistantLanguage.values) {
    test('consented categories and private unpaid bill ${lang.code}', () async {
      await setup();
      await c.setLanguage(lang);
      await ledger.add('Private electricity', 8799, DateTime(2026, 12, 26));
      await ledger.spend(
        'Movie',
        5300,
        DateTime(2026, 12, 2),
        tags: ['Entertainment'],
      );
      await ledger.spend('Other', 900, DateTime(2026, 12, 3), tags: ['other']);
      await ledger.spend(
        'Hidden',
        700,
        DateTime(2026, 12, 4),
        tags: ['Secret category'],
      );
      await ledger.setLimit(DateTime(2026, 12), 'entertainment', 7000);
      for (final tool in [
        'get_category_breakdown',
        'get_budget_status',
        'get_outstanding_summary',
      ]) {
        calls = [
          AssistantToolCall(
            't',
            tool,
            tool == 'get_outstanding_summary' ? '{}' : '{"month":"2026-12"}',
          ),
        ];
        final ready = nextConsent();
        final future = c.send(
          lang.tr(
            tool == 'get_outstanding_summary'
                ? 'bills'
                : tool == 'get_budget_status'
                ? 'budget'
                : 'category',
          ),
        );
        final consent = await ready;
        expect(consent.preview, isNot(contains('Private')));
        expect(consent.preview, isNot(contains('secret category')));
        c.decide(consent, true);
        expect(await future, isTrue, reason: c.notice);
        final display = c.exchanges.last.content.reports.single.data;
        if (tool == 'get_outstanding_summary') {
          expect(display['bills'].single['due'], '2026-12-26');
          expect(display['bills'].single['label'], 'Private electricity');
          expect(display['bills'].single['amount'], 8799);
          expect(c.answer, isNot(contains('Private electricity')));
        } else {
          final rows = display['categories'] as List;
          final cinema = rows.singleWhere(
            (e) => e['category'] == 'entertainment',
          );
          expect(cinema['spentPaise'], 5300);
          expect(
            cinema['limitPaise'],
            tool == 'get_budget_status' ? 7000 : null,
          );
          expect(
            cinema['remainingPaise'],
            tool == 'get_budget_status' ? 1700 : null,
          );
          expect(
            rows.singleWhere((e) => e['category'] == 'other')['spentPaise'],
            900,
          );
          expect(
            rows.singleWhere(
              (e) => e['category'] == 'secret category',
            )['spentPaise'],
            700,
          );
        }
        expect(c.answer, isNot(contains(tool)));
      }
      expect(jsonEncode(sent), isNot(contains('Private electricity')));
      expect(jsonEncode(sent), isNot(contains('secret category')));
      expect(translations, isEmpty);
    });
  }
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
    expect(c.exchanges.single.answer, contains('Spent'));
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
  test(
    'validated draft ends locally without a second request or a write',
    () async {
      await setup();
      calls = [
        const AssistantToolCall(
          'd',
          'propose_expenses',
          '{"date":"2026-12-22","items":[{"category":"dining","description":"Tea","amountPaise":500}]}',
        ),
      ];
      expect(await c.send('Purchased a snack for ₹5'), isTrue);
      expect(sent, hasLength(1));
      expect(c.drafts.values.single.single.totalPaise, 500);
      expect((await ledger.overview(DateTime(2026, 12))).spent, 12345);
    },
  );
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
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      await tester.pumpAndSettle();
      expect(find.text('₹123.45'), findsOneWidget);
      expect(sent, hasLength(1));
      final choice = find.text(allow ? 'Allow once' : 'Don’t allow');
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));
      if (!allow) expect(find.text('Reviewed.'), findsOneWidget);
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
