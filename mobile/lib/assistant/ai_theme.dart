import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_strings.dart';
import 'member_words.dart';
import 'ai_motion.dart';

enum AiService {
  assistant('Sarvam 105B', Icons.forum_outlined, 0xff9dcbb6, 0xffdebb7e),
  prism('Sarvam Prism', Icons.insights, 0xff34d399, 0xff2dd4bf),
  analysis(
    'Sarvam Token Factory',
    Icons.stacked_bar_chart_rounded,
    0xffa5b4fc,
    0xffffd575,
  ),
  coach('Sarvam Voice Agents', Icons.graphic_eq, 0xfffb859d, 0xffe879f9),
  planner(
    'Indus Cowork',
    Icons.calendar_month_outlined,
    0xff41deb0,
    0xff22d3ee,
  ),
  lesson(
    'Sarvam Content Studio',
    Icons.play_circle_outline,
    0xfffbbf24,
    0xfffb811c,
  ),
  voice('Sarvam Dictate', Icons.mic_none, 0xffe4ac87, 0xffd6bc87),
  document(
    'Sarvam Document AI',
    Icons.document_scanner_outlined,
    0xff60a5fa,
    0xff85c8ff,
  );

  const AiService(this.product, this.icon, this.primary, this.secondary);
  final String product;
  final IconData icon;
  final int primary, secondary;
  Color get accent => Color(primary);
  Color get end => Color(secondary);
  List<Color> get colors => [accent, end];
  String title(AssistantLanguage l) => switch (this) {
    assistant => l.tr('assistantTitle'),
    prism => l.tr('insights'),
    analysis => l.index == 0 ? 'Deep Financial Analysis' : l.member('deep'),
    coach => l.tr('coachTitle'),
    planner => l.tr('plannerTitle'),
    lesson => l.tr('learnKuber'),
    voice => l.tr('voiceEntry'),
    document => l.index == 0 ? 'Smart Document Capture' : l.member('capture'),
  };
}

class AiPalette extends ThemeExtension<AiPalette> {
  const AiPalette(this.service);
  final AiService service;
  @override
  AiPalette copyWith({AiService? service}) =>
      AiPalette(service ?? this.service);
  @override
  AiPalette lerp(AiPalette? other, double t) => t < .5 ? this : other ?? this;
  static AiService of(BuildContext context) =>
      Theme.of(context).extension<AiPalette>()?.service ?? AiService.assistant;
}

const aiTitle = TextStyle(
  fontWeight: FontWeight.w700,
  fontSize: 23,
  height: 1.3,
  color: ice,
  letterSpacing: -.45,
);
const aiLabel = TextStyle(
  fontWeight: FontWeight.w600,
  fontSize: 15,
  height: 1.4,
  color: ice,
);
const aiGap = SizedBox(height: 14);
const aiInset = EdgeInsets.fromLTRB(18, 20, 18, 28);

PageRoute<T> aiRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: const Duration(milliseconds: 350),
  reverseTransitionDuration: const Duration(milliseconds: 245),
  transitionsBuilder: (context, animation, _, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final a = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(.045, .035),
          end: Offset.zero,
        ).animate(a),
        child: child,
      ),
    );
  },
);

class AiScaffold extends StatelessWidget {
  const AiScaffold(
    this.service,
    this.language, {
    super.key,
    required this.body,
    this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.bottom,
    this.busy = false,
  });
  final AiService service;
  final AssistantLanguage language;
  final String? title, subtitle;
  final VoidCallback? onBack;
  final Widget body;
  final Widget? bottom;
  final List<Widget> actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final color = service == AiService.analysis ? service.end : service.accent;
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title ?? service.title(language),
          style: aiLabel.copyWith(fontSize: 16),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle ?? service.product,
          style: caption.copyWith(color: color, fontSize: 12),
        ),
      ],
    );
    final back = IconButton.filledTonal(
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xff181a21),
        foregroundColor: ice,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: edge),
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onBack ?? () => Navigator.maybePop(context),
      icon: const Icon(Icons.arrow_back, size: 20),
    );
    return Theme(
      data: base.copyWith(
        extensions: [...base.extensions.values, AiPalette(service)],
        chipTheme: base.chipTheme.copyWith(
          side: const BorderSide(color: edge),
          shape: const StadiumBorder(),
          selectedColor: service.accent.withValues(alpha: .21),
          backgroundColor: const Color(0x12ffffff),
          labelStyle: aiLabel.copyWith(fontSize: 14),
        ),
        colorScheme: base.colorScheme.copyWith(
          primary: service.accent,
          onPrimary: coal,
          secondary: service.end,
          secondaryContainer: service.accent.withValues(alpha: .19),
          onSecondaryContainer: ice,
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: service.accent),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: service.accent,
            foregroundColor: coal,
            minimumSize: const Size(48, 50),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xff090a0d),
        body: AiMotion(
          service,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final split =
                        actions.length > 1 &&
                        (box.maxWidth < 375 ||
                            MediaQuery.textScalerOf(context).scale(14) > 17 ||
                            language.index != 0);
                    final compact = box.maxHeight < 370;
                    return Column(
                      children: [
                        if (!compact)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: box.maxHeight * .36,
                            ),
                            child: SingleChildScrollView(
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  9,
                                  12,
                                  10,
                                ),
                                decoration: const BoxDecoration(
                                  color: Color(0x96090a0d),
                                  border: Border(
                                    bottom: BorderSide(
                                      color: Color(0x18ffffff),
                                    ),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        back,
                                        const SizedBox(width: 10),
                                        Expanded(child: labels),
                                        if (!split) ...actions,
                                      ],
                                    ),
                                    if (split)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: Wrap(children: actions),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else if (box.maxHeight >= 156)
                          SizedBox(
                            height: 48,
                            child: Row(
                              children: [
                                back,
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    reverse: true,
                                    child: Row(children: actions),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (busy && box.maxHeight > 120)
                          const AiWave(height: 18),
                        Expanded(child: body),
                        if (bottom != null && box.maxHeight > 100)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: box.maxHeight * .32,
                            ),
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  12,
                                ),
                                child: bottom,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AiCard extends StatelessWidget {
  const AiCard({
    super.key,
    required this.child,
    this.tint,
    this.onTap,
    this.padding = 16,
    this.radius = 17,
  });
  final Widget child;
  final Color? tint;
  final VoidCallback? onTap;
  final double padding, radius;
  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        border: Border.all(
          color: tint?.withValues(alpha: .36) ?? const Color(0x23ffffff),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint?.withValues(alpha: .15) ?? const Color(0x10ffffff),
            tint?.withValues(alpha: .045) ?? const Color(0x08ffffff),
          ],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          highlightColor: Colors.white10,
          child: Padding(padding: EdgeInsets.all(padding), child: child),
        ),
      ),
    );
  }
}

class AiAction extends StatelessWidget {
  const AiAction(
    this.label,
    this.onTap, {
    super.key,
    this.icon = Icons.arrow_forward,
    this.service,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData icon;
  final AiService? service;
  @override
  Widget build(BuildContext context) {
    final s = service ?? AiPalette.of(context);
    final dark = s == AiService.coach || s == AiService.analysis;
    final colors = switch (s) {
      AiService.coach => const [Color(0xffcc194f), Color(0xff8120c3)],
      AiService.analysis => const [
        Color(0xff4f46e5),
        Color(0xff7436d8),
        Color(0xffb45309),
      ],
      _ => s.colors,
    };
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: onTap == null
            ? null
            : LinearGradient(
                colors: colors,
                stops: s == AiService.analysis ? [0, .72, 1] : null,
              ),
        boxShadow: onTap == null
            ? null
            : [
                BoxShadow(
                  color: colors.first.withValues(alpha: .25),
                  blurRadius: 19,
                  spreadRadius: -3,
                ),
              ],
      ),
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          foregroundColor: dark ? ice : coal,
          overlayColor: dark ? ice : coal,
          backgroundColor: onTap == null ? Colors.white10 : Colors.transparent,
        ),
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 19),
          ],
        ),
      ),
    );
  }
}

class AiBadge extends StatelessWidget {
  const AiBadge(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? AiPalette.of(context).accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.withValues(alpha: .22)),
      ),
      child: Text(
        text,
        style: caption.copyWith(
          color: c,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AiNotice extends StatelessWidget {
  const AiNotice(this.text, {super.key, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) {
    final color = error
        ? const Color(0xffff9f9f)
        : AiPalette.of(context).accent;
    return Semantics(
      liveRegion: error,
      child: AiCard(
        padding: 12,
        tint: color,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              error ? Icons.error_outline : Icons.shield_outlined,
              size: 19,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: caption.copyWith(
                  color: const Color(0xffd0d3de),
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AiMeter extends StatelessWidget {
  const AiMeter(this.value, this.total, {super.key, this.color});
  final int value, total;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final service = AiPalette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: total > 0 ? (value / total).clamp(0, 1) : 0),
      curve: Curves.easeOutCubic,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 730),
      builder: (_, v, _) => Container(
        height: 9,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.white10,
        ),
        child: FractionallySizedBox(
          widthFactor: v,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [service.accent, color ?? service.end],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
