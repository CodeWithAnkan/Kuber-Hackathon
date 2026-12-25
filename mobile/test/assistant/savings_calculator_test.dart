import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/savings_calculator.dart';

void main() {
  SavingsCut cut(String category, int value) =>
      (category: category, proposedReductionPaise: value);
  final cuts = [
    cut('dining', 300000),
    cut('shopping', 350000),
    cut('subscription', 150000),
    cut('entertainment', 200000),
  ];
  SavingsPlan calculate(int target, List<SavingsCut> proposed) =>
      projectSavings(
        baselinePaise: 3240000,
        targetPaise: target,
        eligiblePaise: const {
          'dining': 650000,
          'shopping': 800000,
          'subscription': 250000,
          'entertainment': 400000,
        },
        cuts: proposed,
      );
  test('exact reductions and one-paise shortfall', () {
    final plan = calculate(1000000, cuts);
    expect(plan.projectedSpendPaise, 2240000);
    expect(plan.feasible, isTrue);
    expect(calculate(1200000, cuts).shortfallPaise, 200000);
    expect(calculate(1000001, cuts).shortfallPaise, 1);
    expect(calculate(1000000, []).feasible, isFalse);
  });
  test('reject invalid targets, duplicate, protected and excessive cuts', () {
    expect(() => calculate(0, cuts), throwsArgumentError);
    expect(() => calculate(1000000000000, cuts), throwsArgumentError);
    for (final extra in [
      cut('health', 1),
      cut('lending', 1),
      cut('shopping', -1),
      cut('shopping', 800001),
    ]) {
      expect(() => calculate(1, [extra]), throwsArgumentError);
    }
    expect(() => calculate(1, [cuts.first, cuts.first]), throwsArgumentError);
  });
  test('eligible totals must fit one exact, serializable baseline', () {
    SavingsPlan plan(int baseline, Map<String, int> eligible) => projectSavings(
      baselinePaise: baseline,
      targetPaise: 102,
      eligiblePaise: eligible,
      cuts: [cut('shopping', 101)],
    );
    final exact = plan(150, {'shopping': 101, 'dining': 49});
    expect(exact.projectedSpendPaise, 49);
    expect(exact.shortfallPaise, 1);
    expect(
      () => plan(150, {'shopping': 101, 'dining': 50}),
      throwsArgumentError,
    );
    expect(
      () => plan(150, {'shopping': 101, 'health': 1}),
      throwsArgumentError,
    );
    expect(
      () => plan(150, {'shopping': 101, 'dining': -1}),
      throwsArgumentError,
    );
    expect(
      () => plan(9007199254740992, {'shopping': 101}),
      throwsArgumentError,
    );
  });
}
