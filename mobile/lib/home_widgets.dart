import 'assistant/assistant_strings.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'carbon.dart';
import 'dashboard.dart';
import 'ledger.dart';
import 'widget_art.dart';
import 'assistant/assistant_preferences.dart';

const widgetChannel = MethodChannel('kuberai/widgets');

// Use the same local day for spending, monthly categories and accrued interest.
Future<Map<String, Object>> widgetSnapshot(Ledger ledger, DateTime now) =>
    ledger.transaction(() async {
      final month = await ledger.overview(now);
      final totals = DashboardTotals.from(month, now: now);
      final categories = rankedCategories(month.expenses);
      final days = DateTime(now.year, now.month + 1, 0).day;
      final budget = month.budget;
      final limit = budget == null ? 0 : (budget / days).round();
      final today = day(now);
      var lent = 0, borrowed = 0, lentCount = 0, borrowedCount = 0;
      for (final loan in await ledger.loans()) {
        final due = loan.balance(now).total;
        if (due == 0) continue;
        if (loan.terms.borrowed) {
          borrowed += due;
          borrowedCount++;
        } else {
          lent += due;
          lentCount++;
        }
      }
      return <String, Object>{
        'date': shortDate(now),
        'today': money(totals.today),
        'count': month.expenses.where((e) => e.date == today).length,
        if (limit > 0) ...{
          'limit': money(limit),
          'percent': (100 * totals.today / limit).round(),
        },
        'month': money(totals.spent),
        'categories': [
          for (final category in categories.take(3))
            {
              'name': category.key,
              'amount': money(category.value),
              'share': (100 * category.value / totals.spent).round(),
            },
        ],
        'lent': money(lent),
        'lentCount': lentCount,
        'borrowed': money(borrowed),
        'borrowedCount': borrowedCount,
      };
    });

Future<Map<String, Object>> renderWidgets(
  Ledger ledger,
  List<Map> targets,
) async {
  final now = DateTime.now();
  final data = targets.any((target) => target['kind'] != 'entry')
      ? await widgetSnapshot(ledger, now)
      : <String, Object>{};
  final cards = <Map<String, Object>>[];
  for (final target in targets) {
    final art = WidgetArt(now, data, target);
    cards.add({
      'id': target['id'] as int,
      'image': await art.paint(),
      'description': art.description,
      if (target['kind'] == 'entry') ...{
        'expenseLabel': AssistantPreferences.current.value.tr('add'),
        'billLabel': AssistantPreferences.current.value.tr('addBill'),
      },
    });
  }
  return {'date': shortDate(now), 'cards': cards};
}

Future<void> syncHomeWidgets(Ledger ledger) async {
  try {
    final request = await widgetChannel.invokeMapMethod<String, Object>(
      'begin',
    );
    if (request == null) return;
    final targets = (request['targets'] as List).cast<Map>();
    await widgetChannel.invokeMethod<void>('publish', {
      'generation': request['generation'],
      'snapshot': await renderWidgets(ledger, targets),
    });
  } on MissingPluginException {
    // Only Android hosts the widgets.
  } catch (error) {
    debugPrint('Widget refresh failed: ${error.runtimeType}');
    try {
      await widgetChannel.invokeMethod<void>('retry');
    } on Exception {
      // Resume and the next ledger change also trigger a refresh.
    }
  }
}
