import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';
import 'package:kuberai_mobile/assistant/document_capture.dart';
import 'package:kuberai_mobile/assistant/document_screen.dart';
import 'package:kuberai_mobile/assistant/insights_screen.dart';
import 'package:kuberai_mobile/assistant/member_words.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final today = DateTime(2026, 12, 27);
  const l = AssistantLanguage.english;
  const id = '11111111-2222-3333-4444-555555555555';
  final operation = 'document:' + 'a' * 64;
  late Ledger ledger;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    ledger = Ledger(NativeDatabase.memory());
  });
  tearDown(() => ledger.close());

  Map<String, dynamic> receipt({
    String kind = 'receipt',
    String total = '₹450.00',
    String currency = 'INR',
  }) {
    final values = {
      'kind': kind,
      'total': total,
      'currency': currency,
      'merchant': 'Test shop',
      'documentDate': '2025-04-02',
      'description': 'Tea',
      'dueDate': null,
    };
    return {
      'partial': false,
      'draft': [
        for (final e in values.entries)
          {'field': e.key, 'value': e.value, 'confidence': 0.96, 'page': 1},
      ],
      'items': [
        {'description': 'Tea', 'amount': '450'},
      ],
    };
  }

  HttpAssistantTransport gateway(
    Map<String, dynamic> Function(http.Request) handler,
  ) => HttpAssistantTransport(
    AssistantConfig.resolve(enabled: true)!,
    now: () => today,
    session: () =>
        AssistantSession('test', today.add(const Duration(hours: 1))),
    createClient: () => MockClient((r) async {
      expect(r.headers['authorization'], 'Bearer test');
      return http.Response.bytes(
        utf8.encode(jsonEncode(handler(r))),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('document rendering strips trailing file data before review', (
    tester,
  ) async {
    final original = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
    );
    final data = base64Decode(
      base64Encode([...original, ...utf8.encode('private-marker')]),
    );
    final png = await tester.runAsync(() => documentPixels(data));
    expect(png, isNotNull);
    expect(latin1.decode(png!), isNot(contains('private-marker')));
  });

  test(
    'polling observes cancellation and never requests a failed result',
    () async {
      var count = 0;
      final job = DocumentJob(
        id,
        operation,
        today.add(const Duration(minutes: 1)),
      );
      final transport = gateway((r) {
        count++;
        return {'status': count == 1 ? 'running' : 'failed'};
      });
      var active = true;
      await expectLater(
        job.poll(
          transport,
          () => active,
          now: () => today,
          wait: (d) async {
            active = false;
          },
        ),
        throwsA(isA<AssistantFailure>()),
      );
      expect(count, 1);
      await expectLater(
        job.poll(transport, () => true, now: () => today),
        throwsA(isA<AssistantFailure>()),
      );
      expect(count, 2);
    },
  );

  test('document review handles uncertain INR, returns, credits, missing dates and expiry', () async {
    for (final kind in ['refund', 'transfer', 'credit']) {
      expect(DocumentDraft(receipt(kind: kind)).blocked, isTrue);
    }
    expect(DocumentDraft(receipt(currency: 'USD')).blocked, isTrue);
    expect(DocumentDraft(receipt(total: '12,34')).amount, isEmpty);
    expect(DocumentDraft(receipt(total: '₹১,২৩৪.৫০')).amount, '1234.50');
    expect(DocumentDraft(receipt(kind: 'invoice')).date('dueDate'), isNull);
    final job = DocumentJob(id, operation, today);
    final transport = gateway((_) => fail('unexpected request'));
    await expectLater(
      job.poll(transport, () => true, now: () => today),
      throwsA(isA<AssistantFailure>()),
    );
    await expectLater(
      job.poll(transport, () => false),
      throwsA(isA<AssistantFailure>()),
    );
    for (final lang in AssistantLanguage.values) {
      for (final key in memberWords.keys) {
        expect(lang.member(key), isNotEmpty);
      }
    }
  });

  testWidgets(
    'consented image becomes a single editable expense only after local save',
    (t) async {
      final calls = <String>[];
      final transport = gateway((r) {
        calls.add(r.method);
        if (r.method == 'POST') {
          expect(r.url.path, '/api/v1/documents');
          expect(latin1.decode(r.bodyBytes), contains('name="consent"'));
          return {'jobId': id, 'expiresIn': 600};
        }
        if (r.url.path.endsWith('/results')) return receipt();
        return {'status': 'completed'};
      });
      await t.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: DocumentScreen(
            ledger: ledger,
            language: l,
            transport: transport,
            pick: (_) async => (
              bytes: base64Decode(
                'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
              ),
              mime: 'image/png',
              operation: operation,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text(l.tr('camera')));
      expect(calls, isEmpty);
      await tap(t, find.textContaining('Allow once'));
      expect(calls, ['POST', 'GET', 'GET']);
      expect(await documentImported(ledger, operation), isFalse);
      await tap(t, find.byType(CheckboxListTile));
      await tap(t, find.text(l.tr('add')));
      expect(await documentImported(ledger, operation), isFalse);
      expect(find.text('450.00'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, '450.00'), '425.50');
      await tap(t, find.text('Save expense'));
      final rows = await ledger.expensesBetween(
        DateTime(2025, 4),
        DateTime(2025, 5),
      );
      expect(rows.single.paise, 42550);
      expect(await documentImported(ledger, operation), isTrue);
    },
  );

  testWidgets(
    'narrow multilingual capture and restored bill leave a missing due date blank',
    (t) async {
      t.view.physicalSize = const Size(320, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final transport = gateway((r) {
        expect(r.method, 'GET');
        return r.url.path.endsWith('/results')
            ? receipt(kind: 'invoice')
            : {'status': 'completed'};
      });
      for (final language in [...AssistantLanguage.values.skip(1), l]) {
        FlutterSecureStorage.setMockInitialValues({
          transport.documentKey: jsonEncode({
            'operation': operation,
            'id': id,
            'until': DateTime.now()
                .add(const Duration(minutes: 5))
                .toIso8601String(),
          }),
        });
        await t.pumpWidget(
          MaterialApp(
            theme: carbonTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 720),
                textScaler: TextScaler.linear(1.35),
              ),
              child: DocumentScreen(
                key: ValueKey(language),
                ledger: ledger,
                language: language,
                transport: transport,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, find.text(language.tr('reviewLabel')));
        expect(find.text(language.member('verify')), findsOneWidget);
        expect(t.takeException(), isNull);
      }
      await tap(t, find.byType(CheckboxListTile));
      await tap(t, find.text(l.tr('addBill')));
      expect(await ledger.bills(), isEmpty);
      await tap(t, find.text('Confirm bill'));
      final bill = (await ledger.bills()).single;
      expect(bill.due, isNull);
      expect(bill.paise, 45000);
      expect(await documentImported(ledger, operation), isTrue);
    },
  );

  testWidgets(
    'restoring the job requires explicit review and never uploads twice',
    (t) async {
      var requests = 0;
      final transport = gateway((r) {
        expect(r.method, 'GET');
        requests++;
        return r.url.path.endsWith('/results')
            ? receipt(kind: 'refund')
            : {'status': 'completed'};
      });
      FlutterSecureStorage.setMockInitialValues({
        transport.documentKey: jsonEncode({
          'operation': operation,
          'id': id,
          'until': DateTime.now()
              .add(const Duration(minutes: 5))
              .toIso8601String(),
        }),
      });
      await t.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: DocumentScreen(
            ledger: ledger,
            language: l,
            transport: transport,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(requests, 0);
      await tap(t, find.text('Review'));
      expect(requests, 2);
      expect(find.text(l.member('blocked')), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
    },
  );

  testWidgets(
    'separate specialist, Prism and discussion requests use only approved fields',
    (t) async {
      await ledger.spend(
        'Private shop',
        10000,
        DateTime(2026, 11, 3),
        tags: ['dining'],
      );
      await ledger.spend(
        'Private shop',
        9000,
        DateTime(2026, 10, 3),
        tags: ['dining'],
      );
      final calls = <String>[];
      final transport = gateway((r) {
        final path = r.url.path.split('/').last;
        calls.add(path);
        final body = jsonDecode(r.body);
        expect(r.body, isNot(contains('Private shop')));
        if (path == 'deep-analysis') {
          expect(body['eligiblePaise'], {'dining': 10000});
          expect(body['priorPaise'], {'dining': 9000});
          return {
            'strategies': [
              for (final n in [700, 1500])
                {
                  'schemaVersion': 1,
                  'categoryReductions': [
                    {'category': 'dining', 'monthlyReductionPaise': n},
                  ],
                },
            ],
          };
        }
        if (path == 'assess') {
          expect(body['facts']['firstPaise'], 700);
          return {
            'snapshotId': body['snapshotId'],
            'requestId': 'fake',
            'action': 'second',
            'attention': false,
            'pressure': 'low',
          };
        }
        return {
          'snapshotId': body['snapshot']['snapshotId'],
          'requestId': 'fake',
          'text': 'Prefer the stronger option.',
        };
      });
      await t.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: InsightsScreen(
            ledger: ledger,
            language: l,
            transport: transport,
            excluded: const {},
            now: () => today,
          ),
        ),
      );
      await tap(t, find.text(l.tr('save')));
      await t.enterText(find.byType(TextField).at(1), '100');
      await t.enterText(find.byType(TextField).at(2), '4');
      await tap(t, find.text(l.member('deep')));
      expect(calls, isEmpty);
      await tap(t, find.textContaining('Allow once · Token Factory'));
      expect(calls, ['deep-analysis']);
      expect(find.text(l.amount(6000)), findsOneWidget);
      expect(find.text(l.amount(4000)), findsOneWidget);
      await tap(t, find.textContaining('Allow once · Prism'));
      expect(calls, ['deep-analysis', 'assess']);
      await tap(t, find.textContaining(l.tr('discuss')));
      expect(calls, ['deep-analysis', 'assess', 'discuss']);
      expect(find.text('Prefer the stronger option.'), findsOneWidget);
    },
  );
}
