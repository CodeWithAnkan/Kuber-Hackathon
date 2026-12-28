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
    final next = VideoPlayerController.asset(lessonClips[value]!);
    setState(() {
      selected = value;
      player = next;
      failed = false;
    });
    try {
      await previous?.dispose();
      if (player != next) return;
      await next.initialize().timeout(const Duration(seconds: 12));
    } catch (_) {
      if (mounted && player == next) setState(() => failed = true);
    }
  }

  Future<void> toggle(VideoPlayerController current) async {
    try {
      if (current.value.isPlaying) {
        await current.pause();
      } else {
        if (current.value.isCompleted) await current.seekTo(Duration.zero);
        if (player == current) await current.play();
      }
    } catch (_) {
      if (mounted && player == current) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(player?.dispose());
    player = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    final current = player!;
    return Scaffold(
      appBar: AppBar(title: Text(l.tr('learnKuber'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(l.tr('lessonTitle'), style: heading),
            const SizedBox(height: 8),
            Text(l.tr('lessonHint'), style: caption),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final lang in lessonClips.keys)
                  ChoiceChip(
                    label: Text(lang.label),
                    selected: selected == lang,
                    onSelected: (pick) {
                      if (pick) select(lang);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: current,
              builder: (context, state, _) {
                if (failed || state.hasError)
                  return Column(
                    children: [
                      Text(l.tr('error')),
                      OutlinedButton(
                        onPressed: () => select(selected),
                        child: Text(l.tr('retry')),
                      ),
                    ],
                  );
                if (!state.isInitialized)
                  return AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: l.tr('working'),
                      ),
                    ),
                  );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: state.aspectRatio,
                        child: VideoPlayer(current, key: ObjectKey(current)),
                      ),
                    ),
                    VideoProgressIndicator(
                      current,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      colors: const VideoProgressColors(
                        playedColor: ice,
                        backgroundColor: edge,
                        bufferedColor: silver,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => toggle(current),
                      icon: Icon(
                        state.isPlaying
                            ? Icons.pause
                            : state.isCompleted
                            ? Icons.replay
                            : Icons.play_arrow,
                      ),
                      label: Text(
                        l.tr(
                          state.isPlaying
                              ? 'pause'
                              : state.isCompleted
                              ? 'replayClip'
                              : 'playClip',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'हिन्दी · বাংলা — Sarvam Content Studio',
              style: caption,
            ),
          ],
        ),
      ),
    );
  }
}
