import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/capture.dart';
import 'package:kuberai_mobile/assistant/insights_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_response.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';
import 'package:kuberai_mobile/assistant/deep_analysis.dart';
import 'package:kuberai_mobile/assistant/insights.dart';
import 'package:kuberai_mobile/assistant/dictation.dart';
import 'package:kuberai_mobile/assistant/purchase_calendar.dart';

import 'assistant_controller_test.dart' show TestStore, TestGateway;

void main() {
  final now = DateTime(2026, 12, 28);
  final nov = DateTime(2026, 11, 3);
  late Ledger db;
  setUp(() => db = Ledger(NativeDatabase.memory()));
  tearDown(() => db.close());
  final config = AssistantConfig.resolve(enabled: true)!;
  testWidgets(
    'missing data card opens existing historical editor without calling AI',
    (tester) async {
      final t = HttpAssistantTransport(
        config,
        session: () => null,
        createClient: () => throw StateError('unexpected network'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: InsightsScreen(
            analysis: true,
            ledger: db,
            language: AssistantLanguage.english,
            excluded: const {},
            now: () => now,
            transport: t,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).first, '100');
      await tester.enterText(find.byType(TextField).last, '4');
      await tester.ensureVisible(find.text('Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Entries · 0'), findsOneWidget);
      expect(find.textContaining('₹0.10'), findsOneWidget);
      expect(find.textContaining('Shopping'), findsOneWidget);
      await tester.ensureVisible(find.text('Add expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<BillEditor>(find.byType(BillEditor)).spentOn,
        DateTime(2026, 11),
      );
      expect((await db.overview(nov)).spent, 0);
    },
  );
  test('November is required, protected expenses excluded, low capacity gives a shortfall', () async {
    await db.spend('Older', 500, DateTime(2026, 10), tags: ['shopping']);
    await db.spend('Rent', 500, nov, tags: ['housing']);
    await db.spend('Movie', 700, nov, tags: ['entertainment']);
    await db.spend('Food', 8, nov, tags: ['dining']);
    SavingsEvidence? missing;
    Future<DeepAnalysisReview?> read() => DeepAnalysisReview.read(
      db,
      now,
      targetPaise: 100000,
      months: 1,
      excluded: {'entertainment'},
      onMissing: (e) => missing = e,
    );
    expect(await read(), isNull);
    expect(missing!.month, DateTime(2026, 11));
    expect(missing!.count, 1);
    expect(missing!.total, 8);
    expect(missing!.minimum, ('dining', 2));
    await db.spend('Tea', 2, nov, tags: ['dining']);
    final d = (await read())!;
    expect(d.evidence.capacity, 2);
    final snapshot = await d.validate(db, () => now, [
      for (final n in [1, 2])
        {
          'schemaVersion': 1,
          'categoryReductions': [
            {'category': 'dining', 'monthlyReductionPaise': n},
          ],
        },
    ]);
    expect(snapshot!.plans.last.shortfallPaise, 99998);
  });
  test(
    'matched dates, missing ranges, month length, completed preference',
    () async {
      await db.spend('Movie', 300, nov, tags: ['entertainment']);
      await db.spend('End', 500, DateTime(2026, 11, 30));
      List<TrendRange> missing = [];
      Future<FinancialSnapshot?> read() => FinancialSnapshot.read(
        db,
        InsightTopic.compare,
        now,
        onMissing: (m) => missing = m,
      );
      expect(await read(), isNull);
      expect(missing.map((m) => m.start), [
        DateTime(2026, 10),
        DateTime(2026, 12),
      ]);
      await db.spend('Tea', 100, DateTime(2026, 12, 5));
      final s = (await read())!;
      expect(s.monthToDate, isTrue);
      expect(s.amounts, {'spentPaise': 100, 'previousPaise': 300});
      expect((s.toJson()['facts'] as Map)['comparison'], 'monthToDate');
      expect(s.ranges.last.end, DateTime(2026, 11, 28));
      expect(
        FinancialSnapshot.periods(
          DateTime(2024, 3, 31),
          true,
        ).map((r) => r.end.day),
        [29, 29],
      );
      await db.spend('Older', 200, DateTime(2026, 10));
      final completed = (await read())!;
      expect(completed.monthToDate, isFalse);
      expect(completed.amounts['spentPaise'], 800);
    },
  );
  test('purchase discussion permits recorded budget, blocks claimed writes, figures and stale IDs', () async {
    await db.setBudget(now, 5000000);
    await db.spend('Item', 2792500, DateTime(2026, 12, 4), tags: ['shopping']);
    final s = (await FinancialSnapshot.read(
      db,
      InsightTopic.purchase,
      now,
      price: 1000000,
      reserve: 0,
    ))!;
    expect(s.available, 2207500);
    expect(s.available - s.amounts['pricePaise']!, 1207500);
    final a = Assessment.parse(s, {
      'action': 'fits',
      'snapshotId': s.id,
      'attention': false,
      'pressure': 'low',
    });
    var message =
        'The purchase fits your recorded budget. Check cash separately.';
    var id = s.id;
    final t = HttpAssistantTransport(
      config,
      session: () =>
          AssistantSession('test', now.add(const Duration(hours: 1))),
      now: () => now,
      createClient: () => MockClient((r) async {
        expect((jsonDecode(r.body)['history'] as List).length, 3);
        return http.Response(
          jsonEncode({'requestId': 'test', 'snapshotId': id, 'text': message}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    Future<String> ask() => t.discuss(
      a,
      'en-IN',
      question: 'Why?',
      history: List.filled(6, (question: null, text: 'Check cash.')),
    );
    expect(await ask(), message);
    for (final unsafe in [
      'I recorded your purchase.',
      'Spend ₹123.',
      'Pay ৯ now.',
      'Spend five hundred rupees.',
    ]) {
      message = unsafe;
      await expectLater(ask(), throwsA(isA<AssistantFailure>()));
    }
    id = 'wrong';
    message = 'Check cash.';
    await expectLater(ask(), throwsA(isA<AssistantFailure>()));
  });
  test(
    'category guidance uses fresh local cap, not a previous answer',
    () async {
      final store = TestStore(), gateway = TestGateway();
      final c = AssistantController(
        config,
        preferences: store,
        personalLedger: db,
        device: AssistantDevice(
          config,
          storage: store,
          createClient: gateway.create,
          now: () => now,
        ),
      );
      await c.load();
      await c.enable(consentGranted: true);
      await db.setLimit(now, 'shopping', 2000000);
      await db.spend(
        'Coat',
        1710000,
        DateTime(2026, 12, 3),
        tags: ['shopping'],
      );
      expect(await c.send('Should I spend less on shopping?'), isTrue);
      expect(c.exchanges.last.answer, contains('85.5%'));
      expect(c.exchanges.last.answer, contains('₹2,900.00'));
      expect(gateway.requests, isEmpty);
      c.dispose();
    },
  );
  test('native-script dates and prices stay separate in all languages', () {
    const zeros = '0०০௦౦०૦೦൦੦୦';
    for (final l in AssistantLanguage.values) {
      String native(String s) => s.replaceAllMapped(
        RegExp('[0-9]'),
        (m) =>
            String.fromCharCode(zeros.codeUnitAt(l.index) + int.parse(m[0]!)),
      );
      final source = native('3 ' + monthNames[l.index][10] + ' 2026 ₹450');
      final result = purchaseCalendar(source, now);
      expect(result.date, nov, reason: source);
      expect(result.moneyText.trim(), '₹450');
      final item = voice(source, ['450']).items.single;
      expect(item.date, nov);
      expect(item.paise, 45000);
    }
  });
  test('calendar review, corrections, future, multiple merchants and missing amount', () {
    final draft = voice(
      'I spent ₹450 at Reliance Smart on 3rd November and ₹120 at the tea shop on 8th November.',
      ['450', '120'],
      shops: ['Reliance Smart', 'tea shop'],
    );
    expect(draft.items.map((i) => i.date), [nov, DateTime(2026, 11, 8)]);
    expect(draft.items.last.merchant, 'tea shop');
    expect(
      voice('Spent 450 on the third of November', ['450']).items.single.date,
      nov,
    );
    expect(
      voice('Spent 450 on 3 November sorry 8 November', [
        '450',
      ]).items.single.date,
      DateTime(2026, 11, 8),
    );
    expect(purchaseCalendar('last Monday', now).date, DateTime(2026, 12, 21));
    expect(purchaseCalendar('গতকাল', now).date, DateTime(2026, 12, 27));
    expect(purchaseCalendar('आज', now).date, now);
    expect(voice('Spent 450 on 2026-11-03', ['450']).items.single.date, nov);
    expect(voice('Spent 450 on 03/11/2026', ['450']).items.single.date, isNull);
    expect(
      voice('Spent 450 on 23/11/2026', ['450']).items.single.date,
      DateTime(2026, 11, 23),
    );
    expect(
      voice('Spent 450 on 3 November 2026', [
        '450',
      ], raw: '500 sorry 450 on 3 November 2026').items.single.paise,
      45000,
    );
    for (final input in [
      'Paid on 3rd November',
      'Paid 3 on 3 November 2027',
      'Refunded 3 on 3 November',
      'Paid 3 or 4 on 3 November',
      'Paid on 3rd',
    ]) {
      expect(
        () => voice(input, ['3']),
        throwsA(isA<AssistantFailure>()),
        reason: input,
      );
    }
  });
  test('reviewed Assistant message coordinates dated purchases, edits and replays atomically', () async {
    final store = TestStore(), gateway = TestGateway();
    final c = AssistantController(
      config,
      preferences: store,
      personalLedger: db,
      device: AssistantDevice(
        config,
        storage: store,
        createClient: gateway.create,
        now: () => now,
      ),
    );
    await c.load();
    await c.enable(consentGranted: true);
    const text =
        'On 3rd November I went to a restaurant and spent ₹3000. On 8th November I went online shopping and spent ₹5000. On 12th November I went for movies and outings and spent ₹2000. On 17th November I spent ₹3000 on food delivery.';
    expect(await c.send(text), isTrue, reason: c.notice);
    expect(gateway.requests, isEmpty);
    final batch = c.exchanges.last.content.draft!;
    expect(batch.items.map((i) => batch.dateFor(i).day), [3, 8, 12, 17]);
    expect(batch.items.map((i) => i.category), [
      'dining',
      'shopping',
      'entertainment',
      'dining',
    ]);
    expect(batch.totalPaise, 1300000);
    expect((await db.overview(nov)).spent, 0);
    final edited = batch.revise(
      itemId: batch.items[1].operationId,
      when: DateTime(2026, 11, 9),
    );
    expect(edited.items.map((i) => edited.dateFor(i).day), [3, 9, 12, 17]);
    await c.review(c.exchanges.last, batch, save: true);
    expect(c.exchanges.last.content.draft!.state, DraftState.committed);
    await batch.commit(db);
    expect((await db.overview(nov)).spent, 1300000);
    expect((await db.overview(nov)).expenses.map((i) => i.date).toSet(), {
      '2026-11-03',
      '2026-11-08',
      '2026-11-12',
      '2026-11-17',
    });
    await expectLater(edited.commit(db), throwsStateError);
    c.dispose();
  });
}

VoiceProposal voice(
  String text,
  List<String> amounts, {
  List<String>? shops,
  String? raw,
}) => VoiceProposal.parse(
  {
    'kind': 'expense',
    'languageCode': 'en-IN',
    'text': text,
    'transcript': raw ?? text,
    'ambiguous': false,
    'items': [
      for (final (i, amount) in amounts.indexed)
        {
          'merchant': shops?[i],
          'description': null,
          'amount': amount,
          'category': null,
          'date': null,
        },
    ],
  },
  DateTime(2026, 12, 28),
  expense: true,
);
