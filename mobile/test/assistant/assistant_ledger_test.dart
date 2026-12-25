import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_ledger.dart';
import 'package:kuberai_mobile/carbon.dart' show rankedCategories;
import 'package:kuberai_mobile/ledger.dart';

void main() {
  test('personal overview matches Analytics without generating bills or counting payments twice', () async {
    final ledger = Ledger(NativeDatabase.memory());
    addTearDown(ledger.close);
    final date = DateTime(2025, 12, 31);
    final next = DateTime(2026);
    await ledger.spend('Tea', 1250, date, tags: ['dining', 'shopping']);
    await ledger.add('Bill', 2500, date, paidOn: date);
    await ledger.add('Unpaid', 6000, null);
    await ledger.spend('Bus', 700, next);
    await ledger.setBudget(date, 3000);
    await ledger.saveSchedule(
      BillSchedule(
        id: 'monthly',
        vendor: 'Synthetic',
        paise: 300,
        next: date,
        anchor: 31,
        months: 1,
        tags: ['subscription'],
      ),
      DateTime(2025, 12, 1),
    );
    final before = (await ledger.bills()).length;
    final result = monthSummary(date, await ledger.overview(date));
    final groups = rankedCategories(
      await ledger.expensesBetween(DateTime(2025, 12), next),
    );
    expect(result.spentPaise, 3750);
    expect(result.spentPaise, groups.fold<int>(0, (sum, g) => sum + g.value));
    expect(result.remainingPaise, -750);
    expect(result.outstandingPaise, 6000);
    expect((await ledger.bills()).length, before);
    final january = monthSummary(next, await ledger.overview(next));
    expect(january.remainingPaise, isNull);
    expect(january.spentPaise, 700);
    expect(january.outstandingPaise, 6000);
  });
}
