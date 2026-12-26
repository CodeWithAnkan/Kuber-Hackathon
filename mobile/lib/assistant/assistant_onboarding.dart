import 'assistant_strings.dart';
import 'assistant_config.dart';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_controller.dart';

const _metal = RadialGradient(
  center: Alignment(-.38, -.52),
  radius: .93,
  colors: [
    Color(0xffeeeeef),
    Color(0xff969799),
    Color(0xff424447),
    Color(0xff212225),
  ],
  stops: [0, .34, .77, 1],
);

BoxDecoration _disc({bool bright = false}) => BoxDecoration(
  shape: BoxShape.circle,
  gradient: _metal,
  border: Border.all(color: const Color(0x88ffffff)),
  boxShadow: [
    BoxShadow(
      color: Color(bright ? 0x54ffffff : 0x30ffffff),
      blurRadius: 28,
      spreadRadius: 2,
    ),
  ],
);

class AssistantEntryButton extends StatelessWidget {
  const AssistantEntryButton({super.key, required this.onPressed});
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: _disc(bright: true),
    child: IconButton(
      tooltip: 'Kuber AI',
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 56, height: 56),
      icon: const Icon(Icons.auto_awesome_outlined, color: coal, size: 25),
    ),
  ).withPress();
}

class AssistantOnboarding extends StatefulWidget {
  const AssistantOnboarding(this.controller, {super.key});
  final AssistantController controller;
  @override
  State<AssistantOnboarding> createState() => _AssistantOnboardingState();
}

class _AssistantOnboardingState extends State<AssistantOnboarding> {
  bool consent = false;
  bool attempted = false;

  static const _small = TextStyle(color: silver, fontSize: 11);
  static const _body = TextStyle(color: silver, fontSize: 12, height: 1.5);

  Widget _box(Widget child, {double padding = 15}) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: const Color(0x10ffffff),
      border: Border.all(color: const Color(0x20ffffff)),
      borderRadius: BorderRadius.circular(13),
    ),
    child: child,
  );

  Widget _feature(IconData icon, String title, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: _box(
      Row(
        children: [
          _box(Icon(icon, color: ice, size: 18), padding: 8),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: ice,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(body, style: _body),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final lang = controller.language;
    final english = lang == AssistantLanguage.english;
    final busy = controller.stage == AssistantStage.activating;
    final ready = consent && !busy && !controller.coolingDown;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: coal,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _box(
                          const Icon(
                            Icons.auto_awesome_outlined,
                            size: 18,
                            color: ice,
                          ),
                          padding: 8,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kuber AI',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: ice,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                english
                                    ? 'Personal Finance Copilot'
                                    : lang.tr('ask'),
                                style: _small,
                              ),
                            ],
                          ),
                        ),
                        _box(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 12,
                                color: silver,
                              ),
                              SizedBox(width: 5),
                              Text(
                                english ? 'Local-First' : lang.tr('privacy'),
                                style: _small,
                              ),
                            ],
                          ),
                          padding: 7,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButton<AssistantLanguage>(
                      isExpanded: true,
                      value: lang,
                      onChanged: busy
                          ? null
                          : (v) {
                              if (v != null) {
                                setState(() => consent = false);
                                controller.setLanguage(v);
                              }
                            },
                      items: [
                        for (final item in AssistantLanguage.values)
                          DropdownMenuItem(
                            value: item,
                            child: Text(item.label),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ExcludeSemantics(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (final diameter in [160.0, 136.0])
                            Container(
                              width: diameter,
                              height: diameter,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: diameter == 160
                                      ? const Color(0x15ffffff)
                                      : edge,
                                ),
                              ),
                            ),
                          Container(
                            width: 116,
                            height: 116,
                            decoration: _disc(),
                            alignment: Alignment.center,
                            child: Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [ice, Color(0xff9d9fa2)],
                                ),
                              ),
                              child: const Icon(
                                Icons.currency_rupee,
                                size: 22,
                                color: coal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    if (!english) ...[
                      Text(
                        lang.tr('ask'),
                        style: heading,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      _feature(
                        Icons.translate,
                        lang.tr('language'),
                        lang.tr('footer'),
                      ),
                      _feature(
                        Icons.shield_outlined,
                        lang.tr('privacy'),
                        lang.tr('retention'),
                      ),
                    ] else ...[
                      const Text(
                        'Your money. Your\ndecisions. Your\nAI assistant.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.8,
                          height: 1.18,
                          color: ice,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Understand where every rupee goes, log expenses by voice or text, and plan savings—only when you choose to share.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: silver,
                          fontSize: 14,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 25),
                      _feature(
                        Icons.translate,
                        'Multilingual Text & Voice',
                        'Speak or type in ten Indian languages or English.',
                      ),
                      _feature(
                        Icons.insights,
                        'Personalised Spending & Savings',
                        'Check your budget, see upcoming bills and plan monthly savings.',
                      ),
                      _feature(
                        Icons.shield_outlined,
                        'Privacy-First by Design',
                        'Sarvam AI processes messages and may translate or retain them. Up to 20 exchanges stay on your device. You approve financial summaries separately.',
                      ),
                    ],
                    const SizedBox(height: 14),
                    _box(
                      Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          activeColor: ice,
                          checkColor: coal,
                          value: consent,
                          onChanged: busy
                              ? null
                              : (v) => setState(() => consent = v == true),
                          title: Text(
                            !english ? lang.tr('consent') : 'I want to enable Kuber AI. I understand Kuber asks my permission before sharing financial data.',
                            style: TextStyle(
                              color: ice,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ),
                      padding: 8,
                    ),
                    if (controller.notice case final notice?)
                      Semantics(
                        liveRegion: true,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(notice, style: caption),
                        ),
                      ),
                    const SizedBox(height: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: ready ? glow : null,
                      ),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          backgroundColor: ice,
                          foregroundColor: coal,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: ready
                            ? () {
                                setState(() => attempted = true);
                                controller.enable(consentGranted: consent);
                              }
                            : null,
                        iconAlignment: IconAlignment.end,
                        icon: busy
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.arrow_forward, size: 18),
                        label: Text(
                          busy
                              ? english
                                    ? 'Activating Kuber AI…'
                                    : lang.tr('wait')
                              : attempted
                              ? english
                                    ? 'Retry'
                                    : lang.tr('retry')
                              : lang.tr('start'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      child: Text(
                        english ? 'Maybe Later' : lang.tr('cancel'),
                        style: TextStyle(color: silver),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      english ? '●  Powered by Sarvam AI' : '●  Sarvam AI',
                      textAlign: TextAlign.center,
                      style: _small,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
