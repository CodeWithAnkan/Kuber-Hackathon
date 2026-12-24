import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_tools.dart';

void main() {
  final cases = jsonDecode(
    File('../proxy/test/tool-cases.json').readAsStringSync(),
  );
  final today = DateTime.parse(cases['today']);
  final good = cases['good'] as Map;
  ToolArguments parse(String name, Object? args) =>
      validateTool(AssistantToolCall('id', name, jsonEncode(args)), today);
  test('same eight tools and examples as gateway', () {
    expect(ToolName.values.map((v) => v.wire), good.keys);
    for (final entry in good.entries) {
      expect(parse(entry.key, entry.value), isA<ToolArguments>());
    }
    expect(
      (parse(
        'propose_expenses',
        good['propose_expenses'],
      ) as ExpenseArguments).items,
      hasLength(2),
    );
  });
  test('shared rejection cases and batch bounds', () {
    for (final bad in cases['bad']) {
      expect(
        () => parse(bad['name'], bad['args']),
        throwsFormatException,
        reason: bad['name'],
      );
    }
    final draft = good['propose_expenses'] as Map;
    expect(
      () => parse('propose_expenses', {
        ...draft,
        'items': List.filled(11, draft['items'][0]),
      }),
      throwsFormatException,
    );
    expect(
      () => validateTool(
        const AssistantToolCall('id', 'get_budget_status', '{'),
        today,
      ),
      throwsFormatException,
    );
  });
}
