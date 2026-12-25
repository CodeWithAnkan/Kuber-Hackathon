import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_controller.dart';
import 'assistant_settings.dart';

Future<void> openAssistant(
  BuildContext context,
  AssistantConfig config, {
  bool settings = false,
}) async {
  final route = MaterialPageRoute<void>(
    allowSnapshotting: false,
    builder: (_) => AssistantScreen(config: config, settings: settings),
  );
  await Navigator.of(context).push(route);
  await route.completed;
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.config,
    this.settings = false,
    this.create,
  });
  final AssistantConfig config;
  final bool settings;
  final AssistantController Function()? create;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  late final AssistantController c;
  final draft = TextEditingController();
  late bool settings;
  String? reviewed;

  @override
  void initState() {
    super.initState();
    settings = widget.settings;
    c = widget.create?.call() ?? AssistantController(widget.config);
    c.addListener(_changed);
    c.load();
  }

  void _changed() {
    if (c.stage == AssistantStage.disabled) {
      settings = false;
      draft.clear();
      reviewed = null;
    }
    setState(() {});
  }

  @override
  void dispose() {
    draft.dispose();
    c.removeListener(_changed);
    c.dispose();
    super.dispose();
  }

  void _clear() {
    draft.clear();
    reviewed = null;
    c.clear();
  }

  void _review() {
    FocusScope.of(context).unfocus();
    final safe = previewText(draft.text);
    if (safe.trim().isEmpty) return;
    setState(() => reviewed = safe);
  }

  Future<void> _send() async {
    final text = reviewed;
    if (text == null || c.stage != AssistantStage.ready) return;
    await c.send(text);
    if (mounted && reviewed == text && c.notice == null) {
      setState(() {
        reviewed = null;
        draft.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sending = c.stage == AssistantStage.sending;
    final changing = c.stage == AssistantStage.changing;
    return PopScope(
      canPop: !changing,
      child: Scaffold(
        appBar: AppBar(
          title: Text(settings ? 'Kuber AI settings' : 'Kuber AI'),
          actions: [
            if (c.active)
              IconButton(
                tooltip: 'Clear chat',
                onPressed: _clear,
                icon: const Icon(Icons.delete_outline),
              ),
            if (c.active)
              IconButton(
                tooltip: settings ? 'Back to chat' : 'AI settings',
                onPressed: sending
                    ? null
                    : () => setState(() => settings = !settings),
                icon: Icon(settings ? Icons.chat_bubble_outline : Icons.tune),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (c.notice case final notice?)
                      Semantics(
                        liveRegion: true,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Text(
                            notice,
                            style: const TextStyle(color: ice),
                          ),
                        ),
                      ),
                    if (changing || c.stage == AssistantStage.loading)
                      const LinearProgressIndicator()
                    else if (c.stage == AssistantStage.unavailable)
                      OutlinedButton(
                        onPressed: c.load,
                        child: const Text('Retry secure storage'),
                      )
                    else if (c.stage == AssistantStage.disabled)
                      AssistantAccess(c)
                    else if (settings && c.active) ...[
                      AssistantSettings(c),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => setState(() => settings = false),
                        child: const Text('Open chat'),
                      ),
                    ] else if (!c.active) ...[
                      AssistantAccess(c),
                      TextButton(
                        onPressed: c.disable,
                        child: const Text('Disable Kuber AI'),
                      ),
                    ] else
                      ..._chat(sending),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _chat(bool sending) => [
    Row(
      children: [
        const Expanded(child: Text('PERSONAL  /  TEXT', style: caption)),
        Flexible(child: Text(c.language.label, textAlign: TextAlign.end)),
      ],
    ),
    const SizedBox(height: 14),
    if (c.question == null && reviewed == null) ...[
      const Text('What would you like to plan?', style: heading),
      const SizedBox(height: 8),
      const Text(
        'Ask about everyday spending. Each question starts fresh. Your ledger stays on this device.',
        style: caption,
      ),
      const SizedBox(height: 12),
      for (final prompt in const [
        'How can I reduce impulse spending?',
        'Help me build a weekly budget',
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Glass(
            padding: 14,
            onTap: () => setState(() {
              draft.text = prompt;
              reviewed = null;
            }),
            child: Row(
              children: [
                Expanded(child: Text(prompt)),
                const Icon(Icons.north_west, size: 18, color: silver),
              ],
            ),
          ),
        ),
    ],
    if (c.question case final value?) _bubble('You', value),
    if (c.answer case final value?) ...[
      _bubble('Kuber AI', value),
      const Text(
        'Check AI suggestions before acting. Nothing has been saved.',
        style: caption,
      ),
    ],
    const SizedBox(height: 16),
    if (sending) ...[
      const LinearProgressIndicator(semanticsLabel: 'Waiting for Kuber AI'),
      TextButton(onPressed: c.cancel, child: const Text('Cancel request')),
    ] else if (reviewed case final text?) ...[
      _bubble('Text to share with Sarvam AI', text),
      const Text(
        'Check for names, contact details and account numbers. Automatic masking can miss details.',
        style: caption,
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _send,
        icon: const Icon(Icons.arrow_upward),
        label: const Text('Send'),
      ),
      TextButton(
        onPressed: () => setState(() => reviewed = null),
        child: const Text('Edit message'),
      ),
    ] else ...[
      TextField(
        controller: draft,
        autocorrect: false,
        enableSuggestions: false,
        minLines: 1,
        maxLines: 5,
        maxLength: 2000,
        enableIMEPersonalizedLearning: false,
        decoration: const InputDecoration(
          labelText: 'Ask Kuber AI',
          hintText: 'Type your question',
        ),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _review,
        icon: const Icon(Icons.visibility_outlined),
        label: const Text('Review message'),
      ),
      if (c.question != null)
        TextButton(onPressed: _clear, child: const Text('New question')),
    ],
  ];

  Widget _bubble(String label, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Glass(
      bright: label == 'Kuber AI',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: caption),
          const SizedBox(height: 6),
          SelectableText(
            body,
            style: const TextStyle(color: ice, height: 1.45),
          ),
        ],
      ),
    ),
  );
}
