import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_controller.dart';

class LanguagePicker extends StatelessWidget {
  const LanguagePicker(this.controller, {super.key});
  final AssistantController controller;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      for (final language in AssistantLanguage.values)
        ChoiceChip(
          showCheckmark: false,
          selected: controller.language == language,
          selectedColor: ice,
          shape: const StadiumBorder(),
          labelStyle: TextStyle(
            fontFamilyFallback: const [
              'Noto Sans Devanagari',
              'Noto Sans Bengali',
              'Nirmala UI',
            ],
            fontWeight: FontWeight.w600,
            color: controller.language == language ? coal : ice,
          ),
          label: Text(language.label),
          onSelected: (_) => controller.setLanguage(language),
        ),
    ],
  );
}

class AssistantSettings extends StatelessWidget {
  const AssistantSettings(
    this.controller, {
    super.key,
    required this.clear,
    required this.disable,
  });
  final AssistantController controller;
  final VoidCallback clear, disable;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('LANGUAGE & VOICE', style: caption),
      const SizedBox(height: 10),
      Glass(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Reply language', style: heading),
            const SizedBox(height: 6),
            LanguagePicker(controller),
            const Divider(color: edge),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Detect speech language'),
              subtitle: const Text(
                'Only for transcription. Replies use your chosen language.',
                style: caption,
              ),
              value: controller.detect,
              onChanged: controller.setDetection,
            ),
            const Text(
              'Tap Listen on a reply to share it with Bulbul for playback.',
              style: caption,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const Text('PRIVACY & DATA', style: caption),
      const SizedBox(height: 10),
      Glass(
        padding: 6,
        child: Column(
          children: [
            const ListTile(
              leading: Icon(Icons.shield_outlined),
              title: Text('Personal only'),
              subtitle: Text(
                'Each question starts fresh. Kuber asks before sharing each summary. Up to 20 completed exchanges stay on this device.',
                style: caption,
              ),
            ),
            const Divider(color: edge),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Clear conversation history'),
              onTap: clear,
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Revoke access and disable'),
              subtitle: const Text(
                'Clears local AI history and ends this device’s session.',
                style: caption,
              ),
              onTap: disable,
            ),
          ],
        ),
      ),
      const SizedBox(height: 22),
      const Text(
        'Powered by Sarvam AI',
        style: caption,
        textAlign: TextAlign.center,
      ),
    ],
  );
}
