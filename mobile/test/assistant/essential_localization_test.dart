import 'package:kuberai_mobile/assistant/assistant_intent.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/assistant/personal_language.dart';
import 'package:kuberai_mobile/assistant/assistant_cards.dart';
import 'package:kuberai_mobile/assistant/assistant_response.dart';
import 'package:kuberai_mobile/capture.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/planning.dart';
import 'package:kuberai_mobile/spending.dart';

void main() {
  test(
    'each static message has a nonempty translation and preserves placeholders',
    () {
      for (final row in phrases.entries) {
        expect(
          row.value,
          hasLength(AssistantLanguage.values.length),
          reason: row.key,
        );
        for (final v in row.value) {
          expect(v.trim(), isNotEmpty, reason: row.key);
          expect(
            '@'.allMatches(v).length,
            '@'.allMatches(row.value.first).length,
            reason: row.key,
          );
        }
      }
      expect(AssistantLanguage.odia.locale.languageCode, 'or');
      expect(AssistantLanguage.odia.code, 'od-IN');
    },
  );
  for (final lang in AssistantLanguage.values) {
    testWidgets(
      '${lang.code} offline Personal editor, picker, budget, savings and bills',
      (t) async {
        expect(
          lang.categoryId(lang.categoryName('entertainment')),
          'entertainment',
        );
        expect(lang.categoryId('custom'), 'custom');
        final november = lang.monthLabel('2026-11-01');
        final query = '₹500 · $november';
        expect(savingsPeriod(query, DateTime(2026, 12)), 1);
        expect(amounts(withoutSavingsDates(query)), [50000]);
        expect(
          spoken('01-11-2026', lang),
          contains(monthNames[lang.index][10]),
        );
        t.view.physicalSize = const Size(360, 780);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final ledger = Ledger(NativeDatabase.memory());
        addTearDown(ledger.close);
        Widget app(Widget child) => PersonalLanguage(
          lang,
          child: MaterialApp(
            theme: carbonTheme(),
            locale: lang.locale,
            supportedLocales: AssistantLanguage.values.map((v) => v.locale),
            localizationsDelegates: const [
              KuberDateDelegate(),
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: child,
          ),
        );
        final today = DateTime.now();
        await t.pumpWidget(
          app(BillEditor(expense: true, ledger: ledger, spentOn: today)),
        );
        await t.pumpAndSettle();
        final ctx = t.element(find.byType(BillEditor));
        final material = MaterialLocalizations.of(ctx);
        expect(
          Localizations.localeOf(ctx).languageCode,
          lang.locale.languageCode,
        );
        expect(find.text(ctx.label('Description')), findsWidgets);
        expect(find.text(ctx.label('Save expense')), findsOneWidget);
        expect(
          find.text(ctx.label('Save expense')).hitTestable(),
          findsOneWidget,
        );
        await t.tap(find.text(ctx.label('Save expense')));
        await t.pumpAndSettle();
        expect(find.text(ctx.label('Enter a description')), findsOneWidget);
        expect(
          find.text(
            ctx.label('Enter a positive amount with up to two decimal places'),
          ),
          findsOneWidget,
        );
        final chip = find.text(
          lang.index == 0 ? 'Dining' : lang.categoryName('dining'),
        );
        await t.ensureVisible(chip);
        await t.pumpAndSettle();
        await t.tap(chip);
        await t.pumpAndSettle();
        final tags = t
            .widgetList<TextField>(find.byType(TextField))
            .where(
              (field) =>
                  field.decoration?.labelText == ctx.label('Tags (optional)'),
            )
            .single;
        expect(lang.categoryId(tags.controller!.text), 'dining');
        if (lang.index != 0)
          expect(tags.controller!.text, lang.categoryName('dining'));
        final date = find.textContaining(ctx.label('Spent on'));
        await t.ensureVisible(date);
        await t.pumpAndSettle();
        await t.tap(date);
        await t.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        expect(find.text(material.cancelButtonLabel), findsOneWidget);
        if (lang.index > 0)
          expect(
            material.formatMonthYear(today),
            isNot(const DefaultMaterialLocalizations().formatMonthYear(today)),
          );
        await t.tap(find.text(material.cancelButtonLabel));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        int? saved;
        await t.pumpWidget(
          app(
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    saved = await askBudget(context, null);
                  },
                  child: Text(lang.tr('budget')),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text(lang.tr('budget')));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), lang.digits('1234.56'));
        await t.tap(
          find.text(lang.index == 0 ? 'Save' : lang.tr('saveAction')),
        );
        await t.pumpAndSettle();
        expect(saved, 123456);
        final data = await t.runAsync(() async {
          await ledger.setBudget(today, 500000);
          await ledger.spend('Movie', 200000, today, tags: ['entertainment']);
          return ledger.overview(today);
        });
        await t.pumpWidget(
          app(
            Scaffold(
              body: Budgets(
                summary: data!,
                budget: () {},
                limit: (_) {},
                history: () {},
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.text(lang.index == 0 ? 'Near Limit' : lang.tr('near')),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
        final savings = Report('propose_savings', {
          'period': {
            'start': '2026-12-01',
            'asOf': '2026-12-26',
            'endExclusive': '2026-12-27',
          },
          'partial': true,
          'baselinePaise': 900000,
          'targetPaise': 50000,
          'projectedSpendPaise': 850000,
          'comparisonStart': '2026-11-01',
          'comparisonPaise': 920000,
          'monthlyScenarioPaise': 870000,
          'potentialReductionPaise': 50000,
          'shortfallPaise': 0,
        });
        final bill = Report('get_outstanding_summary', {
          'asOf': '2026-12-26',
          'count': 1,
          'outstandingPaise': 32000,
          'overdueCount': 1,
          'dueWithin7DaysPaise': 0,
          'bills': [
            {'label': 'Water', 'amount': 32000, 'due': '2026-12-01'},
          ],
        });
        expect(bill.explain(lang), contains(lang.amount(32000)));
        expect(bill.explain(lang), contains(lang.digits('1')));
        await t.pumpWidget(
          app(
            Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    FinancialCard(savings, lang),
                    FinancialCard(bill, lang),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text(lang.tr('actual')), findsOneWidget);
        expect(find.text(lang.tr('afterCuts')), findsOneWidget);
        expect(
          find.text(lang.tr('scenario', lang.monthLabel('2026-11-01'))),
          findsOneWidget,
        );
        expect(find.textContaining(lang.tr('unpaid')), findsWidgets);
        expect(t.takeException(), isNull);
      },
    );
  }
}
