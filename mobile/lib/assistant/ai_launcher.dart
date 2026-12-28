import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'ai_theme.dart';
import 'assistant_config.dart';

Future<AiService?> showAiLauncher(
  BuildContext context,
  AssistantLanguage language,
) async {
  final box = context.findRenderObject()! as RenderBox;
  final center = box.localToGlobal(box.size.center(Offset.zero));
  final reduced = MediaQuery.disableAnimationsOf(context);
  final route = RawDialogRoute<AiService>(
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0xe307080b),
    transitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 510),
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (context, animation, _) =>
        _Launcher(language, center, animation, reduced),
  );
  final result = await Navigator.of(context).push(route);
  await route.completed;
  return result;
}

class _Launcher extends StatelessWidget {
  const _Launcher(this.language, this.center, this.animation, this.reduced);
  final AssistantLanguage language;
  final Offset center;
  final Animation<double> animation;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.of(context);
    final left = (center.dx - 28).clamp(
      view.padding.left + 8,
      view.padding.left + 36,
    );
    final bottom = math.max(
      view.padding.bottom + 10,
      math.min(view.size.height * .19, view.size.height - center.dy - 28),
    );
    void close() => Navigator.maybePop(context);
    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: close,
        excludeFromSemantics: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            left,
            view.padding.top + 8,
            view.padding.right + 12,
            bottom,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  reverse: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final s in AiService.values.reversed)
                        AnimatedBuilder(
                          animation: animation,
                          builder: (_, child) {
                            final t = reduced
                                ? 1.0
                                : Interval(
                                    .067 * s.index,
                                    .51 + .067 * s.index,
                                    curve: Curves.easeOutCubic,
                                  ).transform(animation.value);
                            return IgnorePointer(
                              ignoring: t < .7,
                              child: Opacity(
                                opacity: t,
                                child: Transform.translate(
                                  offset: Offset((1 - t) * -10, (1 - t) * 26),
                                  child: Transform.scale(
                                    scale: .84 + .16 * t,
                                    alignment: Alignment.centerLeft,
                                    child: child,
                                  ),
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _ServiceButton(s, language),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final t = reduced
                      ? 1.0
                      : Curves.easeInOut.transform(animation.value);
                  return Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.lerp(silver, ice, t),
                      boxShadow: glow,
                    ),
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: close,
                      icon: Transform.rotate(
                        angle: t * math.pi * .75,
                        child: Icon(
                          t > .5 ? Icons.add : Icons.auto_awesome_outlined,
                          color: coal,
                          size: 27,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceButton extends StatelessWidget {
  const _ServiceButton(this.service, this.language);
  final AiService service;
  final AssistantLanguage language;
  @override
  Widget build(BuildContext context) {
    final s = service;
    return Container(
      constraints: const BoxConstraints(maxWidth: 410, minHeight: 50),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          s.accent.withValues(alpha: .085),
          const Color(0xff0a0b10),
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: s.accent.withValues(alpha: .36)),
        boxShadow: [
          BoxShadow(
            color: s.end.withValues(alpha: .15),
            blurRadius: 18,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          highlightColor: Colors.white12,
          onTap: () => Navigator.pop(context, s),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 17, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 37,
                  height: 37,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: s.colors,
                    ),
                  ),
                  child: Icon(s.icon, size: 20, color: coal),
                ),
                const SizedBox(width: 11),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.title(language),
                        style: aiLabel.copyWith(fontSize: 14),
                      ),
                      Text(
                        s.product,
                        style: caption.copyWith(
                          fontSize: 11.5,
                          color: Color.lerp(s.accent, ice, .55),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
