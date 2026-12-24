import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/capture.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/loans.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Ledger db;
  final start = DateTime.utc(2024, 1, 1);
  DateTime after(int days) => start.add(Duration(days: days));

  setUp(() => db = Ledger(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<Loan> create(
    InterestMode mode, {
    bool borrowed = true,
    bool countAsSpending = false,
    int rate = 1000,
  }) async {
    await db.saveLoan(
      LoanTerms(
        person: 'Riya',
        borrowed: borrowed,
        countAsSpending: countAsSpending,
        principal: 1000000,
        start: start,
        days: 100,
        mode: mode,
        rateBps: rate,
      ),
      operationId: 'loan',
    );
    return (await db.loans()).single;
  }

  test(
    'only unpaid lent principal counts on the original day and month',
    () async {
      final loan = await create(
        InterestMode.fullTerm,
        borrowed: false,
        countAsSpending: true,
      );
      Future<Loan> current() async => (await db.loans()).single;
      Future<void> check(int amount) async {
        final entries = await db.expensesBetween(start, after(1));
        expect((await db.overview(start)).spent, amount);
        expect((await db.overview(after(50))).spent, 0);
        expect((await db.standaloneExpenses()).length, amount == 0 ? 0 : 1);
        if (amount == 0) {
          expect(entries, isEmpty);
        } else {
          expect(entries.single.paise, amount);
          expect(entries.single.lendingId, loan.id);
          expect(entries.single.managedByLoan, isTrue);
        }
      }

      await check(1000000);
      await db.repay(loan, 40000, after(50), operationId: 'interest');
      await check(1000000);
      final partial = await current();
      for (var i = 0; i < 2; i++) {
        await db.repay(partial, 260000, after(51), operationId: 'mixed');
      }
      await check(800000);
      await db.updateLoanDetails(
        await current(),
        'Riya',
        countAsSpending: false,
      );
      await check(0);
      await db.updateLoanDetails(
        await current(),
        'Riya',
        countAsSpending: true,
      );
      await check(800000);
      await db.repay(await current(), 800000, after(52), operationId: 'rest');
      await check(0);
      await db.undoRepayment(await current());
      await check(800000);
      await db.deleteLoan(await current());
      await check(0);
    },
  );

  test('borrowing cannot opt into principal spending', () async {
    await expectLater(
      create(InterestMode.fullTerm, countAsSpending: true),
      throwsArgumentError,
    );
  });

  test('batch rollback, retry and independent duplicate purchases', () async {
    final items = [
      for (final id in ['a', 'b'])
        (
          description: 'Milk',
          paise: 3200,
          tags: ['Food', 'food'],
          note: 'Fresh',
          operationId: id,
        ),
    ];
    await db.customStatement(
      """CREATE TRIGGER fail_second BEFORE INSERT ON expenses
        WHEN NEW.operation_id='b' BEGIN SELECT RAISE(ABORT,'failed'); END""",
    );
    await expectLater(db.spendItems(items, start), throwsA(anything));
    expect(await db.standaloneExpenses(), isEmpty);
    await db.customStatement('DROP TRIGGER fail_second');
    await db.spendItems(items, start);
    await db.spendItems(items, start);
    final rows = await db.standaloneExpenses();
    expect(rows, hasLength(2));
    expect(rows.first.tags, ['food']);
    expect(rows.first.note, 'Fresh');
    await db.updateExpense(
      rows.first,
      'Milk',
      3200,
      start,
      tags: ['food'],
      note: '',
    );
    await expectLater(
      db.deleteExpense(rows.first),
      throwsA(isA<StaleExpense>()),
    );
    expect((await db.standaloneExpenses()).first.note, isEmpty);
  });

  test(
    'bill notes count graphemes, follow the payment and stay on one occurrence',
    () async {
      final note = '👩🏽‍💻' * 50;
      await expectLater(
        db.add('Water', 100, start, note: '${note}x'),
        throwsArgumentError,
      );
      await db.add(
        'Water',
        100,
        start,
        repeatMonths: 1,
        paidOn: start,
        note: note,
      );
      final bill = (await db.bills()).single;
      expect((await db.expensesBetween(start, after(1))).single.note, note);
      await db.updateBill(
        bill,
        'Water',
        100,
        tags: [],
        invoice: null,
        due: start,
        note: '',
        includeFuture: true,
      );
      expect((await db.bills()).single.note, isEmpty);
      await expectLater(db.undoPayment(bill), throwsA(isA<StaleBill>()));
    },
  );

  test(
    'fixed full-term charge, interest expense protection, replay and undo',
    () async {
      final loan = await create(InterestMode.fullTerm);
      expect(loan.balance(after(50)).total, 1100000);
      Future<void> settle() =>
          db.repay(loan, 1100000, after(50), operationId: 'payment');
      await settle();
      await settle();
      final settled = (await db.loans()).single;
      expect(settled.balance(after(101)).total, 0);
      final entry = (await db.expensesBetween(start, after(101))).single;
      expect(entry.paise, 100000);
      expect(entry.loanInterest, isTrue);
      await expectLater(db.deleteExpense(entry), throwsA(isA<StaleExpense>()));
      await expectLater(
        db.updateExpense(entry, 'Other', 100, start, tags: []),
        throwsA(isA<StaleExpense>()),
      );
      await db.undoRepayment(settled);
      expect(await db.standaloneExpenses(), isEmpty);
      expect((await db.loans()).single.payments, isEmpty);
    },
  );

  test('annual accrual follows remaining principal, caps at maturity and rejects invalid dates', () async {
    final loan = await create(InterestMode.annual, rate: 3650, borrowed: false);
    await db.repay(loan, 550000, after(50), operationId: 'one');
    final current = (await db.loans()).single;
    expect(current.payments.single.interest, 50000);
    expect(current.balance(after(120)).total, 525000);
    await expectLater(
      db.repay(current, 1, after(49), operationId: 'early'),
      throwsArgumentError,
    );
    await expectLater(
      db.repay(current, 525001, after(100), operationId: 'extra'),
      throwsArgumentError,
    );
    await db.repay(current, 525000, after(120), operationId: 'last');
    expect(await db.standaloneExpenses(), isEmpty);
  });

  test(
    'prorated rate follows principal-days until the end of the term',
    () async {
      final loan = await create(InterestMode.prorated);
      expect(loan.balance(start).interest, 0);
      expect(loan.balance(after(50)).interest, 50000);
      expect(loan.balance(after(120)).interest, 100000);
      expect(loan.terms.maturityInterest, 100000);
      await db.repay(loan, 550000, after(50), operationId: 'first');
      final current = (await db.loans()).single;
      expect(current.balance(after(100)).total, 525000);
      await db.repay(current, 525000, after(120), operationId: 'second');
      expect((await db.loans()).single.balance(after(120)).total, 0);
      expect(sumOf(await db.standaloneExpenses()), 75000);
    },
  );

  test('picker uses day-month-year and rejects nonexistent days', () async {
    final dates = await const KuberDateDelegate().load(const Locale('en'));
    expect(dates.formatCompactDate(DateTime(2024, 2, 9)), '09-02-2024');
    expect(dates.parseCompactDate('29-02-2024'), DateTime(2024, 2, 29));
    expect(dates.parseCompactDate('29-02-2025'), isNull);
    expect(day(DateTime(2024, 2, 9)), '2024-02-09');
  });

  test('annual fractional paise carry over across payments', () async {
    final loan = await create(InterestMode.annual, rate: 1);
    expect(loan.balance(after(2)).interest, 1);
    await db.repay(loan, 1, after(2), operationId: 'one');
    expect((await db.loans()).single.balance(after(4)).interest, 0);
  });

  test('a payoff can exceed the principal input limit', () {
    const payoff = '11000000000.00';
    expect(parsePaise(payoff), isNull);
    expect(parsePaise(payoff, maxDigits: 15), 1100000000000);
  });

  test('loan terms are editable until the first repayment', () async {
    final original = await create(InterestMode.none, rate: 0);
    final terms = LoanTerms(
      person: 'Riya',
      borrowed: true,
      principal: 20000,
      start: start,
      days: 30,
      mode: InterestMode.fullTerm,
      rateBps: 500,
    );
    await db.saveLoan(terms, original: original, operationId: 'edit');
    final updated = (await db.loans()).single;
    expect(updated.balance(start).total, 21000);
    await db.repay(updated, 500, start, operationId: 'partial');
    final current = (await db.loans()).single;
    await expectLater(
      db.saveLoan(terms, original: current, operationId: 'late'),
      throwsA(isA<StaleLoan>()),
    );
    expect(current.balance(start).interest, 500);
    expect(current.balance(start).principal, 20000);
  });

  test(
    'two competing settlements cannot overpay a zero-interest loan',
    () async {
      final loan = await create(InterestMode.none, rate: 0);
      Future<bool> settle(String id) async {
        try {
          await db.repay(loan, 1000000, start, operationId: id);
          return true;
        } on StaleLoan {
          return false;
        }
      }

      expect(
        await Future.wait([settle('one'), settle('two')]),
        unorderedEquals([true, false]),
      );
      expect((await db.loans()).single.payments, hasLength(1));
      expect(await db.standaloneExpenses(), isEmpty);
    },
  );

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    expect(target, findsOneWidget);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  test(
    'stale and failed loan deletions leave linked payments intact',
    () async {
      final original = await create(InterestMode.fullTerm);
      await db.repay(original, 50000, start, operationId: 'first');
      final loan = (await db.loans()).single;
      await expectLater(db.deleteLoan(original), throwsA(isA<StaleLoan>()));
      await db.customStatement(
        """CREATE TRIGGER fail_delete BEFORE DELETE ON loans
      BEGIN SELECT RAISE(ABORT,'failed'); END""",
      );
      await expectLater(db.deleteLoan(loan), throwsA(anything));
      expect((await db.loans()).single.payments.single.amount, 50000);
      expect((await db.standaloneExpenses()).single.paise, 50000);
    },
  );

  testWidgets(
    'loan menu edits, cancels deletion and removes only linked spending',
    (tester) async {
      await create(InterestMode.fullTerm);
      await db.spend('Tea', 3000, start);
      await tester.pumpWidget(
        MaterialApp(theme: carbonTheme(), home: LoansPage(db)),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Money borrowed');
      Future<void> menu(String name, String action) async {
        final button = find.byTooltip('Actions for $name');
        final center = tester.getCenter(find.byIcon(Icons.more_vert));
        final label = tester.getRect(find.text(name));
        expect(center.dx, greaterThan(label.right));
        expect(center.dy, closeTo(label.center.dy, 1));
        final theme = Theme.of(tester.element(button));
        expect(theme.splashFactory, NoSplash.splashFactory);
        expect(theme.highlightColor, Colors.transparent);
        await tester.tap(button);
        await tester.pumpAndSettle();
        await tap(tester, action);
      }

      await menu('Riya', 'Edit');
      await tester.enterText(find.byType(TextFormField).at(1), '1000');
      await tap(tester, 'Save changes');
      expect((await db.loans()).single.terms.principal, 100000);
      await tap(tester, 'Riya');
      await tap(tester, 'Record repayment');
      await tester.enterText(find.byType(TextFormField), '50');
      await tap(tester, 'Save repayment');
      await menu('Riya', 'Edit');
      await tester.enterText(find.byType(TextFormField), 'Ria');
      await tap(tester, 'Save changes');
      expect(
        (await db.standaloneExpenses()).any(
          (e) => e.label == 'Loan interest · Ria',
        ),
        isTrue,
      );
      await menu('Ria', 'Delete');
      expect(find.textContaining('₹50.00 in linked interest'), findsOneWidget);
      await tap(tester, 'Keep');
      expect((await db.loans()).single.payments, hasLength(1));
      await menu('Ria', 'Delete');
      await tap(tester, 'Delete loan');
      expect(await db.loans(), isEmpty);
      expect((await db.standaloneExpenses()).single.label, 'Tea');
    },
  );

  testWidgets('bulk entry retains row tags and saves vendor, total and notes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: BillEditor(ledger: db, expense: true)),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'Store');
    await tester.enterText(fields.at(1), 'Milk');
    await tester.enterText(fields.at(2), '20');
    await tester.enterText(fields.at(3), 'food');
    await tester.enterText(fields.at(4), 'Morning');
    await tap(tester, 'Add another item');
    expect(find.text('Store'), findsOneWidget);
    await tester.enterText(fields.at(5), 'Soap');
    await tester.enterText(fields.at(6), '30');
    await tester.enterText(fields.at(7), 'home');
    await tap(tester, 'Use the same tags for all items');
    await tap(tester, 'Use the same tags for all items');
    expect(find.text('Total ₹50.00'), findsOneWidget);
    await tap(tester, 'Save expenses');
    final rows = await db.standaloneExpenses();
    expect(rows.first.label, 'Store · Soap');
    expect(rows.first.tags, ['home']);
    expect(rows.last.tags, ['food']);
    expect(rows.last.note, 'Morning');
  });

  testWidgets('expanded loans slide together without replaying progress', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(345, 750);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final lent = await create(InterestMode.none, borrowed: false, rate: 0);
    await db.repay(lent, 500000, start, operationId: 'half');
    await db.saveLoan(
      LoanTerms(
        person: 'Anish',
        borrowed: true,
        principal: 20000,
        start: start,
        days: 30,
        mode: InterestMode.none,
        rateBps: 0,
      ),
      operationId: 'borrowed',
    );
    final bucket = PageStorageBucket();
    Widget screen() => MaterialApp(
      theme: carbonTheme(),
      home: PageStorage(bucket: bucket, child: LoansPage(db)),
    );
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    await tap(tester, 'Riya');
    await tap(tester, 'Loan terms');
    final pill = find.byKey(const Key('loan-direction-pill'));
    final left = tester.getCenter(pill).dx;
    final right = tester.getCenter(find.text('Money borrowed')).dx;
    final startX = tester.getCenter(find.text('Riya')).dx;
    await tester.tap(find.text('Money borrowed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getCenter(pill).dx, inExclusiveRange(left, right));
    expect(tester.getCenter(find.text('Riya')).dx, lessThan(startX));
    await tester.pumpAndSettle();
    await tap(tester, 'Anish');
    await tap(tester, 'Loan terms');
    await tester.tap(find.text('Money lent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('₹5000.00'), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Started'), findsOneWidget);
    expect(find.text('Anish'), findsNothing);
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.strokeAlign, CircularProgressIndicator.strokeAlignInside);
    final ring = tester.getRect(find.byType(CircularProgressIndicator));
    final innerRadius = ring.width / 2 - indicator.strokeWidth!;
    for (final label in ['50%', 'paid']) {
      final bounds = tester.getRect(find.text(label));
      for (final corner in [bounds.topLeft, bounds.bottomRight]) {
        expect((corner - ring.center).distance, lessThan(innerRadius - 2));
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('50%'), findsOneWidget);
  });

  testWidgets('lending opts into spending only when checked', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: carbonTheme(), home: LoansPage(db)),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Add money lent');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Riya');
    await tester.enterText(fields.at(1), '100');
    await tester.enterText(fields.at(2), '10');
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
    await tap(tester, 'Count as spending');
    await tap(tester, 'Save loan');
    expect((await db.standaloneExpenses()).single.paise, 10000);
  });

  testWidgets('loan form and settle today use the displayed payoff', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(345, 750);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(theme: carbonTheme(), home: LoansPage(db)),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Money borrowed');
    await tap(tester, 'Add money borrowed');
    expect(find.text('Count as spending'), findsNothing);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Riya');
    await tester.enterText(fields.at(1), '100');
    await tester.enterText(fields.at(2), '10');
    await tap(tester, 'No interest');
    await tap(tester, 'Full-term simple interest');
    await tester.enterText(fields.at(3), '10');
    await tap(tester, 'Prorated');
    await tap(tester, 'Save loan');
    expect((await db.loans()).single.terms.mode, InterestMode.prorated);
    await tap(tester, 'Riya');
    await tap(tester, 'Record repayment');
    await tap(tester, 'Settle today · ₹100.00');
    expect(find.text('Balance after payment'), findsOneWidget);
    await tap(tester, 'Save repayment');
    expect((await db.loans()).single.balance(DateTime.now()).total, 0);
    await tap(tester, 'Repayments (1)');
    await tap(tester, 'Undo latest repayment');
    await tap(tester, 'Undo');
    expect((await db.loans()).single.payments, isEmpty);
  });
}
