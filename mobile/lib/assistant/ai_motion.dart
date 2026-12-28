import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'ai_theme.dart';

const _turn = 2 * math.pi;

/// One paint clock per route. The pause between sweeps lets idle frames sleep.
class AiMotion extends StatefulWidget {
  const AiMotion(this.service, {super.key, required this.child});
  final AiService service;
  final Widget child;
  @override
  State<AiMotion> createState() => _AiMotionState();
}

class _AiMotionState extends State<AiMotion>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..addStatusListener(_rest);
  Timer? pause;
  void _rest(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      pause = Timer(const Duration(milliseconds: 1150), () {
        pause = null;
        clock.forward(from: 0);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      pause?.cancel();
      pause = null;
      clock.stop();
    } else if (!clock.isAnimating && pause == null) {
      clock.forward(from: clock.isCompleted ? 0 : clock.value);
    }
  }

  @override
  void dispose() {
    pause?.cancel();
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Clock(
    clock,
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: _Aurora(widget.service, clock)),
        ),
        widget.child,
      ],
    ),
  );
}

class _Clock extends InheritedWidget {
  const _Clock(this.time, {required super.child});
  final Animation<double> time;
  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Clock>()?.time ??
      const AlwaysStoppedAnimation(0);
  @override
  bool updateShouldNotify(_Clock oldWidget) => time != oldWidget.time;
}

class _Aurora extends CustomPainter {
  _Aurora(this.service, this.time) : super(repaint: time);
  final AiService service;
  final Animation<double> time;
  @override
  void paint(Canvas canvas, Size size) {
    final a = time.value * _turn;
    final w = size.width, h = size.height;
    void haze(Offset p, double radius, Color color, double alpha) {
      final rect = Rect.fromCircle(center: p, radius: radius);
      canvas.drawCircle(
        p,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }

    final r = math.min(w, h) * .83;
    haze(
      Offset(w * (.76 + .13 * math.cos(a)), h * (.22 + .09 * math.sin(a))),
      r,
      service.accent,
      .105,
    );
    haze(
      Offset(w * (.28 + .12 * math.sin(a)), h * (.78 + .12 * math.cos(a))),
      r,
      service.end,
      .072,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    switch (service) {
      case AiService.assistant:
        for (int i = 0; i < 4; i++) {
          final y = h * (.21 + i * .015);
          final path = Path()
            ..moveTo(0, y)
            ..cubicTo(
              w * .38,
              y + 85 * math.sin(a + i * .5),
              w * .62,
              y - 94 * math.cos(a + i * .4),
              w,
              y - 24,
            );
          canvas.drawPath(
            path,
            stroke..color = service.accent.withValues(alpha: .075),
          );
          final m = path.computeMetrics().first;
          final p = m
              .getTangentForOffset(m.length * ((time.value + i * .25) % 1))!
              .position;
          haze(p, 9, service.accent, .25);
        }
      case AiService.prism:
        final apex = Offset(w * (.63 + .1 * math.sin(a)), h * .29);
        canvas.drawLine(
          Offset(0, h * .16),
          apex,
          stroke..color = Colors.white10,
        );
        for (int i = 0; i < 6; i++) {
          canvas.drawLine(
            apex,
            Offset(w, h * (.12 + i * .047)),
            stroke
              ..color = Color.lerp(
                service.accent,
                service.end,
                i / 6,
              )!.withValues(alpha: .1),
          );
        }
      case AiService.analysis:
        for (int i = 0; i < 9; i++) {
          final p = Offset(w * (i + .5) / 9, h * ((i * .23 + time.value) % 1));
          canvas.drawLine(
            p,
            p - const Offset(0, 60),
            stroke..color = Colors.white.withValues(alpha: .035),
          );
          canvas.drawCircle(
            p,
            1.6,
            Paint()..color = service.end.withValues(alpha: .22),
          );
        }
      case AiService.lesson:
        haze(Offset(w * .5, h * .3), r * .82, service.end, .16);
      case AiService.coach:
        haze(Offset(w * .48, h * .46), r, const Color(0xffbd39eb), .15);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(_Aurora old) => service != old.service || time != old.time;
}

class AiOrb extends StatelessWidget {
  const AiOrb({
    super.key,
    this.size = 220,
    this.level = 0,
    this.icon,
    this.still = false,
  });
  final double size, level;
  final IconData? icon;
  final bool still;
  @override
  Widget build(BuildContext context) {
    final s = AiPalette.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context) || still;
    return Center(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _Sphere(
              s,
              reduced ? const AlwaysStoppedAnimation(0) : _Clock.of(context),
              reduced ? 0 : level,
            ),
            child: Center(
              child: icon == null
                  ? AiWave(
                      height: size * .17,
                      color: Colors.white,
                      still: still,
                    )
                  : Icon(
                      icon,
                      size: size * .16,
                      color: s == AiService.analysis ? s.end : Colors.white,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sphere extends CustomPainter {
  _Sphere(this.service, this.time, this.level) : super(repaint: time);
  final AiService service;
  final Animation<double> time;
  final double level;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), d = size.shortestSide;
    final a = time.value * _turn;
    final r = d * (.255 + .012 * math.sin(2 * a) + .052 * level);
    final coach = service == AiService.coach;
    final ink = Paint();
    for (int i = 0; i < 3; i++) {
      final orbit = r + d * (.045 + i * .065 + .012 * math.sin(a + i));
      final tone = i.isEven ? service.accent : service.end;
      canvas.drawCircle(
        center,
        orbit,
        ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = tone.withValues(alpha: .27 - i * .055),
      );
      canvas.drawCircle(
        center + Offset.fromDirection((i.isEven ? a : -a) + i * 2.45, orbit),
        d * .012,
        ink
          ..style = PaintingStyle.fill
          ..color = tone,
      );
    }
    canvas.drawCircle(
      center,
      r * 1.7,
      Paint()
        ..shader = RadialGradient(
          colors: [
            service.accent.withValues(alpha: .53),
            service.end.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 1.7)),
    );
    final path = Path();
    for (int i = 0; i <= 96; i++) {
      final t = i * _turn / 96;
      final deform = coach
          ? (.02 + .045 * level) * math.sin(3 * t + a * 2) +
                .019 * math.sin(5 * t - a * 3)
          : 0;
      final p = center + Offset.fromDirection(t, r * (1 + deform));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    final colors = coach
        ? const [
            Color(0xffffac95),
            Color(0xffec81f6),
            Color(0xffaf40e4),
            Color(0xff511580),
          ]
        : [
            service.accent,
            const Color(0xff6255f5),
            const Color(0xff35238c),
            const Color(0xff202061),
          ];
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(-.3 + .23 * math.cos(a), -.34 + .23 * math.sin(a)),
          radius: .93,
          colors: colors,
          stops: const [0, .44, .72, 1],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white38,
    );
  }

  @override
  bool shouldRepaint(_Sphere old) =>
      level != old.level || time != old.time || service != old.service;
}

class AiWave extends StatelessWidget {
  const AiWave({super.key, this.height = 32, this.color, this.still = false});
  final double height;
  final Color? color;
  final bool still;
  @override
  Widget build(BuildContext context) => Center(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(height * 1.5, height),
        painter: _Bars(
          still ? const AlwaysStoppedAnimation(0) : _Clock.of(context),
          color ?? AiPalette.of(context).accent,
        ),
      ),
    ),
  );
}

class _Bars extends CustomPainter {
  _Bars(this.time, this.color) : super(repaint: time);
  final Animation<double> time;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = s.height * .09
      ..strokeCap = StrokeCap.round;
    for (int i = -3; i <= 3; i++) {
      final mid = s.center(Offset.zero) + Offset(i * s.width * .135, 0);
      final bar = Offset(
        0,
        s.height *
            (.45 - .09 * i.abs()) *
            (.73 + .27 * math.cos(time.value * _turn * 6 + i * 1.3)),
      );
      c.drawLine(mid - bar, mid + bar, pen);
    }
  }

  @override
  bool shouldRepaint(_Bars old) => time != old.time || color != old.color;
}

class Reveal extends StatelessWidget {
  const Reveal(this.child, {super.key, this.order = 0});
  final int order;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = order.clamp(0, 8) * 42;
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 360 + delay),
      curve: Interval(delay / (360 + delay), 1, curve: Curves.easeOutCubic),
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: child,
        ),
      ),
    );
  }
}
