import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_transport.dart';
import 'assistant_voice.dart';
import 'savings_lesson.dart';
import 'savings_challenge.dart';

class SavingsCompanion extends StatelessWidget {
  const SavingsCompanion({
    super.key,
    required this.language,
    required this.transport,
  });
  final AssistantLanguage language;
  final AssistantTransport transport;

  @override
  Widget build(BuildContext context) {
    final l = language;
    Widget card(IconData icon, String title, String detail, Widget page) =>
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Glass(
            padding: 0,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                FocusScope.of(context).unfocus();
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => page));
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.tr(title),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(detail, style: caption),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: silver),
                  ],
                ),
              ),
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 40),
        Text(l.tr('companion'), style: heading),
        Text(l.tr('smallSteps'), style: caption),
        card(
          Icons.ondemand_video,
          'learnKuber',
          "${l.tr('lessonHint')}\nEnglish · हिन्दी · বাংলা",
          SavingsLesson(language: l),
        ),
        card(
          Icons.headset_mic_outlined,
          'talkKuber',
          l.tr('coachHint'),
          CoachScreen(language: l, transport: transport),
        ),
        card(
          Icons.calendar_month_outlined,
          'makePlan',
          l.tr('planHint'),
          SavingsChallengeScreen(language: l),
        ),
      ],
    );
  }
}

Future<bool> _permission() async {
  final session = DeviceVoiceSession();
  try {
    return await session.permission();
  } finally {
    await session.close();
  }
}

class CoachScreen extends StatefulWidget {
  const CoachScreen({
    super.key,
    required this.language,
    required this.transport,
    this.permission = _permission,
  });
  final AssistantLanguage language;
  final AssistantTransport transport;
  final Future<bool> Function() permission;
  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> with WidgetsBindingObserver {
  static const channel = MethodChannel('kuberai/coach');
  late var spoken = widget.language == AssistantLanguage.hindi
      ? AssistantLanguage.hindi
      : AssistantLanguage.english;
  final lines = <({String role, String text})>[];
  Timer? timer;
  int generation = 0;
  String? status;
  bool get running => status == 'connecting' || status == 'activeCall';
  bool get busy => running || status == 'working';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    channel.setMethodCallHandler((call) async {
      if (!mounted || !running) return;
      switch (call.method) {
        case 'active':
          timer?.cancel();
          timer = Timer(const Duration(seconds: 90), () => finish('endedCall'));
          setState(() => status = 'activeCall');
        case 'ended':
          finish('endedCall');
        case 'permission':
          finish('coachPermission');
        case 'error':
          finish(call.method);
        case 'bot':
        case 'user':
          final value = call.arguments;
          if (value is! String || value.length > 1200 || value.trim().isEmpty)
            return;
          setState(() {
            if (lines.length >= 40) lines.removeAt(0);
            lines.add((role: call.method, text: value));
          });
      }
    });
  }

  Future<void> start() async {
    if (busy) return;
    final id = ++generation;
    setState(() {
      status = 'working';
      lines.clear();
    });
    try {
      final allowed = await widget.permission();
      if (generation != id) return;
      if (!allowed) return finish('coachPermission');
      setState(() => status = 'connecting');
      timer = Timer(const Duration(seconds: 22), () => finish('timeout'));
      final ticket = await widget.transport.coach();
      if (generation != id) return;
      await channel.invokeMethod<void>('start', {
        ...ticket.fields,
        'language': spoken == AssistantLanguage.hindi ? 'Hindi' : 'English',
      });
    } on AssistantFailure catch (e) {
      if (generation == id)
        finish(switch (e.code) {
          FailureCode.quotaExhausted || FailureCode.rateLimited => 'quota',
          FailureCode.unavailable => 'noCoach',
          _ => 'error',
        });
    } catch (_) {
      if (generation == id) finish('error');
    }
  }

  void finish(String outcome) {
    generation++;
    timer?.cancel();
    if (running) {
      widget.transport.cancel();
      unawaited(channel.invokeMethod<void>('stop').catchError((Object _) {}));
    }
    setState(() => status = outcome);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (busy &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached))
      finish('endedCall');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    channel.setMethodCallHandler(null);
    generation++;
    timer?.cancel();
    if (running) {
      widget.transport.cancel();
      unawaited(channel.invokeMethod<void>('stop').catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    return Scaffold(
      appBar: AppBar(title: Text(l.tr('talkKuber'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text('Kuber Savings Coach', style: heading),
            Text(l.tr('callConsent')),
            Text('${l.tr('footer')} ${l.tr('retained')}', style: caption),
            Wrap(
              spacing: 10,
              children: [
                for (final lang in [
                  AssistantLanguage.english,
                  AssistantLanguage.hindi,
                ])
                  ChoiceChip(
                    label: Text(lang.label),
                    selected: spoken == lang,
                    onSelected: busy
                        ? null
                        : (_) => setState(() => spoken = lang),
                  ),
              ],
            ),
            if (status != null)
              Semantics(liveRegion: true, child: Text(l.tr(status!))),
            if (!busy)
              FilledButton.icon(
                onPressed: start,
                icon: const Icon(Icons.call),
                label: Text(l.tr('startCall')),
              ),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Glass(
                  padding: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.role == 'user' ? l.tr('you') : 'Kuber',
                        style: caption,
                      ),
                      Text(line.text),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: !busy
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: () => finish('endedCall'),
                  icon: const Icon(Icons.call_end),
                  label: Text(
                    l.tr(status == 'activeCall' ? 'endCall' : 'cancel'),
                  ),
                ),
              ),
            ),
    );
  }
}
