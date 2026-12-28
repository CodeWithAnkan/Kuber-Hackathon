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
  const SavingsChallengeScreen({super.key, required this.language});
  final AssistantLanguage language;
  @override
  State<SavingsChallengeScreen> createState() => _SavingsChallengeScreenState();
}

class _SavingsChallengeScreenState extends State<SavingsChallengeScreen> {
  static const channel = MethodChannel('kuberai/documents');
  final goal = TextEditingController(text: '500');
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
    return Scaffold(
      appBar: AppBar(title: Text(l.tr('makePlan'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.tr('planHint'), style: heading),
              const SizedBox(height: 8),
              Text(l.tr('sampleGoal')),
              const SizedBox(height: 18),
              if (content == null) ...[
                TextField(
                  controller: goal,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l.tr('goalTotal'),
                    prefixText: '₹ ',
                    errorMaxLines: 4,
                    errorText: invalid ? l.tr('positive') : null,
                  ),
                  onChanged: (_) => setState(() => invalid = false),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    final challenge = SavingsChallenge.parse(goal.text);
                    setState(() {
                      invalid = challenge == null;
                      preview = challenge?.markdown;
                    });
                  },
                  child: Text(l.tr('previewBrief')),
                ),
              ] else ...[
                Text(l.tr('previewBrief'), style: caption),
                const Text(SavingsChallenge.fileName),
                const SizedBox(height: 8),
                Glass(padding: 14, child: Text(content)),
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
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => perform(() async {
                            final uri = await channel.invokeMethod<String>(
                              'saveChallenge',
                              content,
                            );
                            saved = uri != null;
                            return saved ? 'ready' : null;
                          }),
                    child: Text(l.tr('approveExport')),
                  ),
                if (busy)
                  LinearProgressIndicator(semanticsLabel: l.tr('working')),
                if (notice != null)
                  Semantics(liveRegion: true, child: Text(l.tr(notice!))),
                if (saved) ...[
                  Text(l.tr('attachBrief')),
                  Text(l.tr('retained'), style: caption),
                  const SizedBox(height: 12),
                  const Text(SavingsChallenge.prompt, style: caption),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => perform(() async {
                            await Clipboard.setData(
                              const ClipboardData(
                                text: SavingsChallenge.prompt,
                              ),
                            );
                            return 'copied';
                          }),
                    icon: const Icon(Icons.copy),
                    label: Text(l.tr('copyCowork')),
                  ),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => perform(() async {
                            await channel.invokeMethod<void>('openCowork');
                            return null;
                          }),
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l.tr('openCowork')),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
