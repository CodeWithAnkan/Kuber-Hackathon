import 'dart:async';

import 'package:drift/native.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';

import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_screen.dart';
import 'package:kuberai_mobile/carbon.dart';

import 'package:kuberai_mobile/app_update.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';

import 'assistant_controller_test.dart'
    show TestStore, TestGateway, assistantFor;

void main() {
  test('the release channel and assistant flags are independent', () {
    const checkUrl = String.fromEnvironment('UPDATE_CHECK_URL');
    const enabled = bool.fromEnvironment('KUBER_AI_ENABLED');
    final config = AssistantConfig.resolve();
    expect(UpdateConfig.fromEnvironment().updateCheckUrl, checkUrl);
    expect(config != null, enabled);
    if (enabled) {
      expect(config!.origin.scheme, 'https');
      expect(config.origin.userInfo, isEmpty);
    }
  });
  late TestStore store;
  late TestGateway gateway;
  late AssistantController c;
  setUp(() {
    store = TestStore();
    gateway = TestGateway();
  });
  Future<void> open(WidgetTester tester) async {
    c = assistantFor(store, gateway);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: carbonTheme(),
        home: AssistantScreen(config: c.config, create: () => c),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final item = find.text(label);
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  Future<void> consent(WidgetTester tester) async {
    final box = find.byType(Checkbox);
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    await tester.tap(box);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Insights can return a masked question to ordinary chat without submitting a form',
    (tester) async {
      final ledger = Ledger(NativeDatabase.memory());
      addTearDown(ledger.close);
      final config = AssistantConfig.resolve(enabled: true)!;
      c = AssistantController(
        config,
        personalLedger: ledger,
        preferences: store,
        device: AssistantDevice(
          config,
          storage: store,
          createClient: gateway.create,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: AssistantScreen(config: config, create: () => c),
        ),
      );
      await tester.pumpAndSettle();
      await consent(tester);
      await tap(tester, 'Get Started');
      await tester.tap(find.byTooltip('Financial Insights'));
      await tester.pumpAndSettle();
      await tap(tester, 'Purchase price');
      await tap(tester, 'Review');
      await tester.enterText(
        find.byType(TextField).first,
        'What is a budget? test@example.org',
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Open question in chat');
      expect(find.text('What is a budget? [private]'), findsOneWidget);
      expect(gateway.requests, isEmpty);
      await tester.enterText(find.byType(TextField), 'What is a budget?');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(
        gateway.requests.single.messages.single.toJson()['content'],
        'What is a budget?',
      );
    },
  );

  testWidgets('decline returns to home without activation', (tester) async {
    c = assistantFor(store, gateway);
    await tester.pumpWidget(
      MaterialApp(
        theme: carbonTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    AssistantScreen(config: c.config, create: () => c),
              ),
            ),
            child: const Text('Home'),
          ),
        ),
      ),
    );
    await tap(tester, 'Home');
    expect(find.byType(TextField), findsNothing);
    await tap(tester, 'Get Started');
    expect(gateway.redemptions, 0);
    await tap(tester, 'Maybe Later');
    expect(find.text('Home'), findsOneWidget);
    expect(store.on, isFalse);
  });
  testWidgets(
    'activation fails offline, retry succeeds, restore skips consent',
    (tester) async {
      gateway.offline = true;
      await open(tester);
      await consent(tester);
      await tap(tester, 'Get Started');
      expect(gateway.redemptions, 1);
      expect(store.on, false);
      expect(find.textContaining('connection'), findsOneWidget);
      gateway.offline = false;
      await tap(tester, 'Retry');
      expect(gateway.redemptions, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester);
      expect(find.text('Ask Kuber AI'), findsOneWidget);
      expect(gateway.redemptions, 2);
    },
  );
  testWidgets('pending activation blocks a second tap', (tester) async {
    final pending = gateway.refreshing = Completer<AssistantSession>();
    await open(tester);
    await consent(tester);
    final action = find.text('Get Started');
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pump();
    await tester.tap(find.text('Activating Kuber AI…'));
    expect(gateway.redemptions, 1);
    pending.complete(AssistantSession('token', DateTime.now()));
    await tester.pumpAndSettle();
    expect(find.text('Ask Kuber AI'), findsOneWidget);
  });
  testWidgets(
    'anonymous activation, editable review, explicit send, clear and revoke',
    (tester) async {
      await open(tester);
      await consent(tester);
      await tap(tester, 'Get Started');
      expect(gateway.redemptions, 1);
      await tester.enterText(
        find.byType(TextField),
        'Budget for name@example.org',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(gateway.requests, isEmpty);
      expect(find.textContaining('name@example.org'), findsNothing);
      await tap(tester, 'Edit message');
      gateway.offline = true;
      await tester.enterText(find.byType(TextField), 'চা ২৫.৫০');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('connection'), findsOneWidget);
      expect(gateway.requests, hasLength(1));
      gateway.offline = false;
      await tap(tester, 'Retry');
      expect(
        gateway.requests.last.messages.single.toJson()['content'],
        'চা 25.50',
      );
      expect(find.textContaining('weekly'), findsOneWidget);
      expect((await c.device.history.load()).single.question, 'চা 25.50');
      await tester.tap(find.byTooltip('Clear history'));
      await tester.pumpAndSettle();
      await tap(tester, 'Cancel');
      expect(find.textContaining('weekly'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear history'));
      await tester.pumpAndSettle();
      await tap(tester, 'Clear history');
      expect(await c.device.history.load(), isEmpty);
      expect(find.textContaining('weekly limit'), findsNothing);
      await tester.tap(find.byTooltip('AI settings'));
      await tester.pumpAndSettle();
      expect(find.text('Demo Access Code'), findsNothing);
      await tap(tester, 'Revoke access and disable');
      await tap(tester, 'Disable');
      expect(gateway.revocations, 1);
      expect(find.text('Get Started'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('normal multiline composer at 320dp with keyboard open', (
    tester,
  ) async {
    await open(tester);
    await consent(tester);
    await tap(tester, 'Get Started');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.multiline);
    expect(field.textInputAction, TextInputAction.newline);
    expect(field.enableSuggestions, isTrue);
    expect(field.autocorrect, isTrue);
    expect(field.obscureText, isFalse);
    expect(field.autofillHints, isNull);
    expect(field.enableIMEPersonalizedLearning, isFalse);
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(find.byType(TextField), 'बजट\nবাংলা');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(gateway.requests, hasLength(1));
    expect(find.text('बजट\nবাংলা'), findsOneWidget);
  });
}
