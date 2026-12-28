import '../ledger.dart';
import 'savings_calculator.dart';
import 'insights.dart';
import 'assistant_tools.dart' show discretionaryCategories;

final class SavingsEvidence {
  SavingsEvidence(this.month, List<Expense> rows, Set<String> excluded)
    : categories = Set.unmodifiable(
        discretionaryCategories.difference(excluded),
      ),
      count = rows.where((e) => eligibleExpense(e, excluded)).length,
      totals = Map.unmodifiable(eligibleSpending(rows, excluded));
  final DateTime month;
  final int count;
  final Set<String> categories;
  final Map<String, int> totals;
  int get total => totals.values.fold(0, (a, b) => a + b);
  int get capacity => totals.values.fold(0, (a, b) => a + b ~/ 5);
  // Two distinct positive reductions require at least two paise of capacity.
  (String, int)? get minimum {
    if (capacity >= 2 || categories.isEmpty) return null;
    final best = categories.reduce(
      (a, b) => (totals[a] ?? 0) % 5 >= (totals[b] ?? 0) % 5 ? a : b,
    );
    return (best, (2 - capacity) * 5 - (totals[best] ?? 0) % 5);
  }
}

/// Local review input for specialist savings proposals. The gateway contract
/// determines which fields the consent screen can authorize for transmission.
final class DeepAnalysisReview {
  DeepAnalysisReview._(
    this.evidence,
    this.reviewedAt,
    this.month,
    this.monthlyTargetPaise,
    this.eligiblePaise,
    this.priorPaise,
    this.monthlyCommitmentsPaise,
    this._ledgerVersion,
    this._excluded,
  );

  final SavingsEvidence evidence;
  final DateTime reviewedAt;
  final DateTime month;
  final int monthlyTargetPaise;
  final Map<String, int> eligiblePaise;
  final Map<String, int> priorPaise;
  final int? monthlyCommitmentsPaise;

  Map<String, Object> payload() => {
    'schemaVersion': 1,
    'currency': 'INR',
    'consent': true,
    'generatedAt': reviewedAt.toUtc().toIso8601String(),
    'monthlyTargetPaise': monthlyTargetPaise,
    'eligiblePaise': eligiblePaise,
    if (priorPaise.isNotEmpty) 'priorPaise': priorPaise,
    if (monthlyCommitmentsPaise != null)
      'monthlyCommitmentsPaise': monthlyCommitmentsPaise!,
  };

  final (int, int) _ledgerVersion;
  final Set<String> _excluded;

  static Future<DeepAnalysisReview?> read(
    Ledger ledger,
    DateTime now, {
    required int targetPaise,
    required int months,
    Set<String> excluded = const {},
    void Function(SavingsEvidence)? onMissing,
  }) async {
    final monthly = monthlyGoal(targetPaise, months);
    if (monthly == null) return null;
    final exclusions = Set<String>.unmodifiable(excluded);
    final end = DateTime(now.year, now.month);
    final start = DateTime(now.year, now.month - 1);
    final version = await ledgerVersion(ledger);
    final rows = await ledger.expensesBetween(start, end);
    final prior = eligibleSpending(
      await ledger.expensesBetween(DateTime(now.year, now.month - 2), start),
      exclusions,
    );
    var recurring = 0;
    for (final item in await ledger.schedules()) {
      if (item.months == 1) recurring += item.paise;
    }
    if (await ledgerVersion(ledger) != version) return null;
    final evidence = SavingsEvidence(start, rows, exclusions);
    if (evidence.capacity < 2) {
      onMissing?.call(evidence);
      return null;
    }
    final eligible = Map.of(evidence.totals)
      ..removeWhere((_, amount) => amount < 5);
    return DeepAnalysisReview._(
      evidence,
      now,
      start,
      monthly,
      Map.unmodifiable(eligible),
      Map.unmodifiable(prior),
      recurring > 0 ? recurring : null,
      version,
      exclusions,
    );
  }

  Future<bool> current(Ledger ledger, DateTime now) async =>
      !now.isBefore(reviewedAt) &&
      now.difference(reviewedAt) < FinancialSnapshot.lifetime &&
      day(now) == day(reviewedAt) &&
      await ledgerVersion(ledger) == _ledgerVersion;

  /// Rebuild the existing Prism snapshot from the local ledger. The result
  /// still needs its own disclosure review before it is sent to Prism.
  Future<FinancialSnapshot?> validate(
    Ledger ledger,
    DateTime Function() now,
    List<Map<String, dynamic>> candidates,
  ) async {
    final started = now();
    if (!await current(ledger, started)) return null;
    if (candidates.length != 2) throw const FormatException();
    final alternatives = (
      StrategyCandidate.fromJson(candidates[0]),
      StrategyCandidate.fromJson(candidates[1]),
    );
    final snapshot = await FinancialSnapshot.read(
      ledger,
      InsightTopic.savings,
      started,
      target: monthlyTargetPaise,
      excluded: _excluded,
      alternatives: alternatives,
    );
    if (!await current(ledger, now())) return null;
    return snapshot;
  }
}
