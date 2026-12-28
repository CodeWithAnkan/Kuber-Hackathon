import 'ai_theme.dart';
import 'ai_motion.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart' show money, parsePaise;
import 'assistant_config.dart';
import 'assistant_strings.dart';

final class SavingsChallenge {
  const SavingsChallenge._(this.targetPaise);
  final int targetPaise;
  static SavingsChallenge? parse(String text) {
    final paise = parsePaise(asciiDigits(text));
    return paise == null ? null : SavingsChallenge._(paise);
  }

  String get markdown {
    final amount = money(targetPaise).replaceFirst(RegExp(r'\.00$'), '');
    final classification = targetPaise == 50000
        ? 'Synthetic demo data'
        : 'User-selected goal only';
    return '''# Kuber Savings Challenge Brief
Schema version: 1
Data classification: $classification

Savings goal: $amount
Duration: 7 days
Preferred approach: Small optional changes to discretionary spending
Protected essentials: Food, housing, healthcare, education, transport and debt obligations

Suggest one optional action per day. Never reduce essentials or miss debt payments.
Do not invent income, transactions, balances or savings. A target is not money already saved.
Return an editable tracker with Day, Suggested action, Planned amount, Actual amount saved, Completed and Notes.
Leave actuals blank. Show total actual savings and remaining gap to target.
''';
  }

  static const prompt =
      'Use the attached Kuber Savings Challenge Brief to create an editable seven-day spreadsheet. Suggest one optional action per day. Protect food, housing, healthcare, education, transport and debt payments. Never invent income, transactions, balances or savings. Keep planned amounts separate from blank actuals. Include completion checkboxes, notes, total actual savings and the remaining gap. Check the formulas and return the file for review. Do not update Kuber.';
  static const fileName = 'kuber-savings-challenge.md';
}

class SavingsChallengeScreen extends StatefulWidget {
  const SavingsChallengeScreen({
    super.key,
    required this.language,
    this.suggestedGoal,
  });
  final int? suggestedGoal;
  final AssistantLanguage language;
  @override
  State<SavingsChallengeScreen> createState() => _SavingsChallengeScreenState();
}

class _SavingsChallengeScreenState extends State<SavingsChallengeScreen> {
  static const channel = MethodChannel('kuberai/documents');
  late final goal = TextEditingController(
    text: widget.language.digits(widget.suggestedGoal == null ? '500' : ''),
  );
  static const choices = ['packLunch', 'delayBuy', 'skipFee'];
  final actions = <String>{};
  void previewChallenge() {
    FocusScope.of(context).unfocus();
    final challenge = SavingsChallenge.parse(goal.text);
    setState(() {
      invalid = challenge == null;
      if (challenge == null) return;
      // Structured edits keep the export free of merchant notes and arbitrary instructions.
      final preferences = actions.map(AssistantLanguage.english.tr).join('; ');
      preview = actions.isEmpty
          ? challenge.markdown
          : challenge.markdown.replaceFirst(
              'Small optional changes to discretionary spending',
              preferences,
            );
    });
  }

  String? preview, notice;
  bool invalid = false, busy = false, saved = false;

  @override
  void dispose() {
    goal.dispose();
    super.dispose();
  }

  Future<void> perform(Future<String?> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      notice = await action();
    } catch (_) {
      notice = 'error';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    final content = preview;
    final c = AiService.planner.accent;
    return AiScaffold(
      AiService.planner,
      l,
      busy: busy,
      bottom: content == null
          ? AiAction(
              l.tr('previewBrief'),
              previewChallenge,
              icon: Icons.description_outlined,
            )
          : null,
      body: SingleChildScrollView(
        key: ValueKey(content != null),
        padding: aiInset,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (content == null) ...[
              Reveal(
                AiCard(
                  tint: c,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l.tr('planHint'),
                              style: aiLabel.copyWith(color: c),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.savings_outlined, color: c, size: 30),
                        ],
                      ),
                      aiGap,
                      TextField(
                        controller: goal,
                        style: aiTitle,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          hintText: l.tr('value'),
                          prefixText: '₹ ',
                          errorMaxLines: 6,
                          errorText: invalid ? l.tr('positive') : null,
                        ),
                        onChanged: (_) => setState(() => invalid = false),
                      ),
                      const SizedBox(height: 10),
                      Text(l.tr('sampleGoal'), style: caption),
                      if (widget.suggestedGoal case final n?) ...[
                        aiGap,
                        Text(l.tr('goalTotal'), style: caption),
                        Wrap(
                          children: [
                            ActionChip(
                              label: Text(l.amount(n)),
                              avatar: const Icon(Icons.add, size: 16),
                              onPressed: () => setState(() {
                                goal.text = l.digits(
                                  '${n ~/ 100}.${(n % 100).toString().padLeft(2, '0')}',
                                );
                                invalid = false;
                              }),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              aiGap,
              Reveal(
                order: 1,
                AiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.tr('optional'), style: aiLabel),
                      const SizedBox(height: 6),
                      for (final action in choices)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(l.tr(action)),
                          value: actions.contains(action),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              actions.add(action);
                            } else {
                              actions.remove(action);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              aiGap,
              Reveal(
                order: 2,
                AiCard(
                  tint: c,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.shield_outlined, size: 19, color: c),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(l.tr('protectedCosts'), style: aiLabel),
                          ),
                        ],
                      ),
                      aiGap,
                      Wrap(
                        spacing: 7,
                        runSpacing: 8,
                        children: [
                          for (final key in [
                            'groceries',
                            'housing',
                            'health',
                            'education',
                            'transport',
                            'loan',
                          ])
                            AiBadge(l.tr(key)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              Reveal(
                AiCard(
                  tint: c,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.description_outlined, color: c),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              SavingsChallenge.fileName,
                              style: aiLabel,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 26),
                      Text(content, style: const TextStyle(height: 1.48)),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        preview = null;
                        saved = false;
                        notice = null;
                      }),
                child: Text(l.tr('edit')),
              ),
              if (!saved)
                AiAction(
                  l.tr('approveExport'),
                  busy
                      ? null
                      : () => perform(() async {
                          final uri = await channel.invokeMethod<String>(
                            'saveChallenge',
                            content,
                          );
                          saved = uri != null;
                          return saved ? 'ready' : null;
                        }),
                  icon: Icons.download_outlined,
                ),
              if (notice != null)
                Semantics(
                  liveRegion: true,
                  child: Center(
                    child: AiBadge(
                      l.tr(notice!),
                      color: notice == 'error' ? Colors.orange : null,
                    ),
                  ),
                ),
              if (saved) ...[
                aiGap,
                Reveal(AiNotice('${l.tr('attachBrief')} ${l.tr('checkWorkbook')} ${l.tr('retained')}')),
                aiGap,
                const AiCard(
                  child: Text(SavingsChallenge.prompt, style: caption),
                ),
                aiGap,
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => perform(() async {
                          await Clipboard.setData(
                            const ClipboardData(text: SavingsChallenge.prompt),
                          );
                          return 'copied';
                        }),
                  icon: const Icon(Icons.copy),
                  label: Text(l.tr('copyCowork')),
                ),
                aiGap,
                AiAction(
                  l.tr('openCowork'),
                  busy
                      ? null
                      : () => perform(() async {
                          await channel.invokeMethod<void>('openCowork');
                          return null;
                        }),
                  icon: Icons.open_in_new,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
