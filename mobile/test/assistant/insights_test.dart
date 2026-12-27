import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';
import 'package:kuberai_mobile/assistant/insights.dart';
import 'package:kuberai_mobile/assistant/insights_screen.dart';
import 'package:kuberai_mobile/ledger.dart';

void main() {
  final now = DateTime(2026, 12, 27);
  late Ledger ledger;
  setUp(() => ledger = Ledger(NativeDatabase.memory()));
  tearDown(() => ledger.close());

  Future<void> openInsights(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) send, {
    AssistantLanguage language = AssistantLanguage.english,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: carbonTheme(),
        home: InsightsScreen(
          ledger: ledger,
          language: language,
          excluded: const {},
          now: () => now,
          transport: HttpAssistantTransport(
            AssistantConfig.resolve(enabled: true)!,
            now: () => now,
            session: () =>
                AssistantSession('fake', now.add(const Duration(hours: 1))),
            createClient: () => MockClient(send),
          ),
        ),
      ),
    );
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'ledger-only topics ignore stale fields and keep their preview after HTTP 400',
    (tester) async {
      const l = AssistantLanguage.english;
      await ledger.setBudget(now, 80000);
      await ledger.add('Water', 101, now);
      await ledger.spend('Tea', 99, DateTime(2026, 10));
      await ledger.spend('Tea', 120, DateTime(2026, 11));
      final sent = <Map<String, dynamic>>[];
      await openInsights(tester, (r) async {
        sent.add(jsonDecode(r.body)['facts']);
        return http.Response('{}', 400);
      });
      await press(tester, find.text(l.tr('purchase')));
      await tester.enterText(find.byType(TextField).at(1), '-1');
      await press(tester, find.text('Review'));
      expect(find.text(l.tr('positive')), findsOneWidget);
      await press(tester, find.text('Category'));
      await press(tester, find.text('Review'));
      expect(find.text(l.tr('missingLimit')), findsOneWidget);
      expect(sent, isEmpty);
      await ledger.setLimit(now, 'shopping', 32100);
      await press(tester, find.text(l.categoryName('dining')));
      await press(tester, find.text(l.categoryName('shopping')).last);
      expect(find.text(l.tr('missingLimit')), findsNothing);
      for (final label in ['category', 'budget', 'trend', 'bills']) {
        await press(tester, find.text(l.tr(label)));
        expect(find.byType(TextField), findsOneWidget);
        await press(tester, find.text('Review'));
        await press(tester, find.textContaining('· Prism'));
        expect(find.text(l.tr('assessmentFailed')), findsOneWidget);
        expect(find.text(l.tr('valid')), findsNothing);
        expect(find.textContaining('· Prism'), findsOneWidget);
        await press(tester, find.text('Edit'));
      }
      expect(sent.map((f) => f['topic']), [
        'category',
        'budget',
        'compare',
        'bills',
      ]);
      expect(sent.first, {
        'topic': 'category',
        'category': 'shopping',
        'budgetPaise': 32100,
        'spentPaise': 0,
      });
      for (final f in sent) {
        expect(
          f.keys.toSet().intersection({
            'pricePaise',
            'reservePaise',
            'targetPaise',
          }),
          isEmpty,
        );
      }
    },
  );

  testWidgets(
    'only purchase and savings require inputs, with independent localized field errors',
    (tester) async {
      const l = AssistantLanguage.bengali;
      await ledger.setBudget(now, 80000);
      await ledger.spend('Lunch', 45000, DateTime(2026, 11), tags: ['dining']);
      final sent = <Map<String, dynamic>>[];
      await openInsights(tester, (r) async {
        sent.add(jsonDecode(utf8.decode(r.bodyBytes))['facts']);
        return http.Response('{}', 400);
      }, language: l);
      Future<void> review() => press(tester, find.text(l.tr('reviewLabel')));
      final fields = find.byType(TextField);
      await press(tester, find.text(l.tr('purchase')));
      await review();
      expect(
        tester.widget<TextField>(fields.at(1)).decoration!.errorText,
        l.tr('positive'),
      );
      expect(
        tester.widget<TextField>(fields.at(2)).decoration!.errorText,
        isNull,
      );
      await tester.enterText(fields.at(1), '৪৫০.০১');
      await tester.enterText(fields.at(2), '-১');
      await review();
      expect(find.text(l.tr('invalidReserve')), findsOneWidget);
      expect(find.text(l.tr('positive')), findsNothing);
      await tester.enterText(fields.at(2), '');
      await review();
      expect(sent, isEmpty);
      await press(tester, find.textContaining('· Prism'));
      expect(sent.single['pricePaise'], 45001);
      expect(sent.single['reservePaise'], 0);
      await press(tester, find.text(l.tr('edit')));
      await press(tester, find.text(l.tr('save')));
      await review();
      expect(find.text(l.tr('positive')), findsOneWidget);
      expect(find.text(l.tr('invalidMonths')), findsOneWidget);
      await tester.enterText(fields.at(1), '১০০.০১');
      for (final invalid in ['০', '-১', '১.৫']) {
        await tester.enterText(fields.at(2), invalid);
        await review();
        expect(find.text(l.tr('positive')), findsNothing);
        expect(find.text(l.tr('invalidMonths')), findsOneWidget);
      }
      await tester.enterText(fields.at(2), '৩');
      await review();
      await press(tester, find.textContaining('· Prism'));
      expect(sent.last['targetPaise'], 3334);
      expect(sent.last.containsKey('pricePaise'), isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    '105B intent bypasses invalid savings inputs and reports a rejection by the question',
    (tester) async {
      const l = AssistantLanguage.english;
      final sent = <Object>[];
      await openInsights(tester, (r) async {
        expect(r.url.path, '/api/v1/insights/intent');
        sent.add(jsonDecode(r.body));
        if (sent.length == 1) return http.Response('{}', 400);
        return http.Response(
          '{"requestId":"ok","topic":"bills"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await press(tester, find.text(l.tr('save')));
      await press(tester, find.text('Review'));
      expect(find.text(l.tr('invalidMonths')), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).first,
        'Which bills are due?',
      );
      await press(tester, find.textContaining('Send · 105B'));
      expect(sent.single, {
        'question': 'Which bills are due?',
        'language': 'en-IN',
      });
      expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .decoration!
            .errorText,
        l.tr('questionFailed'),
      );
      expect(find.text(l.tr('valid')), findsNothing);
      expect(find.text(l.tr('invalidMonths')), findsNothing);
      await press(tester, find.textContaining('Send · 105B'));
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text(l.tr('billsQ')), findsOneWidget);
      expect(find.text(l.tr('questionFailed')), findsNothing);
    },
  );

  test(
    'monthly goals round up in paise and comparison details stay local',
    () async {
      expect(monthlyGoal(10001, 3), 3334);
      expect(monthlyGoal(1, 12), 1);
      expect(monthlyGoal(1200, 12), 100);
      expect(monthlyGoal(1200, 0), isNull);
      expect(monthlyGoal(-1, 1), isNull);
      await ledger.spend(
        'Private',
        100,
        DateTime(2026, 10),
        tags: ['dining', 'health'],
      );
      await ledger.spend(
        'Private',
        123,
        DateTime(2026, 11),
        tags: ['dining', 'housing'],
      );
      await ledger.spend('Other', 10, DateTime(2026, 11), tags: ['private']);
      final compare = (await FinancialSnapshot.read(
        ledger,
        InsightTopic.compare,
        now,
      ))!;
      expect(compare.previous, {'dining': 100});
      expect(compare.spending, {'dining': 123, 'other': 10});
      expect(compare.amounts, {'spentPaise': 133, 'previousPaise': 100});
      expect(
        jsonEncode(compare.toJson()),
        isNot(matches('private|dining|other')),
      );
    },
  );
  test('every selected language survives assessment and discussion without touching figures', () async {
    await ledger.setBudget(now, 10001);
    final s = (await FinancialSnapshot.read(ledger, InsightTopic.budget, now))!;
    for (final l in AssistantLanguage.values) {
      var calls = 0;
      final transport = HttpAssistantTransport(
        AssistantConfig.resolve(enabled: true)!,
        now: () => now,
        session: () =>
            AssistantSession('mock', now.add(const Duration(hours: 1))),
        createClient: () => MockClient((r) async {
          calls++;
          final data = jsonDecode(utf8.decode(r.bodyBytes));
          expect(data['language'], l.code);
          if (calls == 1) {
            expect(data['facts']['budgetPaise'], 10001);
          } else {
            expect(data['question'], l.tr('budgetQ'));
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'requestId': 'test',
                'snapshotId': s.id,
                if (calls == 1) ...{
                  'action': 'watch',
                  'attention': false,
                  'pressure': 'low',
                } else
                  'text': l.tr('watch'),
              }),
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final a = await transport.assess(s, language: l.code);
      expect(
        await transport.discuss(a, l.code, question: l.tr('budgetQ')),
        l.tr('watch'),
      );
      expect(calls, 2);
      expect(asciiDigits(l.amount(s.available)), '₹100.01');
    }
  });
  test('only safe English prose can use Mayura once and bad translations stay hidden', () async {
    await ledger.setBudget(now, 12345);
    final s = (await FinancialSnapshot.read(ledger, InsightTopic.budget, now))!;
    final a = Assessment.parse(s, {
      'snapshotId': s.id,
      'action': 'watch',
      'attention': false,
      'pressure': 'low',
    });
    var answer = 'Keep tracking spending.';
    var translation = 'খরচ নজরে রাখুন।';
    var translations = 0;
    final transport = HttpAssistantTransport(
      AssistantConfig.resolve(enabled: true)!,
      now: () => now,
      session: () =>
          AssistantSession('mock', now.add(const Duration(hours: 1))),
      createClient: () => MockClient((r) async {
        final translating = r.url.path.endsWith('translate');
        if (translating) {
          translations++;
          expect(jsonDecode(r.body), {
            'source': 'en-IN',
            'target': 'bn-IN',
            'text': answer,
          });
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'requestId': 'test',
              'snapshotId': s.id,
              'text': translating ? translation : answer,
              'target': 'bn-IN',
            }),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    expect(await transport.discuss(a, 'bn-IN'), translation);
    for (final invalid in ['English again', 'খরচ ৪৫০', 'हिन्दी']) {
      translation = invalid;
      await expectLater(
        transport.discuss(a, 'bn-IN'),
        throwsA(isA<AssistantFailure>()),
      );
    }
    for (final invalid in ['₹500', 'খরচ ৫০০', 'खर्च देखें', 'ខ្មែរ']) {
      answer = invalid;
      await expectLater(
        transport.discuss(a, 'bn-IN'),
        throwsA(isA<AssistantFailure>()),
      );
    }
    expect(translations, 4);
  });
  test('insufficient data, aggregate privacy and invalidation on a write or deadline', () async {
    for (final t in InsightTopic.values) {
      expect(await FinancialSnapshot.read(ledger, t, now), isNull);
    }
    await ledger.setBudget(now, 5000);
    await ledger.spend(
      'Private',
      4999,
      now,
      tags: ['private'],
      note: 'private',
    );
    final s = (await FinancialSnapshot.read(
      ledger,
      InsightTopic.purchase,
      now,
      price: 2,
      reserve: 0,
    ))!;
    expect(s.available, 1);
    expect(jsonEncode(s.toJson()), isNot(contains('private')));
    expect(await s.current(ledger, now), isTrue);
    expect(
      await s.current(ledger, now.add(const Duration(minutes: 2))),
      isFalse,
    );
    final reply = {
      'snapshotId': s.id,
      'action': 'fits',
      'pressure': 'low',
      'attention': false,
    };
    expect(() => Assessment.parse(s, reply), throwsA(isA<AssistantFailure>()));
    expect(
      () => Assessment.parse(s, {
        ...reply,
        'snapshotId': 'wrong',
        'action': 'wait',
      }),
      throwsA(isA<AssistantFailure>()),
    );
    await ledger.spend('Tea', 1, now);
    expect(await s.current(ledger, now), isFalse);
  });
  test('category, due soon, completed months and protected savings use exact paise', () async {
    await ledger.setLimit(now, 'dining', 500);
    await ledger.spend('Tea', 123, now, tags: ['dining', 'shopping']);
    await ledger.spend('Coffee', 1234, DateTime(2026, 11), tags: ['dining']);
    await ledger.spend('Coffee', 10, DateTime(2026, 10), tags: ['dining']);
    await ledger.add(
      'protected',
      200,
      now,
      paidOn: DateTime(2026, 11),
      tags: ['dining'],
    );
    await ledger.add('Private bill', 25, now);
    final category = await FinancialSnapshot.read(
      ledger,
      InsightTopic.category,
      now,
      category: 'dining',
    );
    expect(category!.available, 377);
    expect(
      (await FinancialSnapshot.read(
        ledger,
        InsightTopic.bills,
        now,
      ))!.amounts['soonPaise'],
      25,
    );
    expect(
      (await FinancialSnapshot.read(
        ledger,
        InsightTopic.compare,
        now,
      ))!.amounts['previousPaise'],
      10,
    );
    final savings = (await FinancialSnapshot.read(
      ledger,
      InsightTopic.savings,
      now,
      target: 247,
    ))!;
    expect(savings.plans.last.shortfallPaise, 1);
    expect(savings.plans.last.projectedSpendPaise, 1188);
    expect(
      await FinancialSnapshot.read(
        ledger,
        InsightTopic.savings,
        now,
        target: 247,
        excluded: {'dining'},
      ),
      isNull,
    );
    final bad = StrategyCandidate.fromJson({
      'schemaVersion': 1,
      'categoryReductions': [
        {'category': 'dining', 'monthlyReductionPaise': 247},
      ],
    });
    expect(
      () => bad.evaluate(1434, 247, {'dining': 1234}),
      throwsFormatException,
    );
  });
  testWidgets(
    'a write during assessment discards the reply and prevents discussion',
    (tester) async {
      await ledger.setBudget(now, 1000);
      int sent = 0;
      final transport = HttpAssistantTransport(
        AssistantConfig.resolve(enabled: true)!,
        now: () => now,
        session: () =>
            AssistantSession('fake', now.add(const Duration(minutes: 1))),
        createClient: () => MockClient((request) async {
          sent++;
          await ledger.spend('Tea', 100, now);
          return http.Response(
            jsonEncode({
              'requestId': 'test',
              'snapshotId': jsonDecode(request.body)['snapshotId'],
              'action': 'review',
              'pressure': 'high',
              'attention': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: InsightsScreen(
            ledger: ledger,
            language: AssistantLanguage.english,
            transport: transport,
            excluded: const {},
            now: () => now,
          ),
        ),
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('· Prism'));
      await tester.pumpAndSettle();
      expect(sent, 1);
      expect(find.text(AssistantLanguage.english.tr('stale')), findsOneWidget);
      expect(find.textContaining('Discuss with AI'), findsNothing);
    },
  );
  testWidgets(
    'all eleven languages can preview and decline on a narrow screen without sending',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await ledger.setBudget(now, 1000);
      final transport = HttpAssistantTransport(
        AssistantConfig.resolve(enabled: true)!,
        session: () => null,
        createClient: () => throw StateError('unexpected network'),
      );
      for (final l in AssistantLanguage.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: carbonTheme(),
            home: InsightsScreen(
              key: ValueKey(l),
              ledger: ledger,
              language: l,
              transport: transport,
              excluded: const {},
              now: () => now,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(l.tr('reviewLabel')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.tr('reviewLabel')));
        await tester.pumpAndSettle();
        expect(find.textContaining('· Prism'), findsOneWidget);
        await tester.ensureVisible(find.text(l.tr('edit')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.tr('edit')));
        await tester.pumpAndSettle();
        expect(find.textContaining('· Prism'), findsNothing);
      }
    },
  );
  testWidgets(
    'masked intent, local review and separate discussion share only approved facts',
    (tester) async {
      await tester.runAsync(() => ledger.setBudget(now, 1000));
      final paths = <String>[];
      final config = AssistantConfig.resolve(enabled: true)!;
      final transport = HttpAssistantTransport(
        config,
        now: () => now,
        session: () =>
            AssistantSession('fake', now.add(const Duration(hours: 1))),
        createClient: () => MockClient((r) async {
          final body = jsonDecode(r.body);
          paths.add(r.url.path);
          if (r.url.path.endsWith('/intent')) {
            expect(body, {
              'language': 'en-IN',
              'question': 'Check my budget [private]',
            });
            return http.Response(
              jsonEncode({'requestId': 'test', 'topic': 'budget'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (paths.length == 4) {
            expect(body['question'], 'Why? [private]');
          } else {
            expect(body.containsKey('question'), isFalse);
          }
          return http.Response(
            jsonEncode({
              'requestId': 'test',
              'snapshotId':
                  body['snapshotId'] ?? body['snapshot']['snapshotId'],
              if (paths.length == 2) ...{
                'action': 'watch',
                'pressure': 'low',
                'attention': false,
              } else
                'text': 'Keep tracking.',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: InsightsScreen(
            ledger: ledger,
            language: AssistantLanguage.english,
            transport: transport,
            excluded: const {},
            now: () => now,
          ),
        ),
      );
      await tester.enterText(
        find.byType(TextField),
        'Check my budget pilot@example.invalid',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Send · 105B'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(paths, ['/api/v1/insights/intent']);
      await tester.tap(find.textContaining('· Prism'));
      await tester.pumpAndSettle();
      expect(paths, ['/api/v1/insights/intent', '/api/v1/insights/assess']);
      await tester.tap(find.textContaining('Discuss with AI'));
      await tester.pumpAndSettle();
      expect(paths, [
        '/api/v1/insights/intent',
        '/api/v1/insights/assess',
        '/api/v1/insights/discuss',
      ]);
      expect(find.text('Keep tracking.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        'Why? pilot@example.invalid',
      );
      await tester.pumpAndSettle();
      final send = find.textContaining('Send · 105B');
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(paths.length, 4);
      expect(paths.last, '/api/v1/insights/discuss');
      expect(find.text('Keep tracking.'), findsNWidgets(2));
      expect(find.text('Why? [private]'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
