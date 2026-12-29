import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_strings.dart';

const ivory = Color(0xfff7f1e5);
const copper = Color(0xffe5a57b);
const sage = Color(0xffa2d0b9);
const gold = Color(0xffdebf80);
const wine = Color(0xff853e4d);

class SarvamModels extends StatelessWidget {
  const SarvamModels(this.language, {super.key});
  final AssistantLanguage language;

  @override
  Widget build(BuildContext context) {
    final products = [
      ('Sarvam 105B', 'financeChat', Icons.forum_outlined, copper),
      ('Saaras v4', 'speechToText', Icons.graphic_eq_rounded, sage),
      ('Bulbul v4 Flash', 'textToSpeech', Icons.headphones_outlined, gold),
      ('Mayura v1', 'translation', Icons.translate, const Color(0xffdfa5ad)),
    ];
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xff171a19),
        border: Border.all(color: edge),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          final split =
              box.maxWidth >=
              MediaQuery.textScalerOf(context).scale(136) * 2 + 8;
          Widget cell(int i) {
            final (title, role, icon, color) = products[i];
            return MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Icon(icon, size: 19, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: ivory,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            language.tr(role),
                            style: caption.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              for (int i = 0; i < products.length; i += split ? 2 : 1) ...[
                if (i > 0) const Divider(color: edge, height: 1),
                if (split)
                  Row(
                    children: [
                      Expanded(child: cell(i)),
                      const SizedBox(width: 8),
                      Expanded(child: cell(i + 1)),
                    ],
                  )
                else
                  cell(i),
              ],
            ],
          );
        },
      ),
    );
  }
}

class MayuraNote extends StatelessWidget {
  const MayuraNote(this.language, {super.key});
  final AssistantLanguage language;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        const Icon(Icons.translate, color: Color(0xffdfa5ad), size: 21),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mayura v1 · ${language.tr('translation')}',
                style: const TextStyle(
                  color: ivory,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(language.tr('translationRole'), style: caption),
            ],
          ),
        ),
      ],
    ),
  );
}
