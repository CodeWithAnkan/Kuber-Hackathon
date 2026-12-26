import 'dart:convert';

import '../ledger.dart' show day, monthKey;
import 'assistant_models.dart';

const assistantCategories = {
  'groceries',
  'dining',
  'transport',
  'utilities',
  'shopping',
  'housing',
  'entertainment',
  'subscription',
  'health',
  'education',
  'uncategorized',
  'other',
};
const discretionaryCategories = {
  'dining',
  'entertainment',
  'shopping',
  'subscription',
};
const maxPaise = 999999999999;
const maxToolRounds = 3,
    maxToolCalls = 5,
    maxMessages = 16,
    maxTextBytes = 16384;
const turnDeadline = Duration(seconds: 75);

enum ToolName {
  month('get_month_summary'),
  categories('get_category_breakdown'),
  budget('get_budget_status'),
  outstanding('get_outstanding_summary'),
  recurring('get_recurring_summary'),
  compare('compare_months'),
  expenses('propose_expenses'),
  savings('propose_savings');

  const ToolName(this.wire);
  final String wire;
}

sealed class ToolArguments {
  const ToolArguments();
}

final class SummaryArguments extends ToolArguments {
  const SummaryArguments(this.tool, {this.month, this.previousMonth});
  final ToolName tool;
  final String? month, previousMonth;
}

typedef ProposedItem = ({String description, int amountPaise, String category});

final class ExpenseArguments extends ToolArguments {
  ExpenseArguments(this.date, this.vendor, Iterable<ProposedItem> items)
    : items = List.unmodifiable(items);
  final DateTime date;
  final String? vendor;
  final List<ProposedItem> items;
}

final class SavingsArguments extends ToolArguments {
  SavingsArguments(this.month, this.targetPaise, Iterable<SavingsCut> cuts)
    : cuts = List.unmodifiable(cuts);
  final String month;
  final int targetPaise;
  final List<SavingsCut> cuts;
}

typedef PreparedTool = ({
  ConsentSnapshot? snapshot,
  DraftBatch? draft,
  SavingsPlan? plan,
  MonthSummary? summary,
});

abstract interface class AssistantReadTools {
  Future<PreparedTool> prepareCall(String turnId, AssistantToolCall call);
  void discard();
}

abstract interface class AssistantTools implements AssistantReadTools {
  Future<SaveReceipt> saveConfirmed(DraftBatch batch);
}

Never _invalid() => throw const FormatException('Invalid tool call');
Map<String, dynamic> _fields(Object? value, Set<String> keys) {
  if (value is! Map<String, dynamic> ||
      value.length != keys.length ||
      !keys.every(value.containsKey))
    _invalid();
  return value;
}

int _amount(Object? value, {bool zero = false}) {
  if (value is! int || value < (zero ? 0 : 1) || value > maxPaise) _invalid();
  return value;
}

String _label(Object? value) {
  if (value is! String ||
      value.trim().isEmpty ||
      value.trim().length > 120 ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(value))
    _invalid();
  return value.trim();
}

String _category(Object? value, Set<String> allowed) {
  if (value is! String || !allowed.contains(value)) _invalid();
  return value;
}

ToolArguments validateTool(AssistantToolCall call, DateTime today) {
  if (utf8.encode(call.arguments).length > maxTextBytes ||
      !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(call.id))
    _invalid();
  final tool = ToolName.values.firstWhere(
    (t) => t.wire == call.name,
    orElse: _invalid,
  );
  final raw = jsonDecode(call.arguments);
  String month(Object? value) {
    if (value is! String ||
        !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(value) ||
        value.compareTo(monthKey(today)) > 0 ||
        value.compareTo(monthKey(DateTime(today.year - 1, today.month))) < 0)
      _invalid();
    return value;
  }

  switch (tool) {
    case ToolName.month:
    case ToolName.categories:
    case ToolName.budget:
      return SummaryArguments(
        tool,
        month: month(_fields(raw, {'month'})['month']),
      );
    case ToolName.outstanding:
    case ToolName.recurring:
      _fields(raw, {});
      return SummaryArguments(tool);
    case ToolName.compare:
      final data = _fields(raw, {'currentMonth', 'previousMonth'});
      final current = month(data['currentMonth']);
      final previous = month(data['previousMonth']);
      if (current == previous) _invalid();
      return SummaryArguments(tool, month: current, previousMonth: previous);
    case ToolName.expenses:
      final data = _fields(raw, {
        'date',
        'items',
        if (raw is Map && raw.containsKey('vendor')) 'vendor',
      });
      final date = data['date'];
      final items = data['items'];
      if (date is! String ||
          !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(date) ||
          date.compareTo(day(today)) > 0 ||
          items is! List ||
          items.isEmpty ||
          items.length > 10)
        _invalid();
      month(date.substring(0, 7));
      final parsed = DateTime.tryParse(date);
      if (parsed == null || day(parsed) != date) _invalid();
      return ExpenseArguments(
        parsed,
        data.containsKey('vendor') ? _label(data['vendor']) : null,
        items.map((item) {
          final fields = _fields(item, {
            'description',
            'amountPaise',
            'category',
          });
          return (
            description: _label(fields['description']),
            amountPaise: _amount(fields['amountPaise']),
            category: _category(fields['category'], assistantCategories),
          );
        }),
      );
    case ToolName.savings:
      final data = _fields(raw, {'month', 'targetPaise', 'cuts'});
      final cuts = data['cuts'];
      final baseline = month(data['month']);
      if (baseline != monthKey(DateTime(today.year, today.month - 1)) ||
          cuts is! List ||
          cuts.length > 4)
        _invalid();
      final seen = <String>{};
      return SavingsArguments(
        baseline,
        _amount(data['targetPaise']),
        cuts.map((cut) {
          final fields = _fields(cut, {'category', 'proposedReductionPaise'});
          final category = _category(
            fields['category'],
            discretionaryCategories,
          );
          if (!seen.add(category)) _invalid();
          return (
            category: category,
            proposedReductionPaise: _amount(
              fields['proposedReductionPaise'],
              zero: true,
            ),
          );
        }),
      );
  }
}

/// A signature ignores JSON key order, whitespace and the provider's call ID.
String toolSignature(AssistantToolCall call, ToolArguments args) {
  return jsonEncode([
    call.name,
    ...switch (args) {
      SummaryArguments() => [args.month, args.previousMonth],
      ExpenseArguments() => [
        day(args.date),
        args.vendor,
        for (final i in args.items) [i.description, i.category, i.amountPaise],
      ],
      SavingsArguments() => [
        args.month,
        args.targetPaise,
        for (final c
            in (args.cuts.toList()
              ..sort((a, b) => a.category.compareTo(b.category))))
          [c.category, c.proposedReductionPaise],
      ],
    },
  ]);
}
