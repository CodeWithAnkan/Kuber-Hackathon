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
  if (targetPaise <= 0 || targetPaise > maxPaise || baselinePaise <= 0)
    throw ArgumentError('Missing baseline or invalid target');
  final seen = <String>{};
  final plan = SavingsPlan(baselinePaise, targetPaise, cuts);
  for (final cut in plan.cuts) {
    final available = eligiblePaise[cut.category];
    if (!discretionaryCategories.contains(cut.category) ||
        !seen.add(cut.category) ||
        available == null ||
        available > baselinePaise ||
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
