import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'sarvam_models.dart';

/// An illustration for the entry point and idle state only.
const sampleWave = <double>[
  .04,
  .12,
  .07,
  .28,
  .63,
  .25,
  .09,
  .18,
  .46,
  .88,
  .64,
  .35,
  .08,
  .26,
  .13,
  .04,
];

class VoiceWave extends StatelessWidget {
  const VoiceWave({
    super.key,
    this.bars = sampleWave,
    this.color = copper,
    this.progress = 1,
    this.height = 42,
  });
  final List<double> bars;
  final Color color;
  final double progress, height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _WavePainter(bars, color, progress)),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.samples, this.color, this.progress);
  final List<double> samples;
  final Color color;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0) return;
    final spacing = size.width / samples.length;
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.min(3.2, spacing * .58);
    for (final (i, sample) in samples.indexed) {
      final mid = Offset((i + .5) * spacing, size.height / 2);
      final length = Offset(0, (size.height - 4) * math.sqrt(sample) / 2);
      pen.color = mid.dx <= progress * size.width
          ? color
          : const Color(0xff626a70);
      canvas.drawLine(mid - length, mid + length, pen);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.samples != samples || old.color != color || old.progress != progress;
}

class RecordingMeter extends StreamBuilderBase<double, List<double>> {
  const RecordingMeter({
    super.key,
    required Stream<double>? levels,
    required this.remaining,
    required this.color,
  }) : super(stream: levels);
  final double remaining;
  final Color color;

  @override
  List<double> initial() => List.filled(sampleWave.length, 0);

  @override
  List<double> afterData(List<double> history, double level) => [
    ...history.skip(1),
    level.isFinite ? level.clamp(0.0, 1.0) : 0,
  ];

  @override
  Widget build(BuildContext context, List<double> history) {
    final still = MediaQuery.disableAnimationsOf(context);
    final volume = still ? 0.0 : history.last;
    final active = stream != null;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: active ? 0 : .1, end: active ? volume : .78),
      duration: still
          ? Duration.zero
          : Duration(milliseconds: active ? 115 : 380),
      curve: Curves.easeOutCubic,
      builder: (_, strength, _) {
        final bars = active && !still
            ? history
            : [for (final bar in sampleWave) bar * strength];
        return Row(
          children: [
            Expanded(
              child: VoiceWave(bars: bars, color: color),
            ),
            const SizedBox(width: 14),
            SizedBox.square(
              dimension: 68,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: color,
                      backgroundColor: edge,
                      value: remaining,
                    ),
                  ),
                  Transform.scale(
                    scale: .91 + .09 * strength,
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: active ? wine : color,
                      child: Icon(
                        Icons.mic_rounded,
                        color: active ? ivory : coal,
                        size: 29,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: VoiceWave(bars: bars.reversed.toList(), color: color),
            ),
          ],
        );
      },
    );
  }
}
