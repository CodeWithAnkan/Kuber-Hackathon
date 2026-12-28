import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_transport.dart';
import 'assistant_voice.dart';
import 'ai_theme.dart';
import 'ai_motion.dart';
import 'assistant_widgets.dart' show elapsed;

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
  Timer? timer, ticker;
  final level = ValueNotifier<double>(0);
  final transcriptScroll = ScrollController();
  AssistantLanguage? sessionLanguage;
  int seconds = 0;
  String phase = 'activeCall';
  bool muted = false, muting = false;
  bool get active => status == 'activeCall';

  Future<void> toggleMic() async {
    if (!active || muting) return;
    final id = generation;
    setState(() => muting = true);
    try {
      final next = await channel
          .invokeMethod<bool>('mute', !muted)
          .timeout(const Duration(seconds: 3));
      if (generation != id) return;
      if (next == null || next == muted) return finish('error');
      setState(() {
        muted = next;
        muting = false;
        level.value = 0;
      });
    } catch (_) {
      if (generation == id) finish('error');
    }
  }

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
          if (active) return;
          timer?.cancel();
          ticker = Timer.periodic(
            const Duration(seconds: 1),
            (t) => setState(() => seconds = t.tick),
          );
          timer = Timer(const Duration(seconds: 90), () => finish('endedCall'));
          setState(() => status = 'activeCall');
        case 'speaking':
        case 'listening':
          if (active)
            setState(() {
              phase = call.method == 'speaking' ? 'playing' : 'hearing';
              level.value = 0;
            });
        case 'level':
          if (!active || muted && phase != 'playing') return;
          final value = int.tryParse(call.arguments.toString());
          if (value != null && value >= 0 && value <= 100)
            level.value = value / 100;
        case 'ended':
          finish(active ? 'endedCall' : 'coachConnect');
        case 'permission':
          finish('coachPermission');
        case 'microphone':
          finish('coachMic');
        case 'error':
          finish('coachConnect');
        case 'bot':
        case 'user':
          final value = call.arguments;
          if (value is! String || value.length > 1200 || value.trim().isEmpty)
            return;
          setState(() {
            if (call.method == 'user' && phase != 'playing') phase = 'wait';
            if (call.method == 'bot' && phase == 'wait') phase = 'activeCall';
            if (lines.length >= 40) lines.removeAt(0);
            lines.add((role: call.method, text: value));
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && transcriptScroll.hasClients)
              transcriptScroll.jumpTo(
                transcriptScroll.position.maxScrollExtent,
              );
          });
      }
    });
  }

  Future<void> start() async {
    if (busy) return;
    final id = ++generation;
    setState(() {
      status = 'working';
      sessionLanguage = spoken;
      lines.clear();
      phase = 'activeCall';
      level.value = 0;
      seconds = 0;
      muted = false;
      muting = false;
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
          FailureCode.authRequired || FailureCode.forbidden => 'coachAuth',
          FailureCode.validation || FailureCode.tooLarge => 'coachInvalid',
          FailureCode.rateLimited => 'busy',
          FailureCode.quotaExhausted => 'quota',
          FailureCode.timeout => 'timeout',
          FailureCode.upstreamBadResponse => 'coachTicket',
          FailureCode.unavailable => 'noCoach',
          _ => 'error',
        });
    } catch (_) {
      if (generation == id)
        finish(status == 'working' ? 'coachMic' : 'coachConnect');
    }
  }

  void stopSession() {
    ticker?.cancel();
    generation++;
    timer?.cancel();
    if (running) {
      widget.transport.cancel();
      unawaited(channel.invokeMethod<void>('stop').catchError((Object _) {}));
    }
  }

  void finish(String? outcome) {
    stopSession();
    if (transcriptScroll.hasClients) transcriptScroll.jumpTo(0);
    setState(() => status = outcome);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (busy &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached))
      finish(active ? 'endedCall' : null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    channel.setMethodCallHandler(null);
    stopSession();
    level.dispose();
    transcriptScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    final ended = status == 'endedCall';
    final error = status != null && !ended && !busy;
    final service = AiService.coach;
    final label = active
        ? (muted && phase == 'hearing' ? 'activeCall' : phase)
        : status ?? 'readyAi';
    return AiScaffold(
      service,
      l,
      actions: [if (active || ended) AiBadge(l.digits(elapsed(seconds)))],
      body: SingleChildScrollView(
        key: ValueKey((active, ended)),
        padding: aiInset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ended)
              Reveal(
                AiCard(
                  tint: service.end,
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: service.accent,
                        size: 40,
                      ),
                      aiGap,
                      Text(l.tr('endedCall'), style: aiTitle),
                      Text(sessionLanguage!.label, style: caption),
                    ],
                  ),
                ),
              )
            else ...[
              if (active)
                Center(child: AiBadge(spoken.label, color: service.end)),
              const SizedBox(height: 20),
              ValueListenableBuilder<double>(
                valueListenable: level,
                builder: (_, v, _) => TweenAnimationBuilder<double>(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 105),
                  tween: Tween(end: v),
                  builder: (_, n, _) => AiOrb(
                    size: active
                        ? (MediaQuery.sizeOf(context).height * .32).clamp(
                            130,
                            256,
                          )
                        : 246,
                    level: n,
                    still: error,
                    icon: error
                        ? Icons.wifi_off
                        : muted && phase != 'playing'
                        ? Icons.mic_off
                        : phase == 'wait'
                        ? Icons.more_horiz
                        : null,
                  ),
                ),
              ),
            ],
            if (!ended && !error)
              Semantics(
                liveRegion: true,
                child: Text(
                  l.tr(label),
                  textAlign: TextAlign.center,
                  style: heading.copyWith(color: service.accent),
                ),
              ),
            if (error) AiNotice(l.tr(status!), error: true),
            aiGap,
            if (!busy) ...[
              Text(
                l.tr('coachHint'),
                style: aiLabel,
                textAlign: TextAlign.center,
              ),
              aiGap,
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                children: [
                  for (final lang in [
                    AssistantLanguage.english,
                    AssistantLanguage.hindi,
                  ])
                    ChoiceChip(
                      label: Text(lang.label),
                      selected: spoken == lang,
                      onSelected: (_) => setState(() => spoken = lang),
                    ),
                ],
              ),
              aiGap,
            ],
            if (!active) AiNotice(l.tr('callConsent')),
            if (!busy) ...[
              aiGap,
              Text('${l.tr('footer')} ${l.tr('retained')}', style: caption),
            ],
            if (lines.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: active
                      ? MediaQuery.sizeOf(context).height * .22
                      : double.infinity,
                ),
                child: SingleChildScrollView(
                  controller: transcriptScroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, line) in lines.indexed)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Reveal(
                            key: ValueKey((i, line)),
                            AiCard(
                              tint: line.role == 'user' ? null : service.end,
                              padding: 14,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.role == 'user' ? l.tr('you') : 'Kuber',
                                    style: caption.copyWith(
                                      color: service.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(line.text),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      bottom: Row(
        children: [
          if (active) ...[
            IconButton.filledTonal(
              tooltip: l.tr(muted ? 'unmuteMic' : 'muteMic'),
              onPressed: muting ? null : toggleMic,
              icon: Icon(muted ? Icons.mic_off : Icons.mic_none),
              style: IconButton.styleFrom(minimumSize: const Size.square(50)),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: AiAction(
              l.tr(busy ? (active ? 'endCall' : 'cancel') : 'startCall'),
              busy ? () => finish(active ? 'endedCall' : null) : start,
              icon: busy ? Icons.call_end : Icons.mic_none,
            ),
          ),
        ],
      ),
    );
  }
}
