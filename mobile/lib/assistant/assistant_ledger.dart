import '../ledger.dart';
import 'assistant_models.dart';

/// Pure projection of the injected ledger's transactional overview.
MonthSummary monthSummary(DateTime month, LedgerMonth overview) {
  final spent = overview.spent;
  final budget = overview.budget;
  return (
    month: monthKey(month),
    spentPaise: spent,
    budgetPaise: budget,
    remainingPaise: budget == null ? null : budget - spent,
    outstandingPaise: overview.outstanding,
  );
}
