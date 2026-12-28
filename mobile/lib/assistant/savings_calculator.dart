import '../ledger.dart';
import 'assistant_models.dart';
import 'assistant_tools.dart' show discretionaryCategories, maxPaise;

/// The caller supplies eligible totals from the selected period, omitting
/// protected obligations and any categories the user excluded.
SavingsPlan projectSavings({
  required int baselinePaise,
  required int targetPaise,
  required Map<String, int> eligiblePaise,
  required Iterable<SavingsCut> cuts,
}) {
  if (targetPaise <= 0 ||
      targetPaise > maxPaise ||
      baselinePaise <= 0 ||
      baselinePaise > 9007199254740991) {
    throw ArgumentError('Missing baseline or invalid target');
  }
  // A category can only contribute once to the approved monthly total.
  var unallocated = baselinePaise;
  for (final entry in eligiblePaise.entries) {
    if (!discretionaryCategories.contains(entry.key) ||
        entry.value < 0 ||
        entry.value > unallocated) {
      throw ArgumentError('Inconsistent eligible spending');
    }
    unallocated -= entry.value;
  }
  final seen = <String>{};
  final plan = SavingsPlan(baselinePaise, targetPaise, cuts);
  for (final cut in plan.cuts) {
    final available = eligiblePaise[cut.category];
    if (!discretionaryCategories.contains(cut.category) ||
        !seen.add(cut.category) ||
        available == null ||
        cut.proposedReductionPaise < 0 ||
        cut.proposedReductionPaise > maxPaise ||
        cut.proposedReductionPaise > available) {
      throw ArgumentError('Invalid spending reduction');
    }
  }
  if (plan.projectedSpendPaise < 0)
    throw ArgumentError('Inconsistent spending totals');
  return plan;
}

typedef LocalProjection = ({
  DateTime start,
  bool partial,
  SavingsPlan plan,
  int commitments,
  DateTime? comparisonStart,
  int? comparisonPaise,
  int? monthlyScenarioPaise,
});

bool eligibleExpense(Expense e, Set<String> excluded) {
  final category = e.category.trim().toLowerCase();
  return !e.managedByLoan &&
      e.billId == null &&
      !excluded.contains(category) &&
      discretionaryCategories.contains(category);
}

Map<String, int> eligibleSpending(
  Iterable<Expense> entries,
  Set<String> excluded,
) {
  final totals = <String, int>{};
  for (final e in entries) {
    final category = e.category.trim().toLowerCase();
    if (!eligibleExpense(e, excluded)) continue;
    totals[category] = (totals[category] ?? 0) + e.paise;
  }
  return totals;
}

typedef _Activity = ({DateTime start, int total, Map<String, int> eligible});

/// The smallest useful cut is one paise at the 20% cap. An explicit month
/// always stands on its own, even if all spending is protected.
Future<LocalProjection?> suggestSavings(
  Ledger ledger,
  DateTime now,
  int target,
  Set<String> excluded, {
  int? offset,
}) => ledger.transaction(() async {
  if (offset != null && (offset < 0 || offset > 12))
    throw ArgumentError.value(offset);
  _Activity? first, selected, comparison;
  for (var age = offset ?? 0; age <= 12; age++) {
    final start = DateTime(now.year, now.month - age);
    final end = age == 0
        ? DateTime(now.year, now.month, now.day + 1)
        : DateTime(start.year, start.month + 1);
    final entries = await ledger.expensesBetween(start, end);
    if (entries.isEmpty) {
      if (offset != null && age == offset) return null;
      continue;
    }
    final activity = (
      start: start,
      total: entries.fold<int>(0, (sum, e) => sum + e.paise),
      eligible: eligibleSpending(entries, excluded),
    );
    if (activity.total <= 0) {
      if (offset == age) return null;
      continue;
    }
    if (selected != null) {
      comparison = activity;
      break;
    }
    first ??= activity;
    if (offset != null || activity.eligible.values.any((v) => v >= 5))
      selected = activity;
  }
  final base = selected ?? first;
  if (base == null) return null;
  final sorted = base.eligible.entries.toList()
    ..sort((a, b) {
      final diff = b.value.compareTo(a.value);
      return diff == 0 ? a.key.compareTo(b.key) : diff;
    });
  final cuts = <SavingsCut>[];
  var needed = target;
  for (final e in sorted) {
    final amount = (e.value ~/ 5).clamp(0, needed);
    if (amount > 0) cuts.add((category: e.key, proposedReductionPaise: amount));
    needed -= amount;
  }
  final plan = projectSavings(
    baselinePaise: base.total,
    targetPaise: target,
    eligiblePaise: base.eligible,
    cuts: cuts,
  );
  // Replay only supported cuts against an actual completed month. Never
  // multiply a partial month's spending or claim that spent money was saved.
  int? scenario;
  if (comparison != null && cuts.isNotEmpty) {
    final supported = cuts.fold<int>(
      0,
      (sum, cut) =>
          sum +
          cut.proposedReductionPaise.clamp(
            0,
            (comparison!.eligible[cut.category] ?? 0) ~/ 5,
          ),
    );
    if (supported > 0) scenario = comparison.total - supported;
  }
  return (
    start: base.start,
    partial: monthKey(base.start) == monthKey(now),
    plan: plan,
    commitments: (await ledger.schedules()).length,
    comparisonStart: comparison?.start,
    comparisonPaise: comparison?.total,
    monthlyScenarioPaise: scenario,
  );
});
