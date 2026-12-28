import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:kuberai_mobile/assistant/savings_challenge.dart';
import 'package:kuberai_mobile/assistant/assistant_strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kuberai_mobile/assistant/assistant_config.dart';
import 'package:kuberai_mobile/assistant/assistant_models.dart';
import 'package:kuberai_mobile/assistant/assistant_transport.dart';
import 'package:kuberai_mobile/assistant/savings_companion.dart';
import 'package:kuberai_mobile/assistant/savings_lesson.dart';
import 'package:kuberai_mobile/carbon.dart';

const ticket = {
  'url': 'wss://apps.sarvam.ai/test',
  'version': 1,
  'org_id': 'org',
  'app_id': 'app',
  'workspace_id': 'ws',
  'requestId': 'call',
  'reference_id': 'reference',
};
HttpAssistantTransport transport(
  Future<http.Response> Function(http.Request) send,
) => HttpAssistantTransport(
  AssistantConfig.resolve(enabled: true)!,
  session: () => AssistantSession(
    'synthetic',
    DateTime.now().add(const Duration(hours: 1)),
  ),
  createClient: () => MockClient(send),
);

void main() {
  test(
    'challenge restricts input to a positive paise goal and fixed safe fields',
    () {
      for (final text in [
        '',
        '0',
        '-10',
        '2.333',
        '12\naccount: abc',
        'NaN',
        '1e5',
      ]) {
        expect(SavingsChallenge.parse(text), isNull);
      }
      final sample = SavingsChallenge.parse('500')!;
      // Golden digest of the reviewed UTF-8 export, including its final LF.
      expect(
        sha256.convert(utf8.encode(sample.markdown)).toString(),
        '19d1053f3f64f7847677c249b0bb5b5b89c58a81655eb22621465bc45f6599a9',
      );
      expect(SavingsChallenge.fileName, 'kuber-savings-challenge.md');
      final custom = SavingsChallenge.parse('১২৩.০১')!;
      expect(custom.targetPaise, 12301);
      expect(custom.markdown, contains('₹123.01'));
      expect(custom.markdown, isNot(contains('Synthetic')));
      expect(custom.markdown, isNot(contains('500')));
      for (final text in [SavingsChallenge.prompt, custom.markdown]) {
        for (final term in [
          'income',
          'debt',
          'healthcare',
          'actual',
          'planned',
          'gap',
        ]) {
          expect(text.toLowerCase(), contains(term));
        }
      }
      expect(SavingsChallenge.prompt, contains('review'));
      expect(SavingsChallenge.prompt, contains('Do not update Kuber'));
      expect(custom.markdown, contains('Duration: 7 days'));
      expect(custom.markdown, contains('Leave actuals blank'));
    },
  );
  testWidgets(
    'only the approved preview reaches Android, cancellation does not unlock handoff',
    (t) async {
      const docs = MethodChannel('kuberai/documents');
      final calls = <MethodCall>[];
      final messenger = t.binding.defaultBinaryMessenger;
      String? clipboard;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      messenger.setMockMethodCallHandler(docs, (call) async {
        calls.add(call);
        return calls.length == 1 ? null : 'content://local/test';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(docs, null));
      await t.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: const SavingsChallengeScreen(
            language: AssistantLanguage.english,
          ),
        ),
      );
      Future<void> press(String title) async {
        final finder = find.text(title);
        await t.ensureVisible(finder);
        await t.pumpAndSettle();
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await press('Preview');
      await press('Edit');
      await t.enterText(find.byType(TextField), '1500.09');
      await press('Preview');
      final preview = t
          .widget<Text>(find.textContaining('Schema version'))
          .data!;
      expect(preview, contains('₹1500.09'));
      expect(calls, isEmpty);
      expect(find.text('Copy Cowork prompt'), findsNothing);
      await press('Approve & export');
      expect(find.text('Open Indus Cowork'), findsNothing);
      await press('Approve & export');
      expect(utf8.encode(calls.last.arguments as String), utf8.encode(preview));
      await press('Copy Cowork prompt');
      expect(clipboard, SavingsChallenge.prompt);
      expect(find.text('Copied'), findsOneWidget);
      await press('Open Indus Cowork');
      expect(calls.map((c) => c.method), [
        'saveChallenge',
        'saveChallenge',
        'openCowork',
      ]);
      expect(calls.last.arguments, isNull);
    },
  );
  testWidgets(
    'companion and challenge support 320px, enlarged text and all locales',
    (t) async {
      t.view.physicalSize = const Size(320, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final l in AssistantLanguage.values) {
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(l),
            theme: carbonTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.4)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    for (final title in ['talkKuber', 'makePlan'])
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => title == 'makePlan'
                                ? SavingsChallengeScreen(language: l)
                                : CoachScreen(
                                    language: l,
                                    transport: transport(
                                      (_) => throw StateError(
                                        'unexpected network',
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        child: Text(l.tr(title)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        for (final title in ['talkKuber', 'makePlan']) {
          final f = find.text(l.tr(title));
          await t.ensureVisible(f);
          await t.pumpAndSettle();
          await t.tap(f);
          await t.pumpAndSettle();
          if (title == 'makePlan') {
            final p = find.text(l.tr('previewBrief'));
            await t.ensureVisible(p);
            await t.pumpAndSettle();
            await t.tap(p);
            await t.pumpAndSettle();
            expect(find.text(l.tr('approveExport')), findsOneWidget);
          }
          expect(t.takeException(), isNull);
          await t.pageBack();
          await t.pumpAndSettle();
        }
      }
    },
  );
  testWidgets('all three language choices map to bundled MP4 assets', (
    t,
  ) async {
    expect(lessonClips.keys.map((lang) => lang.code), [
      'en-IN',
      'hi-IN',
      'bn-IN',
    ]);
    for (final entry in lessonClips.entries) {
      expect(entry.value, 'assets/lesson/${entry.key.code}.mp4');
      final data = await rootBundle.load(entry.value);
      expect(
        ascii.decode(data.buffer.asUint8List(data.offsetInBytes + 4, 4)),
        'ftyp',
      );
    }
  });
  const channel = MethodChannel('kuberai/coach');
  test('coach rejects unsafe or malformed bootstrap', () {
    for (final url in [
      'ws://apps.sarvam.ai/x',
      'wss://apps.sarvam.ai.evil/x',
      'wss://x@foo.sarvam.ai/test',
    ]) {
      expect(
        () => CoachTicket.parse({...ticket, 'url': url}),
        throwsA(isA<AssistantFailure>()),
      );
    }
  });
  const failures = {
    'invalid': (400, 'coachInvalid'),
    'auth': (403, 'coachAuth'),
    'quota': (402, 'quota'),
    'ticket': (502, 'coachTicket'),
    'limited': (429, 'busy'),
    'error': (200, 'coachConnect'),
    'microphone': (200, 'coachMic'),
  };
  for (final mode in [
    'deny',
    'failure',
    'active',
    'cancel',
    'background',
    ...failures.keys,
  ]) {
    testWidgets('voice coach $mode', (t) async {
      final calls = <MethodCall>[];
      var requests = 0;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'mute') return call.arguments;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Future<void> emit(String type, [String value = '']) async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(type, value)),
          (_) {},
        );
        await t.pumpAndSettle();
      }

      final pending = Completer<http.Response>();
      await t.pumpWidget(
        MaterialApp(
          theme: carbonTheme(),
          home: CoachScreen(
            language: AssistantLanguage.english,
            permission: () async => mode != 'deny',
            transport: transport((r) async {
              requests++;
              expect(r.body, '{}');
              expect(r.url.path, '/api/v1/coach');
              if (mode == 'cancel') return pending.future;
              return http.Response(
                jsonEncode(ticket),
                mode == 'failure' ? 503 : failures[mode]?.$1 ?? 200,
                headers: {'content-type': 'application/json'},
              );
            }),
          ),
        ),
      );
      expect(requests, 0);
      await t.tap(find.text('Start call'));
      await t.pumpAndSettle();
      expect(requests, mode == 'deny' ? 0 : 1);
      if (mode == 'deny') {
        expect(find.textContaining('to start a call.'), findsOneWidget);
        expect(calls, isEmpty);
      } else if (failures[mode] case final failure?) {
        if (failure.$1 == 200) await emit(mode);
        expect(
          find.text(AssistantLanguage.english.tr(failure.$2)),
          findsWidgets,
        );
        expect(calls.last.method, 'stop');
      } else if (mode == 'failure') {
        expect(find.textContaining('Coach unavailable'), findsOneWidget);
      } else if (mode == 'cancel') {
        await t.tap(find.text('Cancel'));
        pending.complete(http.Response('{}', 200));
        await t.pumpAndSettle();
        expect(calls.map((c) => c.method), ['stop']);
      } else {
        expect(calls.single.method, 'start');
        await emit('active');
        await emit('listening');
        expect(find.text('Listening…'), findsOneWidget);
        await emit('level', '63');
        await t.tap(find.byTooltip('Mute microphone'));
        await t.pumpAndSettle();
        expect(calls.last.arguments, true);
        await t.tap(find.byTooltip('Unmute microphone'));
        await t.pumpAndSettle();
        expect(calls.last.arguments, false);
        await emit('user', 'My goal is ₹1,500.');
        expect(find.text('Thinking…'), findsOneWidget);
        await emit('speaking');
        expect(find.text('Kuber AI speaking'), findsOneWidget);
        await emit('bot', 'What could you change?');
        expect(find.text('What could you change?'), findsOneWidget);
        if (mode == 'background') {
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        } else {
          await t.tap(find.text('End call'));
        }
        await t.pumpAndSettle();
        expect(calls.last.method, 'stop');
        expect(find.text('Call ended'), findsOneWidget);
      }
    });
  }
}
