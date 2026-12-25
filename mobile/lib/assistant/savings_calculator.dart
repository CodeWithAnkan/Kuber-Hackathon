import 'assistant_models.dart';
import 'assistant_tools.dart' show discretionaryCategories, maxPaise;

/// The caller supplies eligible totals from the last completed month, omitting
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
