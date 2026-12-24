import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final reduce in [true, false]) {
    testWidgets('Only the tapped control responds, reduced motion $reduce', (
      tester,
    ) async {
      var taps = 0, clicks = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') clicks++;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Scaffold(
              body: Column(
                children: [
                  ListTile(
                    title: const Text('Row'),
                    onTap: () => fail('Row stole the tap'),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => taps++,
                    ).withPress(),
                  ).withPress(),
                  const FilledButton(
                    onPressed: null,
                    child: Text('Disabled'),
                  ).withPress(),
                ],
              ),
            ),
          ),
        ),
      );
      final button = find.byType(IconButton);
      final initial = tester.getRect(button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.getRect(button).width,
        reduce ? equals(initial.width) : lessThan(initial.width),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(button), initial);
      expect(taps, 1);
      expect(clicks, 1);
      await tester.tap(find.text('Disabled'), warnIfMissed: false);
      final gesture = await tester.startGesture(initial.center);
      await gesture.moveBy(const Offset(-55, 0));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(clicks, 1);
      expect(taps, 1);
    });
  }
}
