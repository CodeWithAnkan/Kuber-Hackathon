import 'ai_theme.dart';
import 'assistant_response.dart';
import 'assistant_controller.dart';
import 'assistant_history.dart';
import 'assistant_config.dart';
import 'assistant_strings.dart';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart';
import 'assistant_models.dart';

class FinancialCard extends StatelessWidget {
  const FinancialCard(this.report, this.lang, {super.key});
  final Report report;
  final AssistantLanguage lang;
  static const titles = {
    'get_month_summary': 'spent',
    'get_budget_status': 'budget',
    'get_category_breakdown': 'category',
    'get_outstanding_summary': 'bills',
    'get_recurring_summary': 'repeat',
    'compare_months': 'spent',
    'propose_savings': 'save',
  };
  static const fields = {
    'spentPaise': 'spent',
    'budgetPaise': 'budget',
    'remainingPaise': 'left',
    'outstandingPaise': 'bills',
    'count': 'bills',
    'overdueCount': 'late',
    'dueWithin7DaysPaise': 'soon',
    'undatedCount': 'undated',
    'monthlyCount': 'month',
    'monthlyPaise': 'month',
    'annualCount': 'year',
    'annualPaise': 'year',
    'currentPaise': 'now',
    'previousPaise': 'before',
    'baselinePaise': 'actual',
    'targetPaise': 'goal',
    'potentialReductionPaise': 'save',
    'projectedSpendPaise': 'afterCuts',
    'shortfallPaise': 'gap',
  };

  String period(Map data) {
    final end = DateTime.parse(data['endExclusive']);
    final last = DateTime(end.year, end.month, end.day - 1);
    return '${lang.date(data['start'])} – ${lang.date(day(last))}';
  }

  @override
  Widget build(BuildContext context) {
    final data = report.data;
    final w = lang.tr;
    final amount = lang.amount;
    final rows = List<Map>.from(data['categories'] ?? data['cuts'] ?? [])
      ..sort(
        (a, b) => (b['spentPaise'] ?? b['proposedReductionPaise']).compareTo(
          a['spentPaise'] ?? a['proposedReductionPaise'],
        ),
      );
    final date =
        data['asOf'] ?? data['period']?['asOf'] ?? data['current']['asOf'];
    final total = data['spentPaise'] as int? ?? 0;
    return AiCard(
      padding: 14,
      tint: AiService.assistant.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(w(titles[report.name]!), style: heading),
          const SizedBox(height: 5),
          Text('INR · ${lang.date(date)}', style: caption),
          if (data['period'] case final Map range)
            Text(
              data['partial'] == true
                  ? w('partial') +
                        ' · ' +
                        lang.date(range['start']) +
                        ' – ' +
                        lang.date(date)
                  : period(range),
              style: caption,
            ),
          if (data['current'] case final Map current) ...[
            Text('${w('now')} · ${period(current)}', style: caption),
            Text(
              '${w('before')} · ${period(data['previous'])}',
              style: caption,
            ),
          ],
          const Divider(height: 24, color: edge),
          for (final entry in fields.entries)
            if (data.containsKey(entry.key))
              _Value(
                w(entry.value),
                data[entry.key] == null
                    ? w('unset')
                    : entry.key.endsWith('Paise')
                    ? amount(data[entry.key])
                    : lang.digits(data[entry.key].toString()),
              ),
          if (data['comparisonStart'] case final String start) ...[
            const Divider(color: edge),
            _Value(
              '${w('actual')} · ${lang.monthLabel(start)}',
              amount(data['comparisonPaise']),
            ),
            if (data['monthlyScenarioPaise'] case final int scenario)
              _Value(w('scenario', lang.monthLabel(start)), amount(scenario)),
          ],
          if (data.containsKey('changeBasisPoints'))
            _Value(
              lang == AssistantLanguage.english ? 'Change' : 'Δ',
              data['changeBasisPoints'] == null
                  ? '—'
                  : lang.digits(
                      '${(data['changeBasisPoints'] / 100).toStringAsFixed(2)}%',
                    ),
            ),
          if (report.percent case final percent?) ...[
            Text(lang.digits('$percent%'), style: heading),
            AiMeter(percent, 100),
          ],
          if (data['commitments'] != null)
            _Value(w('repeat'), lang.digits(data['commitments'].toString())),
          if (rows.any(
            (r) => r.containsKey('limitPaise') && r['limitPaise'] == null,
          ))
            Text(
              lang == AssistantLanguage.english
                  ? 'Only configured category limits are shown.'
                  : w('limits'),
              style: caption,
            ),
          for (final row in rows) ...[
            const SizedBox(height: 10),
            _Value(
              '${row.containsKey('proposedReductionPaise') ? w('cut') + ' · ' : ''}${lang.categoryName(row['category'])}',
              amount(row['spentPaise'] ?? row['proposedReductionPaise']),
            ),
            if (total > 0 && row['spentPaise'] != null)
              AiMeter(row['spentPaise'], total),
            if (row['limitPaise'] != null)
              Text(
                "${w('budget')} ${amount(row['limitPaise'])} · ${w('left')} ${amount(row['remainingPaise'])}",
                style: caption,
              ),
          ],
          for (final b in data['bills'] ?? data['schedules'] ?? []) ...[
            const Divider(color: edge),
            _Value(b['label'], amount(b['amount'])),
            Text(
              [
                if (data.containsKey('bills')) w('unpaid'),
                if (b['due'] == null) w('undated') else lang.date(b['due']),
                if (b['due'] != null && b['due'].compareTo(date) < 0) w('late'),
                if (b['due'] != null &&
                    b['due'].compareTo(date) >= 0 &&
                    DateTime.parse(b['due'])
                            .difference(DateTime.parse(date))
                            .inDays <
                        7)
                  w('soon'),
                if (b['months'] != null)
                  w(b['months'] == 1 ? 'month' : 'year')
                else if (b['recurring'] == true)
                  w('repeat'),
              ].join(' · '),
              style: caption,
            ),
          ],
        ],
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(this.label, this.amount);
  final String label, amount;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Text(label, style: caption),
        Text(
          amount,
          style: const TextStyle(color: ice, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class DraftCard extends StatelessWidget {
  const DraftCard(this.row, this.controller, {super.key});
  final LocalExchange row;
  final AssistantController controller;
  DraftBatch get batch => row.content.draft!;
  AssistantLanguage get lang => row.content.language;

  Future<void> edit(BuildContext context, int index) async {
    final original = batch.items[index];
    var label = original.description,
        category = original.category,
        amount =
            (original.amountPaise ~/ 100).toString() +
            '.' +
            (original.amountPaise % 100).toString().padLeft(2, '0');
    final form = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang.tr('edit')),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in [
                  ('item', label),
                  ('category', lang.categoryName(category)),
                  ('value', lang.digits(amount)),
                ])
                  TextFormField(
                    initialValue: entry.$2,
                    maxLength: entry.$1 == 'value' ? 13 : 120,
                    keyboardType: entry.$1 == 'value'
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: lang.tr(entry.$1),
                      prefixText: entry.$1 == 'value' ? '₹ ' : null,
                    ),
                    validator: (v) =>
                        v == null ||
                            v.trim().isEmpty ||
                            entry.$1 == 'value' &&
                                parsePaise(asciiDigits(v)) == null
                        ? lang.tr(entry.$1 == 'value' ? 'positive' : 'required')
                        : null,
                    onSaved: (v) {
                      switch (entry.$1) {
                        case 'item':
                          label = v!.trim();
                        case 'category':
                          if (v != lang.categoryName(original.category))
                            category = lang.categoryId(v!);
                        default:
                          amount = asciiDigits(v!);
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(lang.tr('cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              final items = batch.items.toList();
              items[index] = (
                operationId: original.operationId,
                description: label,
                category: category,
                amountPaise: parsePaise(amount)!,
                note: original.note,
              );
              Navigator.pop(ctx);
              controller.review(row, batch.revise(rows: items));
            },
            child: Text(lang.tr('edit')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = batch.state == DraftState.editing;
    final w = lang.tr;
    if (batch.state == DraftState.discarded) return const SizedBox.shrink();
    return AiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (editing)
            Align(alignment: Alignment.centerLeft, child: AiBadge(w('draft'))),
          if (batch.vendor case final vendor?)
            Text(w('merchant') + ' · ' + vendor, style: caption),
          if (batch.state == DraftState.committed)
            const Icon(Icons.check_circle_outline),
          for (final (index, item) in batch.items.indexed) ...[
            const Divider(color: edge),
            TextButton.icon(
              onPressed: editing
                  ? () async {
                      final date = await showDatePicker(
                        locale: lang.locale,
                        context: context,
                        initialDate: batch.dateFor(item),
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (date != null)
                        await controller.review(
                          row,
                          batch.revise(when: date, itemId: item.operationId),
                        );
                    }
                  : null,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(lang.date(day(batch.dateFor(item)))),
            ),
            _Value(
              item.description + ' · ' + lang.categoryName(item.category),
              lang.amount(item.amountPaise),
            ),
            if (editing)
              Wrap(
                alignment: WrapAlignment.end,
                children: [
                  IconButton(
                    tooltip: w('edit'),
                    onPressed: () => edit(context, index),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  if (batch.items.length > 1)
                    IconButton(
                      tooltip: w('discard'),
                      onPressed: () => controller.review(
                        row,
                        batch.revise(
                          rows: batch.items.toList()..removeAt(index),
                        ),
                      ),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                ],
              ),
          ],
          _Value(w('total'), lang.amount(batch.totalPaise)),
          if (editing) ...[
            FilledButton(
              onPressed: () => controller.review(row, batch, save: true),
              child: Text(w('confirm')),
            ),
            TextButton(
              onPressed: () => controller.review(row, batch, discard: true),
              child: Text(w('discard')),
            ),
          ],
        ],
      ),
    );
  }
}
