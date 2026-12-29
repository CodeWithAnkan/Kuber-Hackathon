import 'ai_theme.dart';
import 'ai_motion.dart';
import 'personal_language.dart';
import 'assistant_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../carbon.dart';
import 'assistant_controller.dart';
import 'sarvam_models.dart';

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
        Text(
          l.index == 0 ? 'Ask about bills, spending or savings' : l.tr('ask'),
          textAlign: TextAlign.center,
          style: aiTitle.copyWith(color: ivory),
        ),
        const SizedBox(height: 10),
        Text(
          l.index == 0
              ? 'Speak or type in English or 10 Indian languages. You review each expense before saving.'
              : l.tr('retention'),
          style: caption.copyWith(height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        SarvamModels(l),
        const SizedBox(height: 22),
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
        color: Color(0xff1d3930),
        border: Border.fromBorderSide(BorderSide(color: Color(0x50679b89))),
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
