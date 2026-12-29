import 'ai_theme.dart';
import 'assistant_strings.dart';
import 'assistant_tools.dart';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'sarvam_models.dart';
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
      Text(
        controller.language == AssistantLanguage.english
            ? 'LANGUAGE & VOICE'
            : controller.language.tr('languageVoice'),
        style: caption,
      ),
      const SizedBox(height: 10),
      AiCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(controller.language.tr('language'), style: heading),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: controller.autoReply,
              onChanged: controller.setAutoReply,
              title: Text(controller.language.tr('auto')),
            ),
            LanguagePicker(controller),
            const SizedBox(height: 12),
            MayuraNote(controller.language),
            ExpansionTile(
              title: Text(controller.language.tr('save')),
              children: [
                for (final key in discretionaryCategories)
                  CheckboxListTile(
                    value: !controller.excluded.contains(key),
                    onChanged: (v) => controller.exclude(key, v != true),
                    title: Text(
                      controller.language.tr('cut') +
                          ' · ' +
                          controller.language.tr(key),
                    ),
                  ),
              ],
            ),
            const Divider(color: edge),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(controller.language.tr('languageVoice')),

              value: controller.detect,
              onChanged: controller.setDetection,
            ),
            Text(
              controller.language != AssistantLanguage.english
                  ? controller.language.tr('speak')
                  : 'Tap Listen on a reply to share it with Bulbul v4 Flash for playback.',
              style: caption,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Text(
        controller.language == AssistantLanguage.english
            ? 'PRIVACY & DATA'
            : controller.language.tr('privacy'),
        style: caption,
      ),
      const SizedBox(height: 10),
      AiCard(
        padding: 6,
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(
                controller.language == AssistantLanguage.english
                    ? 'Personal only'
                    : controller.language.tr('privacy'),
              ),
              subtitle: Text(
                controller.language != AssistantLanguage.english
                    ? controller.language.tr('retention')
                    : 'Each question starts fresh. Kuber asks before sharing each summary. Up to 20 completed exchanges stay on this device.',
                style: caption,
              ),
            ),
            const Divider(color: edge),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(controller.language.tr('clearHistory')),
              onTap: clear,
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(controller.language.tr('disable')),
              subtitle: Text(
                controller.language != AssistantLanguage.english
                    ? controller.language.tr('clearDetail')
                    : 'Clears local AI history and ends this device’s session.',
                style: caption,
              ),
              onTap: disable,
            ),
          ],
        ),
      ),
      const SizedBox(height: 22),
      Text(
        controller.language.index == 0 ? 'Powered by Sarvam AI' : 'Sarvam AI',
        style: caption,
        textAlign: TextAlign.center,
      ),
    ],
  );
}
