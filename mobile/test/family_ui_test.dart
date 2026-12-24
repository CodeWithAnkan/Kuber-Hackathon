import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/capture.dart';
import 'package:kuberai_mobile/family.dart';
import 'package:kuberai_mobile/family_screen.dart';
import 'package:kuberai_mobile/family_widgets.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DemoFamily extends FamilyService {
  DemoFamily()
    : super(
        Ledger(NativeDatabase.memory()),
        SupabaseClient('https://test.invalid', 'test'),
        Uri.https('join.example.test'),
      );
  bool empty = false;
  late final membership = Completer<void>();
  final actions = <String>[];

  @override
  Future<void> refreshMembership() async {
    await membership.future;
    empty = error != null;
    notifyListeners();
  }

  @override
  void dismissInvite() {
    inviteToken = null;
    notifyListeners();
  }

  void refreshView() => notifyListeners();

  bool signedIn = true;
  @override
  String? get account => signedIn ? 'a' : null;
  @override
  String? get accountName => signedIn ? 'Priya' : null;
  @override
  FamilyJson get group => empty
      ? {}
      : {
          'id': 'g',
          'name': 'Sharma Family',
          'admin': 'a',
          'members': [
            {'id': 'a', 'name': 'Priya'},
            {'id': 'b', 'name': 'Rohan'},
            {'id': 'c', 'name': 'Ananya'},
            {'id': 'd', 'name': 'Meera'},
          ],
          'items': [
            for (final (label, id, name, amount) in [
              ('Groceries', 'a', 'Priya', 85000),
              ('Apollo Pharmacy', 'b', 'Rohan', 64000),
              ('IndianOil Fuel', 'c', 'Ananya', 70000),
              ('Power', 'd', 'Meera', 245000),
            ])
              {
                'id': id,
                'kind': id == 'd' ? 'bill' : 'expense',
                'owner': id,
                'author': name,
                'data': {
                  'label': label,
                  'paise': amount,
                  'tags': [label],
                  'date': id == 'd' ? null : day(DateTime.now()),
                  'due': id == 'd' ? '2026-12-24' : null,
                  'note': 'Weekly vegetables, milk and bread',
                },
              },
            for (final id in ['a', 'b'])
              {
                'id': 'reply$id',
                'kind': 'comment',
                'parent': id,
                'author': 'Ananya',
                'owner': 'c',
                'updated': '2026-12-21T12:00:00Z',
                'data': {'text': 'Thanks!'},
              },
          ],
        };
  @override
  Future<FamilyJson> preview(String token) async => {
    'name': 'Sharma Family',
    'inviter': 'Priya',
    'member_count': 4,
  };
  @override
  Future<FamilyJson> call(String action, [FamilyJson args = const {}]) async {
    actions.add(action);
    if (action == 'join' || action == 'create') return {};
    expect(action, 'invite');
    return {'token': 'a' * 32};
  }

  @override
  Future<void> signIn() async {
    signedIn = true;
    notifyListeners();
  }

  Future<void> close() async {
    dispose();
    await client.dispose();
    await ledger.close();
  }
}

Future<void> showFamily(
  WidgetTester tester,
  DemoFamily family, {
  double width = 360,
  double scale = 1,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = Size(width, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: carbonTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: disableAnimations,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: FamilyScreen(
          family: family,
          openEntry: (_, _) async {},
          selectPage: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late DemoFamily fixture;
  setUp(() {
    fixture = DemoFamily();
  });
  tearDown(() => fixture.close());
  for (final joining in [false, true]) {
    final action = joining ? 'join' : 'create';
    testWidgets('Family $action waits for membership then transitions once', (
      tester,
    ) async {
      fixture.empty = true;
      if (joining) fixture.inviteToken = 'a' * 32;
      await showFamily(tester, fixture);
      if (!joining) {
        await tester.tap(find.text('Create a family'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Sharma Family');
      }
      await tester.tap(find.text(joining ? 'Join family' : 'Create'));
      await tester.pumpAndSettle();
      expect(fixture.actions, [action]);
      final loading = find.text(
        joining ? 'Opening family…' : 'Creating family…',
      );
      expect(loading, findsOneWidget);
      expect(find.byTooltip('Manage family'), findsNothing);
      if (joining) {
        expect(fixture.inviteToken, isNotNull);
        expect(find.text('Create a family'), findsNothing);
      }

      fixture.membership.complete();
      await tester.pump(); // Resolve the membership request.
      await tester.pump(); // Build the first dashboard frame.
      await tester.pump(const Duration(milliseconds: 90));
      final dashboard = find.text('Combined Spending Today');
      expect(dashboard, findsOneWidget);
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: dashboard, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      expect(opacity(), inExclusiveRange(0, 1));
      expect(loading, findsOneWidget);
      if (joining) expect(find.text('Create a family'), findsNothing);
      await tester.pumpAndSettle();
      expect(loading, findsNothing);
      expect(fixture.inviteToken, isNull);
      expect(opacity(), 1);
      fixture.refreshView();
      await tester.pump();
      expect(opacity(), 1);
      expect(fixture.actions, [action]);
    });
  }

  testWidgets(
    'Failed membership refresh retries without rejoining, with motion off',
    (tester) async {
      fixture
        ..empty = true
        ..inviteToken = 'a' * 32;
      await showFamily(tester, fixture, disableAnimations: true);
      await tester.tap(find.text('Join family'));
      await tester.pumpAndSettle();
      fixture.error = 'Offline';
      fixture.membership.complete();
      await tester.pumpAndSettle();
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Create a family'), findsNothing);
      expect(find.text('Join family'), findsNothing);
      fixture.error = null;
      await tester.tap(find.byTooltip('Retry sync'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Combined Spending Today'), findsOneWidget);
      expect(find.text('Offline'), findsNothing);
      expect(fixture.actions, ['join']);
    },
  );

  testWidgets(
    'Settings keeps the account card tied to sign-in at large text sizes',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: SettingsScreen(ledger: fixture.ledger, family: fixture),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
        findsOneWidget,
      );
      final delete = find.text('Delete cloud account');
      await tester.scrollUntilVisible(delete, 220);
      await tester.pumpAndSettle();
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      expect(delete, findsOneWidget);
      expect(find.text('ACCOUNT'), findsOneWidget);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.textContaining('Transfer administration'), findsOneWidget);
      fixture.signedIn = false;
      fixture.refreshView();
      await tester.pumpAndSettle();
      expect(delete, findsNothing);
      expect(find.text('ACCOUNT'), findsNothing);
    },
  );

  testWidgets(
    'Family search and calendar use shared entries and selected date',
    (tester) async {
      await showFamily(tester, fixture);
      final screen = tester.state<FamilyScreenState>(find.byType(FamilyScreen));
      screen.browse();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Rohan');
      await tester.pumpAndSettle();
      expect(find.text('Apollo Pharmacy'), findsOneWidget);
      expect(find.text('Groceries'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      DateTime? picked;
      bool? expense;
      screen.browse(
        add: (date, isExpense) {
          picked = date;
          expense = isExpense;
        },
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      for (final label in ['Add expense', 'Add bill']) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        final now = DateTime.now();
        expect(picked, DateTime(now.year, now.month - 1));
        expect(expense, label == 'Add expense');
      }
    },
  );
  testWidgets(
    'Member filters keep combined totals and separate detail actions',
    (tester) async {
      final family = fixture;
      await showFamily(tester, family);
      expect(find.text('₹2,190'), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.widgetWithText(FamilyCard, 'Outstanding Bills'),
          matching: find.text('₹2,450'),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.widgetWithText(TextButton, 'Rohan'));
      await tester.pumpAndSettle();
      final pill = find.byKey(const Key('home-filter-pill'));
      final start = tester.getTopLeft(pill).dx;
      await tester.tap(find.widgetWithText(TextButton, 'Rohan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 155));
      final halfway = tester.getTopLeft(pill).dx;
      await tester.pumpAndSettle();
      expect(halfway, greaterThan(start));
      expect(tester.getTopLeft(pill).dx, greaterThan(halfway));
      expect(find.text('Groceries'), findsNothing);
      expect(find.text('₹2,190'), findsNWidgets(2));
      await tester.ensureVisible(find.text('Apollo Pharmacy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apollo Pharmacy'));
      await tester.pumpAndSettle();
      expect(find.text('View only'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Thanks!'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1234567890' * 4);
      await tester.pumpAndSettle();
      expect(find.text('30/30'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('All members'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All members'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Groceries'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('Family Comments'), findsOneWidget);
    },
  );
  testWidgets('Narrow dashboard and invite targets fit enlarged text', (
    tester,
  ) async {
    await showFamily(tester, fixture, width: 320, scale: 1.35);
    expect(find.text('Combined Spending Today'), findsOneWidget);
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(find.text('Invite Link'), findsOneWidget);
    await tester.tap(find.text('Share invite link'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('More apps'), findsOneWidget);
  });
  testWidgets(
    'Family buttons press once and the link form stays open for corrections',
    (tester) async {
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate')
          calls.add(call.arguments as String);
        if (call.method == 'Clipboard.getData')
          return {'text': fixture.inviteLink('a' * 32).toString()};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await showFamily(tester, fixture..empty = true, width: 320);
      for (final label in ['Create a family', 'Join with a link']) {
        calls.clear();
        final button = find.widgetWithText(FilledButton, label);
        final width = tester.getRect(button).width;
        final gesture = await tester.startGesture(tester.getCenter(button));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 95));
        expect(tester.getRect(button).width, lessThan(width));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(calls, ['HapticFeedbackType.selectionClick']);
        expect(find.byType(LedgerDialog), findsOneWidget);
        expect(find.byType(BackdropFilter), findsWidgets);
        if (label == 'Create a family') {
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
        }
      }
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'bad link');
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid Kuber invitation link.'), findsOneWidget);
      expect(fixture.inviteToken, isNull);
      await tester.tap(find.byTooltip('Paste link'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preview'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(LedgerDialog), findsOneWidget);
      expect(fixture.inviteToken, isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.byType(LedgerDialog), findsNothing);
      expect(fixture.inviteToken, 'a' * 32);
      expect(find.text('Join family'), findsOneWidget);
    },
  );

  testWidgets('Empty Family keeps opt-in and offline guidance visible', (
    tester,
  ) async {
    await showFamily(
      tester,
      fixture
        ..empty = true
        ..signedIn = false,
      width: 320,
    );
    expect(find.text('Create a family'), findsOneWidget);
    expect(find.text('Join with a link'), findsOneWidget);
    expect(find.text('Personal stays private'), findsOneWidget);
    expect(find.text('Works offline too'), findsOneWidget);
  });
  testWidgets('Invitation needs explicit confirmation after sign-in', (
    tester,
  ) async {
    await showFamily(
      tester,
      fixture
        ..empty = true
        ..signedIn = false
        ..inviteToken = 'a' * 32,
      width: 320,
      scale: 1.3,
    );
    expect(find.text('4 active'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Join family'), findsOneWidget);
  });
  testWidgets('Bulk editor carries sharing only for the selected family', (
    tester,
  ) async {
    for (final target in [null, 'other', 'g']) {
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: BillEditor(
            key: ValueKey(target),
            expense: true,
            ledger: fixture.ledger,
            family: fixture,
            shareTarget: target,
            startBulk: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bulk Expense Entry (2 items)'), findsOneWidget);
      expect(
        tester.widget<FamilyShareOption>(find.byType(FamilyShareOption)).value,
        target == 'g',
      );
    }
  });
  testWidgets('Long family names and batch scope fit the sharing option', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bool value = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: carbonTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => FamilyShareOption(
              name: 'A very long family name for the whole household',
              value: value,
              bulk: true,
              onChanged: (v) => update(() => value = v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Share with family'));
    await tester.pumpAndSettle();
    expect(find.text('Applies to the whole batch.'), findsOneWidget);
  });
}
