import 'personal_language.dart';
import 'assistant_strings.dart';
import 'assistant_config.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../carbon.dart';
import 'assistant_controller.dart';
import 'assistant_voice.dart';
import 'assistant_settings.dart';

class MetalOrb extends StatelessWidget {
  const MetalOrb(this.icon, {super.key, this.size = 108});
  final IconData icon;
  final double size;
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .07),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: edge),
        boxShadow: glow,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: glow,
          border: Border.all(color: Colors.white38),
          gradient: const RadialGradient(
            center: Alignment(-.4, -.55),
            radius: .95,
            colors: [
              ice,
              Color(0xffa4a5aa),
              Color(0xff46474b),
              Color(0xff1d1e22),
            ],
            stops: [0, .32, .75, 1],
          ),
        ),
        child: Icon(icon, color: coal, size: size * .32),
      ),
    ),
  );
}

class AssistantWelcome extends StatelessWidget {
  const AssistantWelcome(this.controller, this.select, {super.key});
  final AssistantController controller;
  final ValueChanged<String> select;
  static const prompts = [
    (
      Icons.donut_large,
      'Where did my money go?',
      'By category',
      'How much have I spent this month by category?',
    ),
    (
      Icons.savings_outlined,
      'Help me save more',
      'Monthly target',
      'How can I reduce my spending by ₹5,000 a month?',
    ),
    (
      Icons.query_stats,
      'Analyse my spending',
      'Compare months',
      'Compare this month’s spending with last month.',
    ),
    (
      Icons.receipt_long_outlined,
      'What’s due?',
      'Outstanding bills',
      'What bills are outstanding?',
    ),
  ];
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (controller.language != AssistantLanguage.english)
        Text(controller.language.label, style: caption)
      else
        LanguagePicker(controller),
      const SizedBox(height: 24),
      const MetalOrb(Icons.auto_awesome),
      const SizedBox(height: 18),
      Text(
        controller.language != AssistantLanguage.english
            ? controller.language.tr('ask')
            : 'How can I help\nyou save today?',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: ice,
          fontSize: 28,
          height: 1.1,
          fontWeight: FontWeight.w700,
          letterSpacing: -.9,
        ),
      ),
      const SizedBox(height: 28),
      if (controller.language == AssistantLanguage.english)
        const Text('Ask about your finances', style: caption),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, box) {
          final single =
              box.maxWidth < 270 ||
              MediaQuery.textScalerOf(context).scale(14) > 18;
          final tiles = <Widget>[
            for (final (icon, label, detail, prompt)
                in (controller.language == AssistantLanguage.english
                    ? prompts
                    : [
                        for (final entry in [
                          (Icons.account_balance_wallet_outlined, 'budget'),
                          (Icons.savings_outlined, 'save'),
                          (Icons.donut_large, 'spent'),
                          (Icons.receipt_long_outlined, 'bills'),
                        ])
                          (
                            entry.$1,
                            controller.language.tr(entry.$2),
                            controller.language.label,
                            controller.language.tr(entry.$2),
                          ),
                      ]))
              Glass(
                padding: 14,
                onTap: () => select(prompt),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(icon, size: 19),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: ice,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(detail, style: caption),
                  ],
                ),
              ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i += single ? 1 : 2) ...[
                if (i > 0) const SizedBox(height: 10),
                if (single)
                  tiles[i]
                else
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: tiles[i]),
                        const SizedBox(width: 10),
                        Expanded(child: tiles[i + 1]),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          const Icon(Icons.shield_outlined, size: 18, color: silver),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              controller.language.index == 0
                  ? 'Only approved Personal summaries are shared with Sarvam AI.'
                  : controller.language.tr('retention'),
              style: caption,
            ),
          ),
        ],
      ),
    ],
  );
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
        color: ice,
        boxShadow: glow,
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
            color: coal,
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
      const Row(
        children: [
          MetalOrb(Icons.auto_awesome, size: 30),
          SizedBox(width: 8),
          Expanded(child: Text('Kuber AI', style: heading)),
          Text('Sarvam 105B', style: caption),
        ],
      ),
      const SizedBox(height: 10),
      Glass(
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
              MetalOrb(
                voice.speaking == null
                    ? Icons.graphic_eq
                    : Icons.volume_up_outlined,
                size: 158,
              ),
              const SizedBox(height: 24),
              Semantics(
                liveRegion: true,
                child: Text(title, textAlign: TextAlign.center, style: heading),
              ),
              const SizedBox(height: 14),
              if (recording) ...[
                Text(
                  '${voice.chat.detect ? (lang.index == 0 ? 'Auto-detect' : lang.tr('languageVoice')) : voice.chat.language.label} · ${elapsed(voice.seconds)} / 00:25',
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
                                  color: ice,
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
                Glass(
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
                const LinearProgressIndicator(),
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
