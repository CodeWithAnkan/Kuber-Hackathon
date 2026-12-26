import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_ledger.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_tools.dart';
import 'package:kuberai_mobile/carbon.dart' show rankedCategories;
import 'package:kuberai_mobile/ledger.dart';

void main() {
  final today = DateTime(2026, 12, 10);
  final prior = DateTime(2026, 11, 5);
  late Ledger ledger;
  setUp(() async {
    ledger = Ledger(NativeDatabase.memory());
    addTearDown(ledger.close);
    await ledger.spend(
      'private label',
      1250,
      prior,
      tags: ['dining', 'shopping'],
      note: 'private note',
    );
    await ledger.add(
      'private paid',
      2500,
      prior,
      paidOn: prior,
      tags: ['shopping'],
    );
    await ledger.spend(
      'private custom',
      50,
      DateTime(2026, 11, 11),
      tags: ['private tag'],
    );
    await ledger.spend('December', 1875, today);
    await ledger.setBudget(prior, 3000);
    await ledger.setLimit(prior, 'dining', 1000);
    await ledger.setLimit(prior, 'health', 500);
  });
  PersonalAssistantTools tools() =>
      PersonalAssistantTools(ledger, now: () => today);
  const month = {'month': '2026-11'};
  AssistantToolCall call(
    ToolName tool, [
    Object args = month,
    String id = 'c',
  ]) => AssistantToolCall(id, tool.wire, jsonEncode(args));
  Future<Map<String, dynamic>> read(
    ToolName name, [
    Object args = month,
  ]) async {
    final result = await tools().prepareCall('t', call(name, args));
    final snapshot = result.snapshot!;
    expect(snapshot.preview, isNot(contains('private')));
    final approved = snapshot.decide(activeTurnId: 't', approved: true);
    expect(approved.content, snapshot.preview);
    final data = jsonDecode(approved.content);
    expect(data['scope'], 'personal');
    expect(data['currency'], 'INR');
    return data;
  }

  test('Analytics parity, paid bill counted once, primary categories and actual budget caps', () async {
    final rows = rankedCategories(
      await ledger.expensesBetween(DateTime(2026, 11), DateTime(2026, 12)),
    );
    final total = rows.fold<int>(0, (s, e) => s + e.value);
    expect(total, 3800);
    for (final tool in [ToolName.month, ToolName.categories, ToolName.budget]) {
      final data = await read(tool);
      expect(data['spentPaise'], total);
      if (tool != ToolName.categories) expect(data['remainingPaise'], -800);
      if (tool != ToolName.month) {
        final list = data['categories'] as List;
        expect(
          list.fold<int>(0, (s, e) => s + (e['spentPaise'] as int)),
          total,
        );
        expect(
          list.singleWhere((r) => r['category'] == 'other')['spentPaise'],
          50,
        );
        if (tool == ToolName.budget) {
          expect(
            list.singleWhere(
              (r) => r['category'] == 'health',
            )['remainingPaise'],
            500,
          );
          expect(
            list.singleWhere(
              (r) => r['category'] == 'dining',
            )['remainingPaise'],
            -250,
          );
        }
      }
    }
    expect(
      (await read(ToolName.month, {'month': '2026-12'}))['budgetPaise'],
      isNull,
    );
  });
  test('all unpaid bills and upcoming [today,today+7), monthly and annual commitments never generate bills', () async {
    await ledger.add('private overdue', 11, prior);
    await ledger.add('private today', 22, today);
    await ledger.add('private later', 33, DateTime(2026, 12, 17));
    await ledger.add('private no date', 44, null);
    for (final n in [1, 12]) {
      await ledger.saveSchedule(
        BillSchedule(
          id: 'private$n',
          vendor: 'private',
          paise: 100 * n,
          next: today,
          anchor: 10,
          months: n,
          tags: const [],
        ),
        prior,
      );
    }
    final count = (await ledger.bills()).length;
    final unpaid = await read(ToolName.outstanding, {});
    expect(unpaid, containsPair('count', 4));
    expect(unpaid['outstandingPaise'], 110);
    expect(unpaid['dueWithin7DaysPaise'], 22);
    expect(unpaid['undatedCount'], 1);
    expect(unpaid['overdueCount'], 1);
    final schedules = await read(ToolName.recurring, {});
    expect(schedules['monthlyCount'], 1);
    expect(schedules['monthlyPaise'], 100);
    expect(schedules['annualCount'], 1);
    expect(schedules['annualPaise'], 1200);
    expect((await ledger.bills()).length, count);
  });
  test(
    'compare equal elapsed dates, basis points and absent baseline',
    () async {
      final data = await read(ToolName.compare, {
        'currentMonth': '2026-12',
        'previousMonth': '2026-11',
      });
      expect(data['previous']['endExclusive'], '2026-11-11');
      expect(data['currentPaise'], 1875);
      expect(data['previousPaise'], 3750);
      expect(data['changeBasisPoints'], -5000);
      expect(
        (await read(ToolName.compare, {
          'currentMonth': '2026-11',
          'previousMonth': '2026-10',
        }))['changeBasisPoints'],
        isNull,
      );
    },
  );
  test('savings needs approved category scope, protects obligations, computes shortfall', () async {
    AssistantToolCall savings(String category) => call(ToolName.savings, {
      ...month,
      'targetPaise': 1000000,
      'cuts': [
        {'category': category, 'proposedReductionPaise': 1200},
      ],
    }, 's');
    await expectLater(
      tools().prepareCall('t', savings('dining')),
      throwsA(isA<AssistantFailure>()),
    );
    for (final category in ['dining', 'shopping']) {
      final dispatcher = tools();
      final data = await dispatcher.prepareCall('t', call(ToolName.categories));
      data.snapshot!.decide(activeTurnId: 't', approved: true);
      final next = dispatcher.prepareCall('t', savings(category));
      if (category == 'shopping') {
        await expectLater(next, throwsA(isA<AssistantFailure>()));
      } else {
        final prepared = await next;
        expect(prepared.plan!.shortfallPaise, 998800);
        expect(
          jsonDecode(prepared.snapshot!.preview)['projectedSpendPaise'],
          2600,
        );
      }
    }
  });
  test(
    'two proposed items have distinct local IDs and make no ledger writes',
    () async {
      final proposed = await tools().prepareCall(
        't',
        call(ToolName.expenses, {
          'date': '2026-12-10',
          'vendor': 'private',
          'items': [
            for (final n in [120, 150])
              {
                'description': 'private',
                'category': 'shopping',
                'amountPaise': n,
              },
          ],
        }),
      );
      expect(proposed.draft!.totalPaise, 270);
      expect(
        proposed.draft!.items.map((e) => e.operationId).toSet(),
        hasLength(2),
      );
      expect(proposed.snapshot, isNull);
      expect((await ledger.overview(today)).spent, 1875);
    },
  );
  test(
    'denial, invalidation, duplicate, extra scope and expired turn fail closed',
    () async {
      final dispatcher = tools();
      final prepared = await dispatcher.prepareCall('t', call(ToolName.month));
      final denied = prepared.snapshot!.decide(
        activeTurnId: 't',
        approved: false,
      );
      expect(denied.content, '{"status":"denied"}');
      expect(
        prepared.snapshot!.decide(activeTurnId: 't', approved: true).content,
        denied.content,
      );
      for (final bad in [
        call(ToolName.month, month, 'other'),
        call(ToolName.month, {...month, 'scope': 'family'}),
        call(ToolName.recurring, {}),
      ]) {
        await expectLater(
          dispatcher.prepareCall('t', bad),
          throwsA(isA<AssistantFailure>()),
        );
      }
      var clock = today;
      final expiring = PersonalAssistantTools(ledger, now: () => clock);
      final request = call(ToolName.month);
      final result = (await expiring.prepareCall(
        't',
        request,
      )).snapshot!.decide(activeTurnId: 't', approved: true);
      expect(result.matches('t', request), true);
      expect(result.matches('t2', request), false);
      clock = clock.add(turnDeadline);
      await expectLater(
        expiring.prepareCall('t', call(ToolName.categories)),
        throwsA(
          isA<AssistantFailure>().having(
            (e) => e.code,
            'code',
            FailureCode.timeout,
          ),
        ),
      );
      expect(result.matches('t', request), false);
    },
  );
}
