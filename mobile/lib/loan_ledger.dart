part of 'ledger.dart';

enum InterestMode { none, annual, fullTerm, prorated }

DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

class LoanTerms {
  LoanTerms({
    required this.person,
    required this.borrowed,
    this.countAsSpending = false,
    required this.principal,
    required DateTime start,
    required this.days,
    required this.mode,
    required this.rateBps,
  }) : start = calendarDay(start) {
    _validateEntry(person, principal);
    if ((borrowed && countAsSpending) ||
        principal > 999999999999 ||
        days < 1 ||
        days > 36500 ||
        this.start.isAfter(calendarDay(DateTime.now())) ||
        this.start.year < 1900 ||
        rateBps < 0 ||
        rateBps > 999999 ||
        (mode == InterestMode.none) != (rateBps == 0)) {
      throw ArgumentError('Invalid loan terms');
    }
  }

  final String person;
  final bool borrowed, countAsSpending;
  final int principal, days, rateBps;
  final DateTime start;
  final InterestMode mode;
  DateTime get due => start.add(Duration(days: days));

  // Keep fractions of a paise across payments. Round cumulative interest
  // only when allocating or displaying it, never once per day.
  int interest(BigInt principalDays) {
    if (mode == InterestMode.none) return 0;
    final (units, period) = switch (mode) {
      InterestMode.fullTerm => (BigInt.from(principal), 1),
      InterestMode.prorated => (principalDays, days),
      _ => (principalDays, 365),
    };
    final denominator = BigInt.from(period * 10000);
    return ((units * BigInt.from(rateBps) + (denominator >> 1)) ~/ denominator)
        .toInt();
  }

  int get maturityInterest =>
      interest(BigInt.from(principal) * BigInt.from(days));
}

class Repayment {
  const Repayment(
    this.id,
    this.date,
    this.amount,
    this.interest,
    this.expenseId,
  );
  final int id, amount, interest;
  final int? expenseId;
  final DateTime date;
}

class LoanBalance {
  const LoanBalance(this.principal, this.interest);
  final int principal, interest;
  int get total => principal + interest;

  int allocate(int amount) {
    if (amount < 1 || amount > total)
      throw ArgumentError('Invalid repayment amount');
    return min(amount, interest);
  }
}

class Loan {
  Loan(this.id, this.revision, this.terms)
    : _lastDate = terms.start,
      _remaining = terms.principal;

  final int id, revision;
  final LoanTerms terms;
  final _payments = <Repayment>[];
  List<Repayment> get payments => List.unmodifiable(_payments);
  DateTime _lastDate;
  DateTime get lastDate => _lastDate;
  int _remaining;
  int _interestPaid = 0;
  BigInt _principalDays = BigInt.zero;

  BigInt _accruedThrough(DateTime date) {
    final end = date.isAfter(terms.due) ? terms.due : date;
    final elapsed = max(0, end.difference(lastDate).inDays);
    return _principalDays + BigInt.from(_remaining) * BigInt.from(elapsed);
  }

  LoanBalance balance(DateTime date) {
    final when = calendarDay(date);
    if (when.isBefore(lastDate)) throw ArgumentError('Payment out of order');
    return LoanBalance(
      _remaining,
      terms.interest(_accruedThrough(when)) - _interestPaid,
    );
  }

  void _apply(Repayment payment) {
    final interest = balance(payment.date).allocate(payment.amount);
    if (payment.interest != interest ||
        (payment.expenseId != null) != (terms.borrowed && interest > 0)) {
      throw StateError('Inconsistent repayment');
    }
    _principalDays = _accruedThrough(payment.date);
    _interestPaid += interest;
    _remaining -= payment.amount - interest;
    _lastDate = payment.date;
    _payments.add(payment);
  }
}

class StaleLoan implements Exception {}

extension LoanLedger on Ledger {
  Future<void> _addLoansAndNotes() async {
    for (final table in ['bills', 'expenses']) {
      await customStatement(
        "ALTER TABLE $table ADD COLUMN note TEXT NOT NULL DEFAULT ''",
      );
    }
    await customStatement('''CREATE TABLE loans (
      id INTEGER PRIMARY KEY AUTOINCREMENT, operation_id TEXT NOT NULL UNIQUE,
      person TEXT NOT NULL, borrowed INTEGER NOT NULL CHECK(borrowed IN (0,1)),
      paise INTEGER NOT NULL CHECK(paise>0), start TEXT NOT NULL, days INTEGER NOT NULL,
      mode TEXT NOT NULL, rate_bps INTEGER NOT NULL, revision INTEGER NOT NULL DEFAULT 1
    )''');
    await customStatement('''CREATE TABLE repayments (
      id INTEGER PRIMARY KEY AUTOINCREMENT, operation_id TEXT NOT NULL UNIQUE,
      loan_id INTEGER NOT NULL REFERENCES loans(id), paid_on TEXT NOT NULL,
      paise INTEGER NOT NULL CHECK(paise>0), interest INTEGER NOT NULL,
      expense_id INTEGER UNIQUE REFERENCES expenses(id)
    )''');
    await customStatement(
      'CREATE INDEX payments_by_loan ON repayments(loan_id,id)',
    );
  }

  Future<List<Loan>> loans({int? id}) => transaction(() async {
    final variables = [if (id != null) Variable.withInt(id)];
    final records = await customSelect(
      'SELECT * FROM loans ${id == null ? "" : "WHERE id=?"} ORDER BY id DESC',
      variables: variables,
    ).get();
    final result = <int, Loan>{};
    for (final row in records) {
      final key = row.read<int>('id');
      result[key] = Loan(
        key,
        row.read<int>('revision'),
        LoanTerms(
          person: row.read<String>('person'),
          borrowed: row.read<int>('borrowed') == 1,
          countAsSpending: row.read<int>('count_as_spending') == 1,
          principal: row.read<int>('paise'),
          start: DateTime.parse(row.read<String>('start')),
          days: row.read<int>('days'),
          mode: InterestMode.values.byName(row.read<String>('mode')),
          rateBps: row.read<int>('rate_bps'),
        ),
      );
    }
    final payments = await customSelect(
      'SELECT * FROM repayments ${id == null ? "" : "WHERE loan_id=?"} ORDER BY id',
      variables: variables,
    ).get();
    for (final row in payments) {
      result[row.read<int>('loan_id')]!._apply(
        Repayment(
          row.read<int>('id'),
          calendarDay(DateTime.parse(row.read<String>('paid_on'))),
          row.read<int>('paise'),
          row.read<int>('interest'),
          row.readNullable<int>('expense_id'),
        ),
      );
    }
    return result.values.toList();
  });

  Future<void> saveLoan(
    LoanTerms terms, {
    required String operationId,
    Loan? original,
  }) => transaction(() async {
    final values = [
      terms.person.trim(),
      terms.borrowed ? 1 : 0,
      terms.principal,
      day(terms.start),
      terms.days,
      terms.mode.name,
      terms.rateBps,
      terms.countAsSpending ? 1 : 0,
    ];
    if (original == null) {
      await customStatement(
        '''INSERT INTO loans(person,borrowed,paise,start,days,mode,rate_bps,count_as_spending,operation_id)
          VALUES(?,?,?,?,?,?,?,?,?) ON CONFLICT(operation_id) DO NOTHING''',
        [...values, operationId],
      );
    } else {
      await _claimLoan(original);
      if ((await loans(id: original.id)).single.payments.isNotEmpty)
        throw StaleLoan();
      await customStatement(
        '''UPDATE loans SET person=?,borrowed=?,paise=?,start=?,days=?,mode=?,rate_bps=?,count_as_spending=?
          WHERE id=?''',
        [...values, original.id],
      );
    }
  });

  String _interestLabelFor(String person) => 'Loan interest · $person';

  Future<void> updateLoanDetails(
    Loan original,
    String person, {
    required bool countAsSpending,
  }) => transaction(() async {
    final name = person.trim();
    if (name.isEmpty) throw ArgumentError('Enter a name');
    await _claimLoan(original);
    await customStatement(
      'UPDATE loans SET person=?,count_as_spending=? WHERE id=?',
      [name, countAsSpending ? 1 : 0, original.id],
    );
    await customStatement(
      '''UPDATE expenses SET description=? WHERE id IN
         (SELECT expense_id FROM repayments WHERE loan_id=?)''',
      [_interestLabelFor(name), original.id],
    );
  });

  Future<void> deleteLoan(Loan original) => transaction(() async {
    await _claimLoan(original);
    final payments = (await loans(id: original.id)).single.payments;
    await customStatement('DELETE FROM repayments WHERE loan_id=?', [
      original.id,
    ]);
    for (final payment in payments) {
      if (payment.expenseId != null) {
        await customStatement('DELETE FROM expenses WHERE id=?', [
          payment.expenseId,
        ]);
      }
    }
    await customStatement('DELETE FROM loans WHERE id=?', [original.id]);
  });

  Future<void> _claimLoan(Loan original) async {
    await customStatement(
      'UPDATE loans SET revision=revision+1 WHERE id=? AND revision=?',
      [original.id, original.revision],
    );
    if ((await customSelect(
          'SELECT changes() AS n',
        ).getSingle()).read<int>('n') !=
        1) {
      throw StaleLoan();
    }
  }

  Future<void> repay(
    Loan original,
    int amount,
    DateTime date, {
    required String operationId,
  }) => transaction(() async {
    final replay = await customSelect(
      'SELECT loan_id,paise,paid_on FROM repayments WHERE operation_id=?',
      variables: [Variable.withString(operationId)],
    ).getSingleOrNull();
    if (replay != null) {
      if (replay.read<int>('loan_id') != original.id ||
          replay.read<int>('paise') != amount ||
          replay.read<String>('paid_on') != day(date))
        throw StaleLoan();
      return;
    }
    if (calendarDay(date).isAfter(calendarDay(DateTime.now())))
      throw ArgumentError('Future payment');
    await _claimLoan(original);
    final loan = (await loans(id: original.id)).single;
    final interest = loan.balance(date).allocate(amount);
    int? expense;
    if (loan.terms.borrowed && interest > 0) {
      await spend(
        _interestLabelFor(loan.terms.person),
        interest,
        date,
        tags: const ['interest'],
        operationId: 'loan:$operationId',
      );
      final inserted = await customSelect(
        'SELECT changes() AS n, last_insert_rowid() AS id',
      ).getSingle();
      if (inserted.read<int>('n') != 1) throw StaleLoan();
      expense = inserted.read<int>('id');
    }
    await customStatement(
      '''INSERT INTO repayments(operation_id,loan_id,paid_on,paise,interest,expense_id)
      VALUES(?,?,?,?,?,?)''',
      [operationId, loan.id, day(date), amount, interest, expense],
    );
  });

  Future<void> undoRepayment(Loan original) => transaction(() async {
    await _claimLoan(original);
    final latest = (await loans(id: original.id)).single.payments.last;
    await customStatement('DELETE FROM repayments WHERE id=?', [latest.id]);
    if (latest.expenseId != null) {
      await customStatement('DELETE FROM expenses WHERE id=?', [
        latest.expenseId,
      ]);
    }
  });
}
