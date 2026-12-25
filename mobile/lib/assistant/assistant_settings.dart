import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_controller.dart';

class AssistantSettings extends StatelessWidget {
  const AssistantSettings(this.controller, {super.key});
  final AssistantController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Glass(
      padding: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c.demoCode case final value?) ...[
            Padding(padding: const EdgeInsets.all(12), child: _DemoCode(value)),
            const Divider(),
          ],
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<AssistantLanguage>(
              initialValue: c.language,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Reply language'),
              items: [
                for (final language in AssistantLanguage.values)
                  DropdownMenuItem(
                    value: language,
                    child: Text(language.label),
                  ),
              ],
              onChanged: (value) async {
                if (value != null) await c.setLanguage(value);
              },
            ),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: const Text('Detect speech language'),
            subtitle: const Text(
              'For future recordings. Replies use your chosen language.',
              style: caption,
            ),
            value: c.detect,
            onChanged: c.setDetection,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Revoke access and disable'),
            subtitle: const Text(
              'Clears this chat, the saved code and this device’s session.',
              style: caption,
            ),
            onTap: c.disable,
          ),
        ],
      ),
    );
  }
}

class _DemoCode extends StatefulWidget {
  const _DemoCode(this.value, {this.fill});
  final String value;
  final VoidCallback? fill;
  @override
  State<_DemoCode> createState() => _DemoCodeState();
}

class _DemoCodeState extends State<_DemoCode> {
  String label = 'Copy';
  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.value));
      if (mounted) setState(() => label = 'Copied');
    } catch (_) {
      if (mounted) setState(() => label = 'Retry copy');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Demo Access Code', style: caption),
      const SizedBox(height: 6),
      SelectableText(widget.value, style: heading.copyWith(color: ice)),
      Wrap(
        children: [
          TextButton.icon(
            onPressed: _copy,
            icon: const Icon(Icons.copy_outlined),
            label: Text(label),
          ),
          if (widget.fill != null)
            TextButton.icon(
              onPressed: widget.fill,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Autofill'),
            ),
        ],
      ),
    ],
  );
}

class AssistantAccess extends StatefulWidget {
  const AssistantAccess(this.controller, {super.key});
  final AssistantController controller;
  @override
  State<AssistantAccess> createState() => _AssistantAccessState();
}

class _AssistantAccessState extends State<AssistantAccess> {
  final _code = TextEditingController();
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (c.stage == AssistantStage.disabled) {
      return Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.auto_awesome_outlined, color: ice, size: 32),
            const SizedBox(height: 16),
            const Text('Ask Kuber AI', style: heading),
            const SizedBox(height: 10),
            const Text(
              'Get budgeting tips in English, हिन्दी or বাংলা. Kuber works offline with AI turned off.',
            ),
            const SizedBox(height: 16),
            Text(
              'Enable AI to fetch the public demo code from ${c.config.origin.host}. Reviewed messages go through this gateway to Sarvam AI. The provider may retain submitted data.',
              style: caption,
            ),
            const SizedBox(height: 12),
            const Text(
              'Audio and Personal summaries require separate approval. This chat stays in memory until you clear it or leave. Family records stay private.',
              style: caption,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: c.enable,
              child: const Text('Enable Kuber AI'),
            ),
            TextButton(
              onPressed: () => Navigator.maybePop(context),
              child: const Text('Keep AI off'),
            ),
          ],
        ),
      );
    }
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Activate Kuber AI', style: heading),
          const SizedBox(height: 8),
          const Text(
            'Everyone uses the same public code. Kuber saves it securely on this device and reconnects when needed.',
            style: caption,
          ),
          const SizedBox(height: 16),
          if (c.fetchingCode)
            const LinearProgressIndicator(semanticsLabel: 'Loading demo code')
          else if (c.demoCode case final value?) ...[
            _DemoCode(value, fill: () => setState(() => _code.text = value)),
            TextField(
              controller: _code,
              readOnly: true,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              autofillHints: null,
              maxLength: 256,
              decoration: const InputDecoration(
                labelText: 'Access code',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  c.unlock(_code.text.isEmpty ? value : _code.text),
              child: Text(_code.text.isEmpty ? 'Use demo code' : 'Connect'),
            ),
          ] else
            OutlinedButton(
              onPressed: c.fetchDemoCode,
              child: const Text('Retry demo code'),
            ),
        ],
      ),
    );
  }
}
