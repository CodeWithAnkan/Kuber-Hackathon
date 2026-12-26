import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/home_widgets.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Ledger ledger;
  setUp(() => ledger = Ledger(NativeDatabase.memory()));
  tearDown(() => ledger.close());

  test('launcher cards render empty, partial and populated layouts at different sizes', () async {
    final now = DateTime.now();
    const targets = [
      {'id': 1, 'kind': 'today', 'width': 176, 'height': 176, 'density': 2.0},
      {
        'id': 2,
        'kind': 'analytics',
        'width': 360,
        'height': 176,
        'density': 2.0,
      },
      {'id': 3, 'kind': 'loans', 'width': 300, 'height': 120, 'density': 2.0},
      {'id': 4, 'kind': 'entry', 'width': 270, 'height': 48, 'density': 2.0},
    ];
    Future<List<Map>> render() async {
      final result = await renderWidgets(ledger, targets);
      final cards = result['cards'] as List<Map>;
      expect(cards, hasLength(4));
      for (final card in cards) {
        expect((card['image'] as List<int>).take(4), [137, 80, 78, 71]);
      }
      return cards;
    }

    final empty = await render();
    expect(empty.first['description'], contains('No daily limit'));
    expect(empty[2]['description'], contains('0 active loans'));
    await ledger.setBudget(now, 100000);
    await ledger.spend('Tea', 100, now, tags: ['dining']);
    expect((await render())[1]['description'], contains('Dining ₹1.00 100%'));
    await ledger.spend('Flat', 125000, now, tags: ['housing']);
    await ledger.spend('Bus', 4000, now, tags: ['transport']);
    final full = await render();
    expect(full.first['description'], contains('3 expenses'));
    expect(full[1]['description'], contains('Housing ₹1,250.00'));
  });

  test(
    'widgets follow local month, date, paid bills and primary tags',
    () async {
      final date = DateTime(2024, 12, 31);
      await ledger.spend('Tea', 100, date, tags: ['food', 'work']);
      await ledger.spend('Rice', 400, DateTime(2024, 12, 1), tags: ['food']);
      await ledger.add('WiFi', 500, date, paidOn: date, tags: ['home']);
      await ledger.add('Unpaid', 900, date);
      final current = await widgetSnapshot(ledger, date);
      expect(current['today'], money(600));
      expect(current['month'], money(1000));
      expect(current['date'], '31-12-2024');
      expect(
        current['categories'],
        unorderedEquals([
          {'name': 'food', 'amount': money(500), 'share': 50},
          {'name': 'home', 'amount': money(500), 'share': 50},
        ]),
      );
      final next = await widgetSnapshot(ledger, DateTime(2025));
      expect(next['today'], money(0));
      expect(next['month'], money(0));
      expect(next['categories'], isEmpty);
    },
  );

  test(
    'daily limit uses calendar days and preserves over-budget percentages',
    () async {
      final date = DateTime(2024, 2, 10);
      final empty = await widgetSnapshot(ledger, date);
      expect(empty['count'], 0);
      expect(empty['limit'], isNull);
      await ledger.setBudget(date, 290000);
      await ledger.spend('Food', 12500, date);
      final data = await widgetSnapshot(ledger, date);
      expect(data['count'], 1);
      expect(data['limit'], money(10000));
      expect(data['percent'], 125);
    },
  );

  test('loans include outstanding interest and only unpaid opted-in principal counts as spending', () async {
    final date = DateTime(2024, 1, 4);
    for (final borrowed in [true, false]) {
      await ledger.saveLoan(
        LoanTerms(
          person: 'Private name',
          borrowed: borrowed,
          principal: borrowed ? 3000 : 10000,
          start: date,
          days: 30,
          mode: InterestMode.fullTerm,
          rateBps: 1000,
          countAsSpending: !borrowed,
        ),
        operationId: 'loan-$borrowed',
      );
    }
    Future<Loan> lent() async =>
        (await ledger.loans()).firstWhere((l) => !l.terms.borrowed);
    final initial = await widgetSnapshot(ledger, date);
    expect(initial['lent'], money(11000));
    expect(initial['borrowed'], money(3300));
    expect(initial.toString(), isNot(contains('Private name')));
    await ledger.repay(await lent(), 500, date, operationId: 'interest');
    expect((await widgetSnapshot(ledger, date))['today'], money(10000));
    await ledger.repay(await lent(), 1500, date, operationId: 'mixed');
    final partial = await widgetSnapshot(ledger, date);
    expect(partial['lent'], money(9000));
    expect(partial['today'], money(9000));
    await ledger.repay(await lent(), 9000, date, operationId: 'settle');
    expect((await widgetSnapshot(ledger, date))['lentCount'], 0);
    await ledger.undoRepayment(await lent());
    expect(await widgetSnapshot(ledger, date), partial);
  });

  testWidgets('AI entry follows build flags and stays outside Family', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: LedgerScreen(ledger: ledger)),
      ),
    );
    await tester.pumpAndSettle();
    final entry = find.byTooltip('Kuber AI');
    final available = AssistantConfig.resolve() != null;
    expect(entry, available ? findsOneWidget : findsNothing);
    if (available) {
      final ai = tester.getCenter(entry);
      final add = tester.getCenter(find.byTooltip('Add bill'));
      expect(ai.dx, lessThan(add.dx));
      expect(ai.dy, closeTo(add.dy, 1));
      expect(entry.hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('Family').first);
    await tester.pumpAndSettle();
    expect(entry, findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Kuber AI'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personal').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Kuber AI'), available ? findsOneWidget : findsNothing);
    expect(find.textContaining('Demo access code'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cold launch and warm widget taps keep an open editor intact', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      widgetChannel,
      (call) async => call.method == 'initialAction' ? 'bill' : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(widgetChannel, null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: LedgerScreen(ledger: ledger)),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tapWidget(String action) async {
      await messenger.handlePlatformMessage(
        widgetChannel.name,
        widgetChannel.codec.encodeMethodCall(MethodCall('action', action)),
        null,
      );
      await tester.pumpAndSettle();
    }

    expect(find.text('Add a bill'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Grocer');
    await tapWidget('bill');
    await tapWidget('expense');
    expect(find.text('Grocer'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Save expense'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(await ledger.bills(), isEmpty);
    expect(await ledger.standaloneExpenses(), isEmpty);
    await tapWidget('analytics');
    expect(find.text('Month'), findsWidgets);
    await tapWidget('today');
    expect(find.byTooltip('Settings'), findsOneWidget);
    await tapWidget('loans');
    expect(find.text('Money lent'), findsOneWidget);
  });
}
