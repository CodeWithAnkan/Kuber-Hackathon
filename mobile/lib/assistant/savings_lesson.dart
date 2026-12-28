import 'ai_theme.dart';
import 'ai_motion.dart';
import 'assistant_widgets.dart' show elapsed;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_strings.dart';

const lessonClips = {
  AssistantLanguage.english: 'assets/lesson/en-IN.mp4',
  AssistantLanguage.hindi: 'assets/lesson/hi-IN.mp4',
  AssistantLanguage.bengali: 'assets/lesson/bn-IN.mp4',
};

class SavingsLesson extends StatefulWidget {
  const SavingsLesson({super.key, required this.language});
  final AssistantLanguage language;

  @override
  State<SavingsLesson> createState() => _SavingsLessonState();
}

class _SavingsLessonState extends State<SavingsLesson> {
  late AssistantLanguage selected;
  VideoPlayerController? player;
  bool failed = false;
  bool watching = false, full = false;
  // Position changes are confined to the transport controls.
  void playerChanged() {
    if (mounted && player!.value.hasError && !failed)
      setState(() => failed = true);
  }

  @override
  void initState() {
    super.initState();
    select(
      lessonClips.containsKey(widget.language)
          ? widget.language
          : AssistantLanguage.english,
    );
  }

  Future<void> select(AssistantLanguage value) async {
    final previous = player;
    previous?.removeListener(playerChanged);
    final next = VideoPlayerController.asset(lessonClips[value]!);
    setState(() {
      selected = value;
      player = next;
      failed = false;
      watching = false;
      full = false;
    });
    try {
      next.addListener(playerChanged);
      await previous?.dispose();
      if (player != next) return;
      await next.initialize().timeout(const Duration(seconds: 12));
      if (mounted && player == next) setState(() {});
    } catch (_) {
      if (mounted && player == next) setState(() => failed = true);
    }
  }

  Future<void> toggle(VideoPlayerController current) async {
    try {
      if (current.value.isPlaying) {
        await current.pause();
      } else {
        if (!watching) setState(() => watching = true);
        if (current.value.isCompleted) await current.seekTo(Duration.zero);
        if (player == current) await current.play();
      }
    } catch (_) {
      if (mounted && player == current) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    player?.removeListener(playerChanged);
    unawaited(player?.dispose());
    player = null;
    super.dispose();
  }

  AssistantLanguage get l => widget.language;
  static final amber = AiService.lesson.accent;

  Widget controls(VideoPlayerController current, VideoPlayerValue state) {
    final label = l.tr(
      state.isPlaying
          ? 'pause'
          : state.isCompleted
          ? 'replayClip'
          : 'playClip',
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VideoProgressIndicator(
          current,
          allowScrubbing: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          colors: VideoProgressColors(
            playedColor: amber,
            backgroundColor: edge,
            bufferedColor: Colors.white24,
          ),
        ),
        Row(
          children: [
            IconButton.filled(
              tooltip: label,
              onPressed: () => toggle(current),
              icon: Icon(
                state.isPlaying
                    ? Icons.pause
                    : state.isCompleted
                    ? Icons.replay
                    : Icons.play_arrow,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l.digits(
                  '${elapsed(state.position.inSeconds)} / ${elapsed(state.duration.inSeconds)}',
                ),
                style: caption,
              ),
            ),
            IconButton(
              tooltip: full
                  ? MaterialLocalizations.of(context).backButtonTooltip
                  : l.tr('fullScreen'),
              onPressed: () => setState(() => full = !full),
              icon: Icon(full ? Icons.fullscreen_exit : Icons.fullscreen),
            ),
          ],
        ),
      ],
    );
  }

  Widget feature(VideoPlayerController current, VideoPlayerValue state) {
    return Reveal(
      AiCard(
        tint: amber,
        padding: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CustomPaint(
                painter: const _Lights(),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AiBadge(
                        state.isInitialized
                            ? l.digits(elapsed(state.duration.inSeconds))
                            : l.tr('working'),
                      ),
                      const SizedBox(height: 30),
                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (int i = 0; i < 3; i++) ...[
                              if (i > 0)
                                const Icon(Icons.add, size: 17, color: ice),
                              Reveal(
                                order: 2 + i,
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  constraints: const BoxConstraints(
                                    minWidth: 54,
                                    minHeight: 54,
                                  ),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: AiService.lesson.colors,
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        blurRadius: 24,
                                        color: amber.withValues(alpha: .34),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    l.digits('₹50'),
                                    textAlign: TextAlign.center,
                                    style: aiLabel.copyWith(color: coal),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      Align(
                        alignment: Alignment.centerRight,
                        child: AiBadge(
                          l.tr('savedOffline'),
                          color: const Color(0xff76eeb9),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            aiGap,
            Text(l.tr('lessonTitle'), style: aiTitle),
            const SizedBox(height: 8),
            Text(l.tr('lessonHint'), style: caption),
            aiGap,
            AiAction(
              l.tr('playClip'),
              state.isInitialized ? () => toggle(current) : null,
              icon: Icons.play_arrow_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Widget video(VideoPlayerController current, VideoPlayerValue state) => Center(
    child: AspectRatio(
      aspectRatio: state.aspectRatio,
      child: VideoPlayer(current, key: ObjectKey(current)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final current = player!;
    void back() {
      if (full) {
        setState(() => full = false);
      } else if (watching) {
        if (current.value.isPlaying) unawaited(toggle(current));
        setState(() => watching = false);
      } else {
        Navigator.maybePop(context);
      }
    }

    Widget liveControls() => ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: current,
      builder: (_, value, _) => controls(current, value),
    );
    return PopScope<void>(
      canPop: !full && !watching,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && (full || watching)) back();
      },
      child: Builder(
        builder: (context) {
          final state = current.value;
          final error = failed || state.hasError;
          if (full && !error) {
            return Scaffold(
              backgroundColor: Colors.black,
              body: SafeArea(
                child: Column(
                  children: [
                    Expanded(child: video(current, state)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: liveControls(),
                    ),
                  ],
                ),
              ),
            );
          }
          return AiScaffold(
            AiService.lesson,
            l,
            onBack: back,
            body: SingleChildScrollView(
              key: ValueKey((watching, selected)),
              padding: aiInset,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (watching && !error) ...[
                    AiCard(
                      tint: amber,
                      padding: 10,
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: video(current, state),
                          ),
                          liveControls(),
                        ],
                      ),
                    ),
                    aiGap,
                  ],
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final lang in lessonClips.keys)
                        ChoiceChip(
                          label: Text(lang.label),
                          showCheckmark: false,
                          selected: selected == lang,
                          onSelected: (pick) {
                            if (pick) select(lang);
                          },
                        ),
                    ],
                  ),
                  aiGap,
                  if (error) ...[
                    AiNotice(l.tr('error'), error: true),
                    OutlinedButton(
                      onPressed: () => select(selected),
                      child: Text(l.tr('retry')),
                    ),
                  ] else if (!watching)
                    feature(current, state)
                  else ...[
                    AiCard(
                      tint: amber,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.tr('lessonTitle'), style: aiLabel),
                          aiGap,
                          Text(
                            l.digits('₹50 × 3 = ₹150'),
                            style: aiTitle.copyWith(color: amber),
                          ),
                          aiGap,
                          Text(l.tr('lessonHint'), style: caption),
                        ],
                      ),
                    ),
                    aiGap,
                    AiBadge(l.tr('savedOffline')),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Lights extends CustomPainter {
  const _Lights();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(.32, -.42),
          radius: 1.18,
          colors: [Color(0xff804315), Color(0xff3b290e), Color(0xff18130d)],
        ).createShader(rect),
    );
    final ink = Paint()..color = const Color(0x55ffcb4a);
    for (double y = 9; y < size.height; y += 17) {
      for (double x = 8; x < size.width; x += 17) {
        canvas.drawCircle(Offset(x, y), .85, ink);
      }
    }
  }

  @override
  bool shouldRepaint(_Lights old) => false;
}
