import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart';
import 'assistant_models.dart';

String _money(int n) => n < 0 ? '−${money(-n)}' : money(n);

class FinancialCard extends StatelessWidget {
  const FinancialCard(this.snapshot, {super.key, this.preview = false});
  final ConsentSnapshot snapshot;
  final bool preview;
  static const titles = {
    'get_month_summary': 'Monthly spending',
    'get_budget_status': 'Budget status',
    'get_category_breakdown': 'Category breakdown',
    'get_outstanding_summary': 'All unpaid bills',
    'get_recurring_summary': 'Recurring bills',
    'compare_months': 'Spending comparison',
    'propose_savings': 'Savings projection',
  };
  static const fields = {
    'spentPaise': 'Spent',
    'budgetPaise': 'Budget',
    'remainingPaise': 'Remaining',
    'outstandingPaise': 'All unpaid bills',
    'count': 'Unpaid bills',
    'overdueCount': 'Overdue',
    'dueWithin7DaysPaise': 'Due today through day 6',
    'undatedCount': 'No due date',
    'monthlyCount': 'Monthly bills',
    'monthlyPaise': 'Monthly total',
    'annualCount': 'Annual bills',
    'annualPaise': 'Annual total',
    'currentPaise': 'Current',
    'previousPaise': 'Previous',
    'baselinePaise': 'Last month’s spending',
    'targetPaise': 'Monthly target',
    'potentialReductionPaise': 'Potential savings',
    'projectedSpendPaise': 'Projected spend',
    'shortfallPaise': 'Shortfall',
  };

  String period(Map data) {
    final end = DateTime.parse(data['endExclusive']);
    final last = DateTime(end.year, end.month, end.day - 1);
    return '${displayDate(data['start'])} – ${shortDate(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final data = jsonDecode(snapshot.preview) as Map;
    final rows = List<Map>.from(data['categories'] ?? data['cuts'] ?? [])
      ..sort(
        (a, b) => (b['spentPaise'] ?? b['proposedReductionPaise']).compareTo(
          a['spentPaise'] ?? a['proposedReductionPaise'],
        ),
      );
    final date =
        data['asOf'] ?? data['period']?['asOf'] ?? data['current']['asOf'];
    final total = data['spentPaise'] as int? ?? 0;
    return Glass(
      padding: 14,
      bright: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titles[snapshot.call.name]!, style: heading),
          const SizedBox(height: 5),
          Text('Personal · INR · As of ${displayDate(date)}', style: caption),
          if (data['period'] case final Map range)
            Text(period(range), style: caption),
          if (data['current'] case final Map current) ...[
            Text('Current · ${period(current)}', style: caption),
            Text('Previous · ${period(data['previous'])}', style: caption),
          ],
          const Divider(height: 24, color: edge),
          for (final entry in fields.entries)
            if (data.containsKey(entry.key))
              _Value(
                entry.value,
                data[entry.key] == null
                    ? 'Not set'
                    : entry.key.endsWith('Paise')
                    ? _money(data[entry.key])
                    : data[entry.key].toString(),
              ),
          if (data.containsKey('changeBasisPoints'))
            _Value(
              'Change',
              data['changeBasisPoints'] == null
                  ? 'No baseline'
                  : '${(data['changeBasisPoints'] / 100).toStringAsFixed(2)}%',
            ),
          if (data.containsKey('cuts'))
            Text(
              data['feasible']
                  ? 'Projected to meet target'
                  : 'Target exceeds estimated savings',
              style: caption,
            ),
          if (data.containsKey('categories') && rows.isEmpty)
            const Text('No category activity in this period.', style: caption),
          for (final row in rows) ...[
            const SizedBox(height: 10),
            _Value(
              '${row.containsKey('proposedReductionPaise') ? 'Cut · ' : ''}${titleCase(row['category'])}',
              _money(row['spentPaise'] ?? row['proposedReductionPaise']),
            ),
            if (total > 0 && row['spentPaise'] != null)
              LinearProgressIndicator(
                value: (row['spentPaise'] as int) / total,
                borderRadius: BorderRadius.circular(5),
                backgroundColor: edge,
              ),
            if (row.containsKey('limitPaise'))
              Text(
                row['limitPaise'] == null
                    ? 'No separate limit'
                    : 'Limit ${_money(row['limitPaise'])} · Remaining ${_money(row['remainingPaise'])}',
                style: caption,
              ),
          ],
          if (preview)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Exact data to share', style: caption),
              children: [SelectableText(snapshot.preview, style: caption)],
            ),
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
  const DraftCard(this.batch, {super.key});
  final DraftBatch batch;
  @override
  Widget build(BuildContext context) => Glass(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Expense draft · Not saved', style: heading),
        Text('${shortDate(batch.date)} · Personal', style: caption),
        if (batch.vendor case final name?) Text(name),
        const Divider(color: edge),
        for (final item in batch.items)
          _Value(
            '${item.description} · ${titleCase(item.category)}',
            money(item.amountPaise),
          ),
        _Value('Total', money(batch.totalPaise)),
        const Text(
          'Read only. No money or ledger entries have changed.',
          style: caption,
        ),
      ],
    ),
  );
}
