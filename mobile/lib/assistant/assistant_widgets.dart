import 'ai_theme.dart';
import 'ai_motion.dart';
import 'personal_language.dart';
import 'assistant_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../carbon.dart';
import 'assistant_controller.dart';
import 'assistant_voice.dart';

class AssistantWelcome extends StatelessWidget {
  const AssistantWelcome(this.controller, this.select, {super.key});
  final AssistantController controller;
  final ValueChanged<String> select;
  @override
  Widget build(BuildContext context) {
    final l = controller.language;
    final prompts = [
      (
        Icons.savings_outlined,
        l.index == 0 ? 'How can I save ₹5,000 this month?' : l.tr('savingsQ'),
      ),
      (Icons.receipt_long_outlined, l.tr('billsQ')),
      (Icons.account_balance_wallet_outlined, l.tr('budgetQ')),
      (
        Icons.donut_large,
        l.index == 0 ? 'Where did my money go by category?' : l.tr('categoryQ'),
      ),
      (Icons.query_stats, l.tr('compareQ')),
    ];
    final accent = AiService.assistant.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 34),
        Center(
          child: AiCard(
            tint: accent,
            padding: 17,
            child: const SizedBox(width: 40, child: AiWave(height: 27)),
          ),
        ),
        aiGap,
        Center(child: AiBadge(l.tr('readyAi'))),
        aiGap,
        Text(
          l.index == 0
              ? 'Ask about your spending, bills or savings'
              : l.tr('ask'),
          textAlign: TextAlign.center,
          style: aiTitle,
        ),
        const SizedBox(height: 10),
        Text(
          l.index == 0
              ? 'Speak or type in English or 10 Indian languages. You review each expense before saving.'
              : l.tr('retention'),
          style: caption.copyWith(height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Text(
          l.index == 0 ? 'SUGGESTED PROMPTS' : l.tr('ask'),
          style: caption.copyWith(
            fontSize: 12,
            letterSpacing: .5,
            fontWeight: FontWeight.w600,
          ),
        ),
        for (final (i, p) in prompts.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Reveal(
              order: i,
              AiCard(
                padding: 13,
                onTap: () => select(p.$2),
                child: Row(
                  children: [
                    AiCard(
                      padding: 8,
                      radius: 11,
                      tint: accent,
                      child: Icon(p.$1, size: 18, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(p.$2, style: aiLabel.copyWith(fontSize: 14)),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward, color: silver, size: 18),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class UserBubble extends StatelessWidget {
  const UserBubble(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Container(
      margin: const EdgeInsets.only(left: 36, top: 10, bottom: 18),
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff1d2b47), Color(0xff25223e)],
        ),
        border: Border.fromBorderSide(BorderSide(color: Color(0x504f8eff))),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(4),
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Semantics(
        label: context.personal.index == 0 ? 'You' : context.personal.tr('you'),
        child: SelectableText(
          text,
          style: const TextStyle(
            color: ice,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      ),
    ),
  );
}

class ReplyCard extends StatelessWidget {
  const ReplyCard(
    this.text, {
    super.key,
    this.listenLabel = 'Listen',
    required this.listen,
    required this.reuse,
    required this.cards,
  });
  final String text;
  final List<Widget> cards;
  final String listenLabel;
  final VoidCallback? listen, reuse;

  // Render emphasis and lists as text only. Never open model-generated links.
  TextSpan _reply() {
    final cleaned = text
        .replaceAll(RegExp(r'^\s*[-*] ', multiLine: true), '• ')
        .replaceAllMapped(
          RegExp(r'^#{1,4} (.+)$', multiLine: true),
          (m) => '**${m[1]}**',
        );
    final parts = cleaned.split('**');
    return TextSpan(
      style: const TextStyle(color: ice, fontSize: 15, height: 1.55),
      children: [
        for (final (i, part) in parts.indexed)
          TextSpan(
            text: part,
            style: i.isOdd
                ? const TextStyle(fontWeight: FontWeight.bold)
                : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          AiCard(
            padding: 8,
            radius: 10,
            tint: AiService.assistant.accent,
            child: Icon(
              Icons.graphic_eq,
              color: AiService.assistant.accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AiService.assistant.title(context.personal),
              style: aiLabel,
            ),
          ),
          const SizedBox(width: 6),
          const AiBadge('105B'),
        ],
      ),
      const SizedBox(height: 10),
      AiCard(
        padding: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectableText.rich(_reply()),
            for (final card in cards) ...[const SizedBox(height: 14), card],
            const Divider(height: 24, color: edge),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: listen,
                  icon: const Icon(Icons.volume_up_outlined),
                  label: Text(listenLabel),
                ),
                IconButton(
                  tooltip: context.personal.index == 0
                      ? 'Copy reply'
                      : MaterialLocalizations.of(context).copyButtonLabel,
                  icon: const Icon(Icons.copy_outlined, size: 19),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: text));
                    if (context.mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            context.personal.index == 0
                                ? 'Reply copied'
                                : context.personal.tr('copied'),
                          ),
                        ),
                      );
                  },
                ),
                if (reuse != null)
                  IconButton(
                    tooltip: context.personal.index == 0
                        ? 'Review question again'
                        : context.personal.tr('reviewLabel'),
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: reuse,
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 22),
    ],
  );
}

String elapsed(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

class VoicePanel extends StatelessWidget {
  const VoicePanel(this.voice, {super.key});
  final AssistantVoice voice;
  @override
  Widget build(BuildContext context) {
    final stage = voice.stage;
    final recording = stage == VoiceStage.recording;
    final playing = stage == VoiceStage.playing || stage == VoiceStage.paused;
    final lang = voice.chat.language;
    final title = lang.index != 0
        ? lang.tr(switch (stage) {
            VoiceStage.recording => 'hearing',
            VoiceStage.transcribing => 'transcribe',
            VoiceStage.synthesizing => 'audio',
            VoiceStage.playing => 'playing',
            VoiceStage.paused => 'pause',
            _ => 'wait',
          })
        : switch (stage) {
            VoiceStage.permission => 'Checking microphone…',
            VoiceStage.recording => 'Listening…',
            VoiceStage.transcribing => 'Transcribing speech…',
            VoiceStage.synthesizing => 'Preparing audio…',
            VoiceStage.playing => 'Kuber AI speaking',
            VoiceStage.paused => 'Playback paused',
            _ => 'Finishing…',
          };
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 32),
            children: [
              Text(
                voice.speaking == null
                    ? 'Saaras v4'
                    : 'Bulbul v4 Flash · ${(voice.playbackLanguage ?? voice.chat.language).label}',
                style: caption,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 44),
              AiOrb(
                size: 194,
                still: stage == VoiceStage.paused,
                icon: stage == VoiceStage.paused ? Icons.pause : null,
              ),
              const SizedBox(height: 24),
              Semantics(
                liveRegion: true,
                child: Text(title, textAlign: TextAlign.center, style: heading),
              ),
              const SizedBox(height: 14),
              if (recording) ...[
                Text(
                  lang.digits(
                    '${voice.chat.detect ? (lang.index == 0 ? 'Auto-detect' : lang.tr('languageVoice')) : voice.chat.language.label} · ${elapsed(voice.seconds)} / 00:25',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (!MediaQuery.disableAnimationsOf(context))
                  StreamBuilder<double>(
                    stream: voice.levels,
                    builder: (context, snapshot) {
                      final level = snapshot.data ?? 0;
                      return SizedBox(
                        height: 54,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final weight in const [
                              .18,
                              .45,
                              .32,
                              .76,
                              .94,
                              .55,
                              1,
                              .83,
                              .47,
                              .74,
                              .45,
                              .3,
                              .16,
                            ])
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 110),
                                width: 4,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                height: 4 + weight * level * 48,
                                decoration: BoxDecoration(
                                  color: AiService.assistant.accent,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: voice.seconds / 25,
                  backgroundColor: edge,
                ),
                const SizedBox(height: 22),
                Text(
                  lang.index == 0
                      ? 'Stop to transcribe, then review and edit before sending.'
                      : lang.tr('review'),
                  style: caption,
                  textAlign: TextAlign.center,
                ),
              ] else if (playing) ...[
                AiCard(
                  child: Text(
                    voice.speaking!,
                    style: const TextStyle(height: 1.5),
                  ),
                ),
                const SizedBox(height: 16),
                StreamBuilder<Duration>(
                  stream: voice.positions,
                  builder: (context, snapshot) {
                    final at = snapshot.data ?? Duration.zero;
                    return Column(
                      children: [
                        LinearProgressIndicator(
                          value: voice.duration.inMilliseconds == 0
                              ? null
                              : (at.inMilliseconds /
                                        voice.duration.inMilliseconds)
                                    .clamp(0, 1),
                          backgroundColor: edge,
                        ),
                        Text(
                          lang.digits(
                            '${elapsed(at.inSeconds)} / ${elapsed(voice.duration.inSeconds)}',
                          ),
                          style: caption,
                        ),
                      ],
                    );
                  },
                ),
              ] else
                const AiWave(),
            ],
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 18),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              if (recording)
                FilledButton.icon(
                  onPressed: voice.transcribe,
                  icon: const Icon(Icons.stop),
                  label: Text(voice.chat.language.tr('stop')),
                ),
              if (playing)
                FilledButton.icon(
                  onPressed: voice.togglePause,
                  icon: Icon(
                    stage == VoiceStage.paused ? Icons.play_arrow : Icons.pause,
                  ),
                  label: Text(
                    voice.chat.language.tr(
                      stage == VoiceStage.paused ? 'resume' : 'pause',
                    ),
                  ),
                ),
              if (stage != VoiceStage.stopping)
                OutlinedButton(
                  onPressed: voice.cancel,
                  child: Text(
                    voice.chat.language.tr(playing ? 'stop' : 'cancel'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
