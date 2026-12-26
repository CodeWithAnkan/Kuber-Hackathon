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
              'Clears local AI history and ends this device’s session.',
              style: caption,
            ),
            onTap: c.disable,
          ),
        ],
      ),
    );
  }
}
