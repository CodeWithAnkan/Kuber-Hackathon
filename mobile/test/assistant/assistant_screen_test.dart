import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_screen.dart';
import 'package:kuberai_mobile/carbon.dart';

import 'package:kuberai_mobile/app_update.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';

import 'assistant_controller_test.dart'
    show TestStore, TestGateway, assistantFor;

import 'demo_fixture.dart';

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
    c = assistantFor(store, gateway);
  });
  Future<void> open(WidgetTester tester) async {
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

  testWidgets('lookup outage stays in AI and recovers on explicit retry', (
    tester,
  ) async {
    gateway.offline = true;
    await open(tester);
    await tap(tester, 'Enable Kuber AI');
    expect(gateway.lookups, 1);
    expect(gateway.redemptions, 0);
    gateway.offline = false;
    await tap(tester, 'Retry demo code');
    await tap(tester, 'Use demo code');
    expect(store.savedCode, syntheticDemoCode);
    expect(gateway.redemptions, 1);
    expect(gateway.lookups, 2);
  });
  testWidgets('default off, opt out without redeeming or contacting chat', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(TextField), findsNothing);
    await tap(tester, 'Keep AI off');
    expect(gateway.lookups, 0);
    expect(gateway.redemptions, 0);
    expect(gateway.requests, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('shared code, editable review, explicit send, clear and revoke', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Enable Kuber AI');
    expect(find.text('Demo Access Code'), findsOneWidget);
    expect(gateway.lookups, 1);
    final messenger = tester.binding.defaultBinaryMessenger;
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData')
        copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tap(tester, 'Copy');
    expect(copied, syntheticDemoCode);
    expect(find.text('Copied'), findsOneWidget);
    await tap(tester, 'Autofill');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      syntheticDemoCode,
    );
    await tap(tester, 'Connect');
    expect(store.savedCode, syntheticDemoCode);
    expect(gateway.redemptions, 1);
    await tester.enterText(
      find.byType(TextField),
      'Budget for name@example.org',
    );
    await tap(tester, 'Review message');
    expect(gateway.requests, isEmpty);
    expect(find.textContaining('name@example.org'), findsNothing);
    await tap(tester, 'Edit message');
    await tester.enterText(find.byType(TextField), 'চা ২৫.৫০');
    await tap(tester, 'Review message');
    gateway.offline = true;
    await tap(tester, 'Send');
    expect(find.text('Send'), findsOneWidget);
    expect(find.textContaining('connection'), findsOneWidget);
    expect(gateway.requests, hasLength(1));
    gateway.offline = false;
    await tap(tester, 'Send');
    expect(
      gateway.requests.last.messages.single.toJson()['content'],
      'চা 25.50',
    );
    expect(find.textContaining('weekly'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear chat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('weekly limit'), findsNothing);
    await tester.tap(find.byTooltip('AI settings'));
    await tester.pumpAndSettle();
    expect(find.text('Demo Access Code'), findsOneWidget);
    expect(find.text(syntheticDemoCode), findsOneWidget);
    await tap(tester, 'Revoke access and disable');
    expect(gateway.revocations, 1);
    expect(find.text('Enable Kuber AI'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
