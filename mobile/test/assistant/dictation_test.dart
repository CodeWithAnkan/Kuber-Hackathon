import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/assistant/dictation.dart';
import 'package:kuberai_mobile/assistant/voice_entry.dart';
import 'package:kuberai_mobile/capture.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/main.dart' show LedgerScreen;

import 'assistant_voice_test.dart' show FakeAudio;
import 'assistant_controller_test.dart' show TestStore;
import 'assistant_languages_test.dart' show json;

void main() {
  test(
    'audio and summary consent disclose possible training in every locale',
    () {
      for (final language in AssistantLanguage.values) {
        final notice = language.tr('training');
        expect(notice, isNotEmpty);
        for (final key in ['voiceConsent', 'retention', 'retained']) {
          expect(language.tr(key), contains(notice));
        }
      }
    },
  );
  final today = DateTime(2026, 1, 1);
  const row = {
    'amount': '৪৫০.৫০',
    'merchant': 'Mart',
    'description': 'Food',
    'date': 'yesterday',
    'category': 'groceries',
  };
  final data = <String, dynamic>{
    'requestId': 'test',
    'kind': 'expense',
    'languageCode': 'en-IN',
    'ambiguous': false,
    'text': 'Mart থেকে ৪৫০.৫০ yesterday',
    'transcript': 'Mart 500 sorry 450.50 yesterday',
    'items': [row],
  };
  VoiceProposal parse(Map<String, dynamic> overrides, {bool expense = true}) =>
      VoiceProposal.parse({...data, ...overrides}, today, expense: expense);
  test(
    'final correction, regional paise, year crossover, bulk and bill due date',
    () {
      final draft = parse({});
      expect(draft.items.single.date, DateTime(2025, 12, 31));
      expect(draft.items.single.paise, 45050);
      final pair = parse({
        'text': 'Mart ৪৫০.৫০ and २० yesterday',
        'transcript': 'Mart ৪৫০.৫০ and २० yesterday',
        'items': [
          row,
          {...row, 'amount': '२०'},
        ],
      });
      expect(pair.items.last.paise, 2000);
      final bill = parse({
        'kind': 'bill',
        'text': 'Mart 450.50 tomorrow',
        'items': [
          {...row, 'date': 'tomorrow'},
        ],
      }, expense: false);
      expect(bill.items.single.date, DateTime(2026, 1, 2));
      expect(
        () => parse({
          'items': [
            {...row, 'amount': null},
          ],
        }),
        throwsA(isA<AssistantFailure>()),
      );
      final missing = parse({
        'items': [
          {...row, 'date': null},
        ],
      });
      expect(missing.items.single.paise, 45050);
      expect(missing.items.single.date, isNull);
    },
  );
  test('ambiguous, fabricated, unsupported and incomplete purchases require clarification', () {
    for (final value in <Map<String, dynamic>>[
      {'ambiguous': true},
      {'text': 'Mart 450.50 or 500 yesterday'},
      {'text': 'Mart 500, 450.50 yesterday'},
      {'text': 'Mart 450.50 today'},
      {'text': 'Mart refunded 450.50 yesterday'},
      {'languageCode': 'fr-FR'},
      {'items': []},
      for (final change in [
        {'amount': '500'},
        {'amount': '450.501'},
        {'amount': '-450.50'},
        {'date': '2025-02-30'},
        {'date': 'tomorrow'},
        {'merchant': 'Invented'},
        {'category': 'unsafe'},
      ])
        {
          'items': [
            {...row, ...change},
          ],
        },
      {
        'text': 'Mart 450.50 and 450.50',
        'items': [
          row,
          {...row, 'date': 'tomorrow'},
        ],
      },
    ]) {
      expect(() => parse(value), throwsA(isA<AssistantFailure>()));
    }
  });
  const mixed = [
    {
      'amount': '450',
      'merchant': 'Reliance Smart',
      'description': 'Groceries',
      'date': 'yesterday',
      'category': 'groceries',
    },
    {
      'amount': '120',
      'merchant': 'Tea shop',
      'description': 'Tea',
      'date': 'today',
      'category': 'dining',
    },
    {
      'amount': '800',
      'merchant': 'Pharmacy',
      'description': 'Medicine',
      'date': 'monday',
      'category': 'health',
    },
  ];
  const spoken =
      'Yesterday Reliance Smart groceries 450, Tea shop 120 today, Pharmacy medicine 800 on Monday';
  test('eleven scripts retain paise and independently verified dates and merchants', () {
    const zeros = '0०০௦౦०૦೦൦੦୦';
    for (final l in AssistantLanguage.values) {
      String digits(String value) => value.replaceAllMapped(
        RegExp('[0-9]'),
        (m) =>
            String.fromCharCode(zeros.codeUnitAt(l.index) + int.parse(m[0]!)),
      );
      final text = digits(spoken);
      final items = parse({
        'languageCode': l.code,
        'text': text,
        'transcript': text,
        'items': [
          for (final r in mixed) {...r, 'amount': digits(r['amount']!)},
        ],
      }).items;
      expect(items.map((e) => e.paise), [45000, 12000, 80000]);
      expect(items.map((e) => e.date), [
        DateTime(2025, 12, 31),
        today,
        DateTime(2025, 12, 29),
      ]);
      expect(items.map((e) => e.merchant), [
        'Reliance Smart',
        'Tea shop',
        'Pharmacy',
      ]);
    }
  });
  test('Bengali request and misplaced fields never inherit a neighbouring purchase', () {
    const sentence =
        'গতকাল Reliance Smart-এ ৪৫০ টাকা খরচ করেছি, আজ চায়ের দোকানে ১২০ টাকা, আর সোমবার ফার্মেসিতে ৮০০ টাকা।';
    final items = [
      mixed.first,
      {...mixed[1], 'merchant': 'চায়ের দোকান'},
      {...mixed[2], 'merchant': 'ফার্মেসি'},
    ];
    final bn = {
      'languageCode': 'bn-IN',
      'text': sentence,
      'transcript': sentence,
      'items': items,
    };
    final rows = parse(bn).items;
    expect(rows.map((e) => e.paise), [45000, 12000, 80000]);
    expect(rows.map((e) => e.merchant), [
      'Reliance Smart',
      'চায়ের দোকান',
      'ফার্মেসি',
    ]);
    expect(rows.map((e) => e.date), [
      DateTime(2025, 12, 31),
      today,
      DateTime(2025, 12, 29),
    ]);
    items[1] = {...items[1], 'merchant': 'Reliance Smart', 'date': 'yesterday'};
    final uncertain = parse(bn).items;
    expect(uncertain[1].merchant, isNull);
    expect(uncertain[1].date, isNull);
    expect(uncertain.last.date, rows.last.date);
    expect(
      () => parse({...bn, 'transcript': sentence.replaceFirst('৪৫০', '৫৫০')}),
      throwsA(isA<AssistantFailure>()),
    );
    for (final bad in [
      'Mart ৪৫০.৫০ আজ',
      'Mart ৪৫০.৫০ অথবা ৫০০',
      'Mart -450.50',
      'Mart 45,0.50',
    ]) {
      expect(() => parse({'text': bad}), throwsA(isA<AssistantFailure>()));
    }
  });
  test('separate dates and merchants, native digits and code mixing', () {
    for (final text in [
      spoken,
      'कल Reliance Smart पर ४५०, आज Tea shop पर १२० और सोमवार Pharmacy पर ८००',
      'গতকাল Reliance Smart ৪৫০, আজ Tea shop ১২০, সোমবার Pharmacy ৮০০',
    ]) {
      final entries = parse({'text': text, 'items': mixed}).items;
      expect(entries.map((e) => e.date), [
        DateTime(2025, 12, 31),
        today,
        DateTime(2025, 12, 29),
      ]);
      expect(entries.map((e) => e.merchant), [
        'Reliance Smart',
        'Tea shop',
        'Pharmacy',
      ]);
      expect(entries.map((e) => e.paise), [45000, 12000, 80000]);
      expect(entries.map((e) => e.category), ['groceries', 'dining', 'health']);
    }
    final noCarry = parse({
      'text': spoken,
      'items': [
        mixed.first,
        {...mixed[1], 'merchant': null, 'date': null},
        mixed.last,
      ],
    });
    expect(noCarry.items[1].merchant, isNull);
    expect(noCarry.items[1].date, isNull);
    expect(
      () => parse({
        'text': spoken,
        'items': [
          mixed.first,
          {...mixed[1], 'amount': null},
          mixed.last,
        ],
      }),
      throwsA(isA<AssistantFailure>()),
    );
    for (final date in ['1899-12-31', '2026-01-02', '2025-02-29', 'yest']) {
      expect(
        () => parse({
          'text': spoken,
          'items': [
            mixed.first,
            mixed[1],
            {...mixed.last, 'date': date},
          ],
        }),
        throwsA(isA<AssistantFailure>()),
      );
    }
    for (final count in [10, 11]) {
      final payload = {
        'text': List.filled(count, 'Mart 450.50 yesterday').join(' and '),
        'items': List.filled(count, row),
      };
      if (count == 10) {
        expect(parse(payload).items.length, 10);
      } else {
        expect(() => parse(payload), throwsA(isA<AssistantFailure>()));
      }
    }
  });
  test('mixed purchases rollback the entire transaction on a later failure and replay safely', () async {
    final db = Ledger(NativeDatabase.memory());
    addTearDown(db.close);
    final batch = <Purchase>[
      for (final (i, e) in parse({
        'text': spoken,
        'items': mixed,
      }).items.indexed)
        (
          date: e.date!,
          vendor: e.merchant,
          item: (
            description: e.description!,
            paise: e.paise,
            tags: [e.category!],
            note: '',
            operationId: 'voice-$i',
          ),
        ),
    ];
    await db.customStatement(
      "CREATE TRIGGER fail_second BEFORE INSERT ON expenses WHEN NEW.operation_id='voice-1' BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END",
    );
    await expectLater(db.spendPurchases(batch), throwsA(anything));
    Future<List<Expense>> all() =>
        db.expensesBetween(DateTime(2025), DateTime(2026, 1, 2));
    expect(await all(), isEmpty);
    await db.customStatement('DROP TRIGGER fail_second');
    expect(
      () => db.spendPurchases([batch.first, batch.first]),
      throwsArgumentError,
    );
    await db.spendPurchases(batch);
    await db.spendPurchases(batch);
    final saved = await all();
    expect(saved, hasLength(3));
    for (final p in batch) {
      final e = saved.singleWhere((e) => e.operationId == p.item.operationId);
      expect(
        (e.date, e.vendor, e.description, e.paise, e.category),
        (
          day(p.date),
          p.vendor,
          p.item.description,
          p.item.paise,
          p.item.tags.first,
        ),
      );
    }
  });
  testWidgets(
    'Home recording requires active consent before microphone access',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = Ledger(NativeDatabase.memory());
      addTearDown(db.close);
      final mic = FakeAudio();
      final entry = VoiceEntry(
        AssistantConfig.resolve(enabled: true)!,
        audio: () => mic,
        device: (config) => AssistantDevice(
          config,
          storage: TestStore(),
          createClient: () => throw StateError('unexpected network'),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: LedgerScreen(ledger: db, voiceEntry: entry),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record Expenses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(AssistantLanguage.english.tr('activateVoice')),
        findsOneWidget,
      );
      expect(mic.started, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(BillEditor), findsNothing);
      expect(await db.standaloneExpenses(), isEmpty);
    },
  );

  for (final (expense, bulk, varied, home) in [
    (true, false, false, false),
    (true, true, false, false),
    (false, false, false, false),
    (true, true, true, false),
    (true, false, false, true),
    (true, true, true, true),
  ]) {
    testWidgets(
      'voice entry cancellation, review, explicit save for expense=$expense bulk=$bulk varied=$varied home=$home',
      (tester) async {
        final db = Ledger(NativeDatabase.memory());
        addTearDown(db.close);
        final store = TestStore();
        final config = AssistantConfig.resolve(
          enabled: true,
          url: 'https://mock.invalid',
        )!;
        final audio = FakeAudio();
        var uploads = 0;
        AssistantDevice device(AssistantConfig config) => AssistantDevice(
          config,
          storage: store,
          now: () => today,
          createClient: () => MockClient((r) async {
            if (r.url.path.endsWith('/session'))
              return json({'accessToken': 'synthetic', 'expiresIn': 900});
            expect(r.url.path, '/api/v1/dictate');
            expect(r.headers['authorization'], 'Bearer synthetic');
            expect(
              latin1.decode(r.bodyBytes),
              contains(expense ? 'expense' : 'bill'),
            );
            uploads++;
            if (varied) return json({...data, 'text': spoken, 'items': mixed});
            return json({
              ...data,
              'kind': expense ? 'expense' : 'bill',
              if (bulk) ...{
                'text': 'Mart 450.50 and 449.01 yesterday',
                'transcript': 'Mart 450.50 and 449.01 yesterday',
                'items': [
                  row,
                  {...row, 'amount': '449.01'},
                ],
              },
            });
          }),
        );
        final ai = device(config);
        await ai.activate(consentGranted: true);
        ai.dispose();
        final voice = VoiceEntry(config, device: device, audio: () => audio);
        await tester.pumpWidget(
          home
              ? ProviderScope(
                  child: MaterialApp(
                    home: LedgerScreen(ledger: db, voiceEntry: voice),
                  ),
                )
              : MaterialApp(
                  home: Builder(
                    builder: (context) => Scaffold(
                      body: TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => BillEditor(
                              ledger: db,
                              expense: expense,
                              voiceEntry: voice,
                            ),
                          ),
                        ),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ),
        );
        Future<void> tap(String label) async {
          final finder = find.text(label).last;
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tester.pumpAndSettle();
        if (!home) await tap('Open');
        final start = home ? 'Record Expenses' : 'Smart Voice Entry';
        await tap(start);
        await tap('Cancel');
        if (home) expect(find.byType(BillEditor), findsNothing);
        expect(audio.started, 0);
        await tap(start);
        await tap('Record');
        expect(audio.started, 1);
        await tap('Cancel');
        expect(uploads, 0);
        await tap(start);
        await tap('Record');
        await tap('Stop');
        expect(uploads, 1);
        if (varied) {
          expect(find.text('Reliance Smart'), findsOneWidget);
          expect(find.text('Pharmacy'), findsOneWidget);
          await tester.ensureVisible(
            find.byIcon(Icons.remove_circle_outline).at(1),
          );
          await tester.tap(find.byIcon(Icons.remove_circle_outline).at(1));
          await tester.pumpAndSettle();
          expect(find.text('Tea shop'), findsNothing);
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Pharmacy'),
            'Health Store',
          );
          await tester.pumpAndSettle();
          expect(
            await db.expensesBetween(DateTime(2025), DateTime(2026, 1, 2)),
            isEmpty,
          );
          await tap('Save expenses');
          final saved = await db.expensesBetween(
            DateTime(2025),
            DateTime(2026, 1, 2),
          );
          expect(saved, hasLength(2));
          expect(
            saved.singleWhere((e) => e.vendor == 'Health Store').date,
            '2025-12-29',
          );
          expect(
            saved.singleWhere((e) => e.description == 'Groceries').date,
            '2025-12-31',
          );
          return;
        }
        expect(find.text('450.50'), findsOneWidget);
        expect(await db.bills(), isEmpty);
        expect(await db.expensesBetween(DateTime(2025), today), isEmpty);
        await tester.enterText(
          find.widgetWithText(TextFormField, '450.50'),
          '449.01',
        );
        await tester.pumpAndSettle();
        await tap(
          bulk
              ? 'Save expenses'
              : expense
              ? 'Save expense'
              : 'Confirm bill',
        );
        if (bulk) {
          expect(find.textContaining('look alike'), findsOneWidget);
          await tap('Edit');
          expect(await db.expensesBetween(DateTime(2025), today), isEmpty);
          await tap('Save expenses');
          await tap('Confirm & Save');
        }
        if (expense) {
          final saved = await db.expensesBetween(DateTime(2025), today);
          expect(saved, hasLength(bulk ? 2 : 1));
          expect(saved.map((e) => e.paise), everyElement(44901));
          expect(
            saved.map((e) => e.operationId).toSet(),
            hasLength(saved.length),
          );
        } else {
          final saved = (await db.bills()).single;
          expect(saved.paise, 44901);
          expect(saved.due, '2025-12-31');
          expect(saved.paidOn, isNull);
        }
        expect(uploads, 1);
      },
    );
  }
}
