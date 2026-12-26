import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_preferences.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/assistant/personal_language.dart';
import 'package:kuberai_mobile/assistant/personal_strings.dart';
import 'package:kuberai_mobile/analytics.dart';
import 'package:kuberai_mobile/app_update.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/ledger_search.dart';
import 'package:kuberai_mobile/loans.dart';
import 'package:kuberai_mobile/settings.dart';

class _Preferences implements SharedPreferencesAsync {
  final values = <String, String>{};
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<String?> getString(String key) async => values[key];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget app(AssistantLanguage lang, Widget child) => PersonalLanguage(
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

void main() {
  test(
    'all static text uses the intended script and preserves substitutions',
    () {
      const pages = [
        0,
        0x900,
        0x980,
        0xb80,
        0xc00,
        0x900,
        0xa80,
        0xc80,
        0xd00,
        0xa00,
        0xb00,
      ];
      for (final entry in [...personalPhrases.entries, ...phrases.entries]) {
        expect(
          entry.value,
          hasLength(AssistantLanguage.values.length),
          reason: entry.key,
        );
        for (final lang in AssistantLanguage.values.skip(1)) {
          final v = entry.value[lang.index];
          final start = pages[lang.index];
          expect(
            v.runes.any((c) => c >= start && c < start + 128),
            isTrue,
            reason: '${lang.code} ${entry.key} $v',
          );
          expect(v, isNot(entry.value.first), reason: entry.key);
          expect(
            '@'.allMatches(v).length,
            '@'.allMatches(entry.value.first).length,
          );
        }
      }
      expect(
        () => AssistantLanguage.hindi.tr('mistypedKey'),
        throwsArgumentError,
      );
      expect(AssistantLanguage.odia.locale, const Locale('or', 'IN'));
      expect(AssistantLanguage.odia.code, 'od-IN');
    },
  );
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.readAsStringSync())
      .join('\n');
  final labels = {
    for (final match in RegExp(
      r'''context\.label\(\s*(['"])([^'"\n$]+)\1\s*,?\s*\)''',
    ).allMatches(sources))
      match[2]!,
    for (final failure in UpdateFailure.values) failure.userMessage,
    ...personalPhrases.keys,
    'Delete loan?',
    'Save loan',
    'Save repayment',
    'Loan terms',
    'Money borrowed',
    'Record type',
    'Bill dates',
    'Overdue',
    'No invoice date',
    'Payment or expense date',
    'Untagged',
    'All',
    'This month',
    'Last month',
    'This year',
    'Minimum',
    'Maximum',
    'App Updates',
    'Check',
    'Download update',
    'Cancel',
    'Replace ledger',
    'Keep current data',
    'Backups must be smaller than 100 MB.',
    'Receipts exceed the 100 MB backup limit.',
  }..removeWhere((s) => !RegExp('[a-zA-Z]').hasMatch(s) || s == 'PDF');
  testWidgets(
    'switching language updates the mounted screen and survives preference reads',
    (t) async {
      final storage = _Preferences();
      final preferences = AssistantPreferences(storage);
      addTearDown(
        () => AssistantPreferences.current.value = AssistantLanguage.english,
      );
      await t.pumpWidget(
        ValueListenableBuilder(
          valueListenable: AssistantPreferences.current,
          builder: (context, lang, _) =>
              app(lang, Builder(builder: (ctx) => Text(ctx.label('Settings')))),
        ),
      );
      for (final lang in AssistantLanguage.values) {
        await preferences.select(lang);
        await t.pumpAndSettle();
        expect(find.text(lang.tr('settings')), findsOneWidget);
        expect(await AssistantPreferences(storage).language(), lang);
        final ctx = t.element(find.text(lang.tr('settings')));
        expect(Localizations.localeOf(ctx), lang.locale);
        expect(ctx.tag('My café 123'), 'My café 123');
        expect(asciiDigits(lang.amount(-123456789)), '−₹12,34,567.89');
        expect(asciiDigits(lang.date('2026-02-03')), '03-02-2026');
        expect(asciiDigits(lang.digits('62%')), '62%');
        if (lang.index != 0) {
          final missing = labels.where((s) => ctx.label(s) == s);
          expect(missing, isEmpty, reason: lang.code);
        }
      }
    },
  );
  const merchant = 'Lotus 42';
  for (final lang in AssistantLanguage.values) {
    testWidgets(
      '${lang.code} narrow Settings, ledger search, filters, loans and analytics',
      (t) async {
        t.view.physicalSize = const Size(320, 700);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final db = Ledger(NativeDatabase.memory());
        addTearDown(db.close);
        final summary = await t.runAsync(() async {
          final now = DateTime.now();
          await db.spend(merchant, 1500, now, tags: ['dining']);
          await db.setBudget(now, 3000);
          return db.overview(now);
        });
        Future<void> open(Widget view) async {
          await t.pumpWidget(app(lang, view));
          await t.pumpAndSettle();
        }

        await open(SettingsScreen(ledger: db));
        expect(find.text(lang.tr('settings')), findsOneWidget);
        const row = LedgerRow(
          merchant,
          1500,
          ['dining', 'My Tag'],
          expense: true,
          paid: '2026-12-26',
        );
        await open(const LedgerSearch([row]));
        final ctx = t.element(find.byType(LedgerSearch));
        expect(find.text(merchant), findsOneWidget);
        expect(
          filterLedger([row], lang.categoryName('dining'), displayTag: ctx.tag),
          [row],
        );
        expect(row.tags, ['dining', 'My Tag']);
        await t.tap(find.byTooltip(ctx.label('Filters')));
        await t.pumpAndSettle();
        expect(find.text(ctx.label('Filters')), findsOneWidget);

        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await open(LoansPage(db));
        final add = find.text(
          lang.index == 0
              ? 'Add money lent'
              : personalPhrases['Money lent']![lang.index],
        );
        await t.tap(add.last);
        await t.pumpAndSettle();
        expect(
          find.text(personalPhrases['Principal']![lang.index]),
          findsOneWidget,
        );

        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await open(
          Scaffold(
            body: Analytics(ledger: db, summary: summary!),
          ),
        );
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
