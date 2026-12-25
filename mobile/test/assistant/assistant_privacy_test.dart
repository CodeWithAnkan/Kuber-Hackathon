import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_ledger.dart';
import 'package:kuberai_mobile/ledger.dart';

void main() {
  test('consent uses the exact bounded preview and denial or stale turn disclose only status', () {
    final month = DateTime(2026, 12);
    const overview = LedgerMonth([], [
      Expense(
        null,
        'private label',
        345,
        '2026-12-01',
        ['private tag'],
        note: 'private note',
        vendor: 'private vendor',
        operationId: 'private id',
      ),
    ], null);
    final snapshot = ConsentSnapshot.month(
      'c1',
      't1',
      monthSummary(month, overview),
      DateTime(2026, 12, 25),
    );
    expect(snapshot.preview, isNot(contains('private')));
    expect(jsonDecode(snapshot.preview)['spentPaise'], 345);
    expect(
      snapshot.decide(activeTurnId: 't1', approved: true).content,
      snapshot.preview,
    );
    for (final result in [
      snapshot.decide(activeTurnId: 't1', approved: false),
      snapshot.decide(activeTurnId: 't2', approved: true),
    ]) {
      expect(jsonDecode(result.content), {'status': 'denied'});
    }
    expect(jsonDecode(const AssistantToolResult.draftReady('c1').content), {
      'status': 'draft_ready',
    });
  });
}
