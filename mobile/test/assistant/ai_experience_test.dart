import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kuberai_mobile/main.dart' show LedgerScreen;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:kuberai_mobile/assistant/ai_theme.dart';
import 'package:kuberai_mobile/assistant/ai_launcher.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_controller.dart';
import 'package:kuberai_mobile/assistant/assistant_device.dart';
import 'package:kuberai_mobile/assistant/assistant_screen.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:kuberai_mobile/assistant/document_screen.dart';
import 'package:kuberai_mobile/assistant/insights_screen.dart';
import 'package:kuberai_mobile/assistant/savings_challenge.dart';
import 'package:kuberai_mobile/assistant/savings_companion.dart';
import 'package:kuberai_mobile/assistant/savings_lesson.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:kuberai_mobile/ledger.dart';

import 'assistant_controller_test.dart' show TestStore, TestGateway;

class LessonPlatform extends VideoPlayerPlatform {
  final clips = <String>[];
  final events = <int, StreamController<VideoEvent>>{};
  final closed = <int>[];
  bool playing = false;
  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    clips.add(options.dataSource.asset!);
    return clips.length;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final stream = events[playerId] = StreamController<VideoEvent>(
      onCancel: () async {},
    );
    stream.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 24),
        size: const Size(1280, 720),
      ),
    );
    return stream.stream;
  }

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();
  @override
  Future<void> play(int playerId) async {
    playing = true;
  }

  @override
  Future<void> pause(int playerId) async {
    playing = false;
  }

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<Duration> getPosition(int playerId) async =>
      const Duration(seconds: 3);
  @override
  Future<void> dispose(int playerId) async {
    closed.add(playerId);
    await events.remove(playerId)!.close();
  }
}

void main() {
  const en = AssistantLanguage.english;
  void narrow(WidgetTester t) {
    t.view.physicalSize = const Size(320, 620);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Widget app(Widget child, {bool reduced = true}) => MaterialApp(
    theme: carbonTheme(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(reduced ? 1.6 : 1),
        disableAnimations: reduced,
      ),
      child: child!,
    ),
    home: child,
  );

  testWidgets('Personal Home opens Dictate and the local planner directly', (
    t,
  ) async {
    final ledger = Ledger(NativeDatabase.memory());
    addTearDown(ledger.close);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: carbonTheme(),
          home: LedgerScreen(ledger: ledger),
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final service in [AiService.voice, AiService.planner]) {
      await t.tap(find.byTooltip('Kuber AI'));
      await t.pumpAndSettle();
      final item = find.text(service.product).last;
      await t.ensureVisible(item);
      await t.pumpAndSettle();
      await t.tap(item);
      await t.pumpAndSettle();
      expect(find.byType(AssistantScreen), findsNothing);
      if (service == AiService.voice) {
        expect(find.widgetWithText(Dialog, 'Sarvam Dictate'), findsOneWidget);
        await t.tap(find.text('Cancel'));
      } else {
        expect(find.byType(SavingsChallengeScreen), findsOneWidget);
        await t.binding.handlePopRoute();
      }
      await t.pumpAndSettle();
      expect(find.byTooltip('Kuber AI'), findsOneWidget);
    }
  }, skip: AssistantConfig.resolve() == null);

  testWidgets(
    'launcher animates from its anchor and closes outside or on Back',
    (t) async {
      await t.pumpWidget(
        app(
          Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.auto_awesome),
                  onPressed: () => showAiLauncher(context, en),
                ),
              ),
            ),
          ),
          reduced: false,
        ),
      );
      for (final back in [false, true]) {
        await t.tap(find.byIcon(Icons.auto_awesome));
        await t.pump();
        await t.pump(const Duration(milliseconds: 125));
        expect(find.text('Sarvam 105B'), findsOneWidget);
        await t.pumpAndSettle();
        if (back) {
          await t.binding.handlePopRoute();
        } else {
          await t.tapAt(const Offset(750, 50));
        }
        await t.pumpAndSettle();
        expect(find.text('Sarvam Prism'), findsNothing);
      }
    },
  );

  testWidgets(
    'eight distinct launcher choices remain reachable with enlarged text in all languages',
    (t) async {
      narrow(t);
      for (final l in AssistantLanguage.values) {
        AiService? result;
        await t.pumpWidget(
          app(
            Scaffold(
              body: Align(
                alignment: Alignment.bottomLeft,
                child: Builder(
                  builder: (context) => TextButton(
                    onPressed: () async {
                      result = await showAiLauncher(context, l);
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        for (final s in l == en ? AiService.values : [AiService.document]) {
          await t.tap(find.text('Open'));
          await t.pumpAndSettle();
          for (final service in AiService.values)
            expect(find.text(service.product), findsOneWidget);
          final item = find.text(s.title(l));
          await t.ensureVisible(item);
          await t.pumpAndSettle();
          await t.tap(item);
          await t.pumpAndSettle();
          expect(result, s);
          expect(t.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'authenticated destinations restore opt-in with no automatic content calls',
    (t) async {
      narrow(t);
      FlutterSecureStorage.setMockInitialValues({});
      final ledger = Ledger(NativeDatabase.memory());
      addTearDown(ledger.close);
      final config = AssistantConfig.resolve(enabled: true)!;
      final gateway = TestGateway(), store = TestStore();
      for (final service in [
        AiService.assistant,
        AiService.analysis,
        AiService.prism,
        AiService.coach,
        AiService.document,
      ]) {
        final controller = AssistantController(
          config,
          personalLedger: ledger,
          preferences: store,
          device: AssistantDevice(
            config,
            storage: store,
            createClient: gateway.create,
          ),
        );
        await t.pumpWidget(
          app(
            AssistantScreen(
              key: ValueKey(service),
              config: config,
              service: service,
              create: () => controller,
            ),
          ),
        );
        await t.pumpAndSettle();
        if (service == AiService.assistant) {
          expect(find.text('Get Started'), findsOneWidget);
          await controller.enable(consentGranted: true);
          await t.pumpAndSettle();
          expect(find.byTooltip(en.tr('language')), findsOneWidget);
          await t.tap(find.byTooltip(en.tr('language')));
          await t.pumpAndSettle();
          await t.tap(find.text('हिन्दी'));
          await t.pumpAndSettle();
          expect(store.selected, AssistantLanguage.hindi);
        } else if (service == AiService.analysis ||
            service == AiService.prism) {
          expect(
            t.widget<InsightsScreen>(find.byType(InsightsScreen)).analysis,
            service == AiService.analysis,
          );
          expect(
            find.byType(TextField),
            findsNWidgets(service == AiService.analysis ? 2 : 1),
          );
        } else {
          expect(
            find.byType(
              service == AiService.coach ? CoachScreen : DocumentScreen,
            ),
            findsOneWidget,
          );
        }
        expect(gateway.requests, isEmpty);
        expect(gateway.redemptions, 1);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'weekly brief uses a goal only after selection and preserves essentials',
    (t) async {
      narrow(t);
      await t.pumpWidget(
        app(const SavingsChallengeScreen(language: en, suggestedGoal: 12345)),
      );
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      for (final item in [
        '₹123.45',
        en.tr('packLunch'),
        en.tr('previewBrief'),
      ]) {
        await t.ensureVisible(find.text(item));
        await t.pumpAndSettle();
        await t.tap(find.text(item));
        await t.pumpAndSettle();
      }
      final brief = t.widget<Text>(find.textContaining('Schema version')).data!;
      expect(brief, contains('₹123.45'));
      expect(brief, contains('Pack lunch'));
      expect(brief, contains('debt obligations'));
      expect(find.text(en.tr('openCowork')), findsNothing);
    },
  );

  testWidgets(
    'lesson uses native times, pause, full screen, track changes and disposal',
    (t) async {
      narrow(t);
      final original = VideoPlayerPlatform.instance,
          platform = LessonPlatform();
      VideoPlayerPlatform.instance = platform;
      addTearDown(() => VideoPlayerPlatform.instance = original);
      await t.pumpWidget(app(const SavingsLesson(language: en)));
      await t.pumpAndSettle();
      expect(find.text('00:24'), findsOneWidget);
      final play = find.text('Play video');
      await t.ensureVisible(play);
      await t.pumpAndSettle();
      await t.tap(play);
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(platform.playing, isTrue);
      expect(find.text('00:03 / 00:24'), findsOneWidget);
      await t.tap(find.byTooltip('Full screen'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Pause'));
      await t.pumpAndSettle();
      expect(platform.playing, isFalse);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      for (final lang in ['हिन्दी', 'বাংলা']) {
        final chip = find.widgetWithText(ChoiceChip, lang);
        await Scrollable.ensureVisible(t.element(chip), alignment: .5);
        await t.pumpAndSettle();
        await t.tap(chip);
        // VideoPlayerController awaits native stream cancellation before replacing a clip.
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
        await t.pumpAndSettle();
        expect(t.widget<ChoiceChip>(chip).selected, isTrue, reason: lang);
        expect(
          platform.clips.last,
          lessonClips[AssistantLanguage.values.singleWhere(
            (l) => l.label == lang,
          )],
        );
      }
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pumpAndSettle();
      expect(platform.clips, lessonClips.values);
      expect(platform.closed, [1, 2, 3]);
    },
  );
}
