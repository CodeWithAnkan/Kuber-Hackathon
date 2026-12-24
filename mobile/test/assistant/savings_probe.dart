import 'dart:convert';
import 'dart:io';

import 'package:kuberai_mobile/assistant/savings_calculator.dart';

// Test-only bridge. The Node smoke test sends a synthetic breakdown and
// gateway-validated proposals on stdin. Never open a database here.
Future<void> main() async {
  final input = jsonDecode(await stdin.transform(utf8.decoder).join()) as Map;
  final plan = projectSavings(
    baselinePaise: input['baselinePaise'] as int,
    targetPaise: input['targetPaise'] as int,
    eligiblePaise: Map<String, int>.from(input['eligiblePaise'] as Map),
    cuts: (input['cuts'] as List).map(
      (cut) => (
        category: cut['category'] as String,
        proposedReductionPaise: cut['proposedReductionPaise'] as int,
      ),
    ),
  );
  stdout.write(
    jsonEncode({
      'baselinePaise': plan.baselinePaise,
      'targetPaise': plan.targetPaise,
      'potentialReductionPaise': plan.potentialReductionPaise,
      'projectedSpendPaise': plan.projectedSpendPaise,
      'shortfallPaise': plan.shortfallPaise,
      'feasible': plan.feasible,
      'cuts': input['cuts'],
    }),
  );
}
