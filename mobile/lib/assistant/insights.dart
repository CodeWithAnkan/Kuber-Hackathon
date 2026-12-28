import '../ledger.dart';
import 'assistant_models.dart';
import 'assistant_tools.dart';
import 'savings_calculator.dart';

enum InsightTopic { budget, category, purchase, savings, bills, compare }

enum Pressure { low, moderate, high }

/// Round up to the nearest paisa so the last instalment can be smaller.
int? monthlyGoal(int? total, int? months) {
  if (total == null ||
      total <= 0 ||
      total > maxPaise ||
      months == null ||
      months <= 0)
    return null;
  return 1 + (total - 1) ~/ months;
}

Map<String, int> _breakdown(Iterable<Expense> rows) {
  final totals = <String, int>{};
  for (final e in rows) {
    final tag = e.category.trim().toLowerCase();
    final key = assistantCategories.contains(tag) ? tag : 'other';
    totals[key] = (totals[key] ?? 0) + e.paise;
  }
  return Map.unmodifiable(totals);
}

enum InsightAction {
  watch,
  review,
  fits,
  lower,
  wait,
  first,
  second,
  due,
  recurring,
}

/// Same-connection writes and changes committed on other SQLite connections.
Future<(int, int)> ledgerVersion(Ledger ledger) async {
  final row = await ledger
      .customSelect(
        'SELECT total_changes() AS local_count, data_version FROM pragma_data_version',
      )
      .getSingle();
  return (row.read<int>('local_count'), row.read<int>('data_version'));
}

/// Candidate amounts are monthly. The caller supplies the target independently.
/// Free text, model IDs and merchant names have no place in an assessment.
final class StrategyCandidate {
  StrategyCandidate(Iterable<SavingsCut> cuts) : cuts = List.unmodifiable(cuts);
  final List<SavingsCut> cuts;
  factory StrategyCandidate.fromJson(Map<String, dynamic> json) {
    final rows = json['categoryReductions'];
    if (json.length != 2 ||
        json['schemaVersion'] is! int ||
        json['schemaVersion'] != 1 ||
        rows is! List ||
        rows.isEmpty ||
        rows.length > 4)
      throw const FormatException();
    return StrategyCandidate(
      rows.map((r) {
        if (r is! Map ||
            r.length != 2 ||
            r['category'] is! String ||
            r['monthlyReductionPaise'] is! int)
          throw const FormatException();
        return (
          category: r['category'] as String,
          proposedReductionPaise: r['monthlyReductionPaise'] as int,
        );
      }),
    );
  }
  SavingsPlan evaluate(int spent, int target, Map<String, int> eligible) {
    if (cuts.isEmpty ||
        cuts.any(
          (c) =>
              c.proposedReductionPaise <= 0 ||
              c.proposedReductionPaise > (eligible[c.category] ?? 0) ~/ 5,
        ))
      throw const FormatException();
    return projectSavings(
      baselinePaise: spent,
      targetPaise: target,
      eligiblePaise: eligible,
      cuts: cuts,
    );
  }
}

typedef TrendRange = ({DateTime start, DateTime end});
typedef DiscussionTurn = ({String? question, String text});

final class FinancialSnapshot {
  static const lifetime = Duration(minutes: 2);

  FinancialSnapshot._(
    this.topic,
    this.created,
    this._version,
    Map<String, int> values, {
    this.monthToDate = false,
    this.category,
    this.plans = const [],
    this.spending = const {},
    this.previous = const {},
  }) : amounts = Map.unmodifiable(values) {
    if (values.values.any((n) => n < 0 || n > 9007199254740991))
      throw const FormatException();
  }
  final String id = newOperationId();
  final InsightTopic topic;
  final DateTime created;
  final (int, int) _version;
  final String? category;
  final bool monthToDate;
  static List<TrendRange> periods(DateTime now, bool partial) {
    final last = DateTime(now.year, now.month, 0).day;
    final days = now.day < last ? now.day : last;
    return [
      for (final offset in partial ? [0, 1] : [1, 2])
        (
          start: DateTime(now.year, now.month - offset),
          end: partial
              ? DateTime(now.year, now.month - offset, days)
              : DateTime(now.year, now.month - offset + 1, 0),
        ),
    ];
  }

  List<TrendRange> get ranges => periods(created, monthToDate);
  String get usedPercent {
    final cap = amounts['budgetPaise']!;
    final tenths = (amounts['spentPaise']! * 1000 + cap ~/ 2) ~/ cap;
    return (tenths ~/ 10).toString() +
        (tenths % 10 == 0 ? '' : '.' + (tenths % 10).toString()) +
        '%';
  }

  final Map<String, int> amounts;
  final List<SavingsPlan> plans;
  // Local detail only. Never serialize into the shared aggregate contract.
  final Map<String, int> spending, previous;
  int get available =>
      amounts['budgetPaise']! -
      amounts['spentPaise']! -
      (amounts['outstandingPaise'] ?? 0) -
      (amounts['reservePaise'] ?? 0);
  Map<String, Object> toJson() => {
    'schemaVersion': 1,
    'currency': 'INR',
    'snapshotId': id,
    'generatedAt': created.toUtc().toIso8601String(),
    'asOf': day(created),
    'facts': {
      'topic': topic.name,
      if (topic == InsightTopic.compare) ...{
        'comparison': monthToDate ? 'monthToDate' : 'completed',
        'periods': [
          for (final range in ranges)
            {'start': day(range.start), 'end': day(range.end)},
        ],
      },
      if (category != null) 'category': category,
      ...amounts,
    },
  };
  Future<bool> current(Ledger ledger, DateTime now) async =>
      !now.isBefore(created) &&
      now.difference(created) < lifetime &&
      day(now) == day(created) &&
      await ledgerVersion(ledger) == _version;

  /// A null result means that the selected period lacks required evidence.
  static Future<FinancialSnapshot?> read(
    Ledger ledger,
    InsightTopic topic,
    DateTime now, {
    String? category,
    int? target,
    int? price,
    int? reserve,
    Set<String> excluded = const {},
    (StrategyCandidate, StrategyCandidate)? alternatives,
    void Function(List<TrendRange>)? onMissing,
  }) async {
    final version = await ledgerVersion(ledger);
    final start = DateTime(now.year, now.month);
    final previous = DateTime(now.year, now.month - 1);
    return ledger.transaction(() async {
      FinancialSnapshot build(
        Map<String, int> values, {
        bool monthToDate = false,
        String? category,
        List<SavingsPlan> plans = const [],
        Map<String, int> spending = const {},
        Map<String, int> previous = const {},
      }) => FinancialSnapshot._(
        topic,
        now,
        version,
        values,
        category: category,
        monthToDate: monthToDate,
        plans: List.unmodifiable(plans),
        spending: spending,
        previous: previous,
      );
      int sum(Iterable<Expense> rows) => rows.fold(0, (n, e) => n + e.paise);
      if (topic == InsightTopic.compare) {
        final missing = <TrendRange>{};
        for (final partial in [false, true]) {
          final ranges = periods(now, partial);
          final rows = <List<Expense>>[];
          for (final range in ranges) {
            final end = range.end;
            final entries = await ledger.expensesBetween(
              range.start,
              DateTime(end.year, end.month, end.day + 1),
            );
            if (sum(entries) <= 0) missing.add(range);
            rows.add(entries);
          }
          if (rows.every((items) => sum(items) > 0))
            return build(
              {'spentPaise': sum(rows.first), 'previousPaise': sum(rows.last)},
              monthToDate: partial,
              spending: _breakdown(rows.first),
              previous: _breakdown(rows.last),
            );
        }
        onMissing?.call(missing.toList());
        return null;
      }
      if (topic == InsightTopic.savings) {
        final entries = await ledger.expensesBetween(previous, start);
        final spent = sum(entries);
        if (spent <= 0) return null;
        if (target == null || target <= 0 || target > maxPaise) return null;
        final eligible = eligibleSpending(entries, excluded);
        StrategyCandidate option(int divisor) => StrategyCandidate([
          for (final e in eligible.entries)
            if (e.value >= divisor)
              (category: e.key, proposedReductionPaise: e.value ~/ divisor),
        ]);
        final pair = alternatives ?? (option(10), option(5));
        if (pair.$1.cuts.isEmpty || pair.$2.cuts.isEmpty) return null;
        final plans = [
          for (final c in [pair.$1, pair.$2])
            c.evaluate(spent, target, eligible),
        ];
        final a = plans.first.potentialReductionPaise,
            b = plans.last.potentialReductionPaise;
        if (a == b) return null;
        return build({
          'spentPaise': spent,
          'targetPaise': target,
          'firstPaise': a,
          'secondPaise': b,
        }, plans: plans);
      }
      if (topic == InsightTopic.bills) {
        final today = day(now),
            end = day(DateTime(now.year, now.month, now.day + 7));
        int total = 0, late = 0, soon = 0, monthly = 0, annual = 0;
        for (final bill in await ledger.bills()) {
          if (bill.paidOn != null) continue;
          total += bill.paise;
          final due = bill.due;
          if (due == null) continue;
          if (due.compareTo(today) < 0) {
            late += bill.paise;
          } else if (due.compareTo(end) < 0) {
            soon += bill.paise;
          }
        }
        for (final s in await ledger.schedules()) {
          if (s.months == 1) monthly += s.paise;
          if (s.months == 12) annual += s.paise;
        }
        if (total == 0 && monthly == 0 && annual == 0) return null;
        return build({
          'outstandingPaise': total,
          'overduePaise': late,
          'soonPaise': soon,
          'monthlyPaise': monthly,
          'annualPaise': annual,
        });
      }
      final month = await ledger.overview(start);
      final entries = month.expenses.where(
        (e) => e.date.compareTo(day(now)) <= 0,
      );
      if (topic == InsightTopic.category) {
        if (!assistantCategories.contains(category)) return null;
        final cap = month.limits[category]?.paise;
        if (cap == null || cap <= 0) return null;
        return build({
          'budgetPaise': cap,
          'spentPaise': sum(
            entries.where((e) => e.category.trim().toLowerCase() == category),
          ),
        }, category: category);
      }
      final budget = month.budget;
      if (budget == null || budget <= 0) return null;
      if (topic == InsightTopic.purchase &&
          (price == null ||
              price <= 0 ||
              price > maxPaise ||
              reserve == null ||
              reserve < 0 ||
              reserve > maxPaise))
        return null;
      return build(
        {
          'budgetPaise': budget,
          'spentPaise': sum(entries),
          if (topic == InsightTopic.purchase) ...{
            'pricePaise': price!,
            'reservePaise': reserve!,
            'outstandingPaise': month.outstanding,
          },
        },
        spending: topic == InsightTopic.budget ? _breakdown(entries) : const {},
      );
    });
  }
}

final class Assessment {
  Assessment._(this.snapshot, this.action, this.pressure, this.attention);
  final FinancialSnapshot snapshot;
  final InsightAction action;
  final Pressure pressure;
  final bool attention;
  factory Assessment.parse(
    FinancialSnapshot source,
    Map<String, dynamic> data,
  ) {
    const bad = AssistantFailure(FailureCode.upstreamBadResponse);
    final a = InsightAction.values
        .where((v) => v.name == data['action'])
        .firstOrNull;
    final p = Pressure.values
        .where((v) => v.name == data['pressure'])
        .firstOrNull;
    if (data['snapshotId'] != source.id ||
        a == null ||
        p == null ||
        data['attention'] is! bool)
      throw bad;
    final f = source.amounts;
    final allowed = switch (source.topic) {
      InsightTopic.bills =>
        a == InsightAction.due && f['outstandingPaise']! > 0 ||
            a == InsightAction.recurring &&
                f['overduePaise'] == 0 &&
                f['soonPaise'] == 0 &&
                (f['annualPaise']! > 0 || f['monthlyPaise']! > 0),
      InsightTopic.purchase =>
        a == InsightAction.wait ||
            a == InsightAction.fits && source.available >= f['pricePaise']! ||
            a == InsightAction.lower && source.available > 0,
      InsightTopic.savings =>
        a == InsightAction.first || a == InsightAction.second,
      _ => a == InsightAction.review || a == InsightAction.watch,
    };
    if (!allowed) throw bad;
    return Assessment._(source, a, p, data['attention'] as bool);
  }
  Map<String, Object> toJson() => {
    'snapshotId': snapshot.id,
    'action': action.name,
    'pressure': pressure.name,
    'attention': attention,
  };
}
