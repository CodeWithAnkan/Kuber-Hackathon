import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/assistant/deep_analysis.dart';
import 'package:kuberai_mobile/ledger.dart';

Map<String, dynamic> candidate(int amount) => {
  'schemaVersion': 1,
  'categoryReductions': [
    {'category': 'dining', 'monthlyReductionPaise': amount},
  ],
};

void main() {
  final now = DateTime(2026, 12, 27);
  late Ledger ledger;

  setUp(() => ledger = Ledger(NativeDatabase.memory()));
  tearDown(() => ledger.close());

  Future<DeepAnalysisReview?> read() =>
      DeepAnalysisReview.read(ledger, now, targetPaise: 1001, months: 2);

  test(
    'local evidence excludes protected bills and uses exact paise in Prism',
    () async {
      await ledger.spend(
        'Synthetic purchase',
        2000,
        DateTime(2026, 11, 2),
        tags: ['dining'],
      );
      await ledger.add(
        'Synthetic bill',
        900,
        now,
        paidOn: DateTime(2026, 11, 5),
        tags: ['dining'],
      );
      await ledger.spend('Current period', 6000, now, tags: ['dining']);
      final review = (await read())!;
      expect(review.eligiblePaise, {'dining': 2000});
      expect(review.monthlyTargetPaise, 501);
      final snapshot = (await review.validate(ledger, () => now, [
        candidate(200),
        candidate(400),
      ]))!;
      expect(snapshot.amounts['firstPaise'], 200);
      expect(snapshot.amounts['secondPaise'], 400);
      expect(snapshot.plans.last.shortfallPaise, 101);
      await expectLater(
        review.validate(ledger, () => now, [candidate(200), candidate(401)]),
        throwsFormatException,
      );
    },
  );

  test(
    'missing evidence, expiration and ledger changes prevent evaluation',
    () async {
      expect(await read(), isNull);
      await ledger.spend(
        'Synthetic purchase',
        1000,
        DateTime(2026, 11, 2),
        tags: ['dining'],
      );
      final review = (await read())!;
      final proposals = [candidate(100), candidate(200)];
      expect(
        await review.validate(
          ledger,
          () => now.add(const Duration(minutes: 2)),
          proposals,
        ),
        isNull,
      );
      await ledger.spend('New purchase', 100, now);
      expect(await review.validate(ledger, () => now, proposals), isNull);
    },
  );
}
