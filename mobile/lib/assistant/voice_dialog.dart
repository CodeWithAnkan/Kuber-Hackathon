import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import 'assistant_config.dart';
import 'assistant_strings.dart';
import 'assistant_voice.dart';
import 'assistant_widgets.dart' show elapsed;
import 'sarvam_models.dart';
import 'voice_meter.dart';

/// Keep consent, recording and playback on a single route. Back discards an
/// active clip immediately, without waiting for the exit animation.
class AssistantAudioDialog extends StatefulWidget {
  const AssistantAudioDialog(this.voice, this.language, {super.key, this.clip});
  final AssistantVoice voice;
  final AssistantLanguage language;
  final String? clip;

  @override
  State<AssistantAudioDialog> createState() => _AssistantAudioDialogState();
}

class _AssistantAudioDialogState extends State<AssistantAudioDialog> {
  AssistantVoice get voice => widget.voice;
  bool closing = false;
  @override
  void initState() {
    super.initState();
    voice.addListener(_refresh);
  }

  void _refresh() {
    if (closing) return;
    if (!voice.busy) {
      _close();
    } else {
      setState(() {});
    }
  }

  void _close() {
    if (closing) return;
    closing = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    voice.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) {
        closing = true;
        if (voice.busy) unawaited(voice.cancel());
      }
    },
    child: widget.clip == null
        ? RecordDialog(
            language: widget.language,
            autoDetect: voice.chat.detect,
            stage: voice.stage,
            seconds: voice.seconds,
            levels: voice.levels,
            onRecord: voice.record,
            onStop: voice.transcribe,
            onCancel: _close,
          )
        : _Player(voice, widget.language, widget.clip!, _close),
  );
}

const _body = TextStyle(color: Color(0xffc6c8c9), fontSize: 13, height: 1.45);
const _numbers = TextStyle(
  color: ivory,
  fontFeatures: [FontFeature.tabularFigures()],
  fontWeight: FontWeight.w600,
);

class _VoiceFrame extends StatelessWidget {
  const _VoiceFrame({
    super.key,
    required this.product,
    required this.role,
    required this.color,
    required this.language,
    required this.content,
    required this.onClose,
    this.primary,
    this.action,
    this.icon,
    this.stop = false,
  });
  final String product, role;
  final AssistantLanguage language;
  final Color color;
  final List<Widget> content;
  final VoidCallback onClose;
  final VoidCallback? primary;
  final String? action;
  final IconData? icon;
  final bool stop;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 350;
    return Dialog(
      backgroundColor: const Color(0xff191b1b),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: edge),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      constraints: const BoxConstraints(maxWidth: 430),
      child: Padding(
        padding: EdgeInsets.all(compact ? 16 : 22),
        child: LayoutBuilder(
          builder: (context, box) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        role,
                        style: TextStyle(
                          color: color,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .25,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Semantics(
                        header: true,
                        child: Text(
                          product,
                          style: const TextStyle(
                            color: ivory,
                            fontSize: 26,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      ...content,
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .42),
                child: SingleChildScrollView(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 6,
                    spacing: 8,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: ivory,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: onClose,
                        child: Text(language.tr(stop ? 'stop' : 'cancel')),
                      ),
                      if (primary != null)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(110, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            shape: const StadiumBorder(),
                            foregroundColor: coal,
                            backgroundColor: color,
                          ),
                          onPressed: primary,
                          icon: Icon(icon, size: 21),
                          label: Text(action!, textAlign: TextAlign.center),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xff0f1111),
      borderRadius: BorderRadius.circular(17),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status(this.label, this.color, {this.busy = false});
  final String label;
  final Color color;
  final bool busy;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      children: [
        Text(
          label,
          style: _body.copyWith(color: color, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
        if (busy && !MediaQuery.disableAnimationsOf(context)) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(
            color: color,
            backgroundColor: edge,
            minHeight: 2,
          ),
        ],
      ],
    ),
  );
}

class RecordDialog extends StatelessWidget {
  const RecordDialog({
    super.key,
    required this.language,
    required this.stage,
    required this.seconds,
    required this.levels,
    required this.onRecord,
    required this.onStop,
    required this.onCancel,
    this.expense,
    this.error,
    this.autoDetect = false,
  });
  final AssistantLanguage language;
  final VoiceStage stage;
  final int seconds;
  final Stream<double>? levels;
  final VoidCallback onRecord, onStop, onCancel;
  final bool? expense;
  final bool autoDetect;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l = language;
    final dictate = expense != null;
    final idle = stage == VoiceStage.idle;
    final recording = stage == VoiceStage.recording;
    final color = dictate ? copper : sage;
    final languageLabel = autoDetect
        ? (l.index == 0 ? 'Auto-detect' : l.tr('languageVoice'))
        : l.label;
    final remaining = recording
        ? (recordingLimit - seconds).clamp(0, recordingLimit)
        : recordingLimit;
    return _VoiceFrame(
      key: ValueKey(stage),
      product: dictate ? 'Sarvam Dictate' : 'Saaras v4',
      role: l.tr(dictate ? 'voiceEntry' : 'speechToText'),
      color: color,
      language: l,
      content: [
        if (error != null) ...[
          _Status(error!, const Color(0xffffb4b4)),
          const SizedBox(height: 12),
        ],
        _Panel([
          if (idle || recording) ...[
            RecordingMeter(
              levels: recording ? levels : null,
              remaining: remaining / recordingLimit,
              color: color,
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                if (recording)
                  _Status(l.tr('hearing'), color)
                else
                  Text(languageLabel, style: _body),
                Text(
                  l.digits(elapsed(remaining)),
                  style: _numbers.copyWith(fontSize: 18),
                ),
              ],
            ),
          ] else ...[
            Icon(
              stage == VoiceStage.permission
                  ? Icons.mic_none_rounded
                  : dictate
                  ? Icons.receipt_long_outlined
                  : Icons.notes_rounded,
              color: color,
              size: 32,
            ),
            const SizedBox(height: 10),
            _Status(
              l.tr(
                stage == VoiceStage.transcribing
                    ? (dictate ? 'drafting' : 'transcribe')
                    : 'working',
              ),
              color,
              busy: true,
            ),
          ],
          if (dictate && idle && error == null) ...[
            const Divider(color: edge, height: 24),
            _DraftExample(l, expense!),
          ],
        ]),
        if (idle || recording) ...[
          const SizedBox(height: 14),
          if (dictate)
            Text(
              expense!
                  ? l.tr('voiceHint')
                  : [l.tr('merchant'), l.tr('value'), l.tr('due')].join(' · '),
              style: _body.copyWith(color: ivory, fontWeight: FontWeight.w600),
            ),
          if (idle) ...[
            if (dictate) const SizedBox(height: 8),
            Text(l.tr(dictate ? 'voiceConsent' : 'mic'), style: _body),
          ] else if (!dictate)
            Text('$languageLabel · ${l.tr('review')}', style: _body),
        ],
      ],
      onClose: onCancel,
      primary: idle
          ? onRecord
          : recording
          ? onStop
          : null,
      action: l.tr(recording ? 'stop' : 'record'),
      icon: recording ? Icons.stop_rounded : Icons.mic_rounded,
    );
  }
}

class _DraftExample extends StatelessWidget {
  const _DraftExample(this.l, this.expense);
  final AssistantLanguage l;
  final bool expense;
  @override
  Widget build(BuildContext context) {
    final date = l.tr(expense ? 'today' : 'tomorrow');
    final rows = expense
        ? [
            (l.tr('groceries'), l.digits('₹450')),
            (l.tr('dining'), l.digits('₹120')),
          ]
        : [(l.tr('utilities'), l.digits('₹820'))];
    final spoken = rows.map((r) => '${r.$1} ${r.$2}').join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.tr('example'),
          style: caption.copyWith(color: copper, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text('“$date, $spoken”', style: _body),
        for (final (name, amount) in rows) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.subdirectory_arrow_right_rounded,
                color: copper,
                size: 19,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xff20342d),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        name,
                        style: _body.copyWith(
                          color: ivory,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(date, style: caption.copyWith(color: sage)),
                      Text(amount, style: _numbers),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Player extends StatefulWidget {
  const _Player(this.voice, this.language, this.clip, this.close);
  final AssistantVoice voice;
  final AssistantLanguage language;
  final String clip;
  final VoidCallback close;
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final l = widget.language;
    final voice = widget.voice;
    final stage = voice.stage;
    final idle = stage == VoiceStage.idle;
    final paused = stage == VoiceStage.paused;
    final playing = paused || stage == VoiceStage.playing;
    return _VoiceFrame(
      product: 'Bulbul v4 Flash',
      role: '${l.tr('textToSpeech')} · ${l.label}',
      color: gold,
      language: idle ? l : voice.chat.language,
      content: [
        _Panel([
          const Icon(Icons.headphones_outlined, color: gold, size: 36),
          const SizedBox(height: 12),
          if (playing)
            _Timeline(voice, l)
          else if (idle)
            const VoiceWave(
              bars: [
                ...sampleWave,
                ...sampleWave,
                ...sampleWave,
                ...sampleWave,
              ],
              color: Color(0xff9a8969),
              height: 40,
            )
          else
            _Status(
              voice.chat.language.tr(
                stage == VoiceStage.stopping ? 'working' : 'audio',
              ),
              gold,
              busy: true,
            ),
          if (playing)
            _Status(
              voice.chat.language.tr(paused ? 'paused' : 'playing'),
              gold,
            ),
        ]),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                widget.clip,
                style: _body.copyWith(fontSize: 15, color: ivory),
                maxLines: expanded ? null : 3,
                overflow: expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              tooltip: expanded
                  ? MaterialLocalizations.of(context).expandedIconTapHint
                  : MaterialLocalizations.of(context).collapsedIconTapHint,
              onPressed: () => setState(() => expanded = !expanded),
              icon: Icon(
                expanded ? Icons.expand_less : Icons.expand_more,
                color: gold,
              ),
            ),
          ],
        ),
        if (idle) ...[
          const Divider(height: 26, color: edge),
          Text(l.tr('speak'), style: _body),
        ],
      ],
      onClose: widget.close,
      stop: playing,
      primary: idle
          ? () => voice.listen(widget.clip, code: l.code)
          : playing
          ? voice.togglePause
          : null,
      action: idle
          ? (l.index == 0 ? 'Play' : l.tr('listen'))
          : voice.chat.language.tr(paused ? 'resume' : 'pause'),
      icon: idle || paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.voice, this.language);
  final AssistantVoice voice;
  final AssistantLanguage language;

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
    stream: voice.positions,
    builder: (context, snapshot) {
      final at = snapshot.data ?? Duration.zero;
      final total = voice.duration.inMilliseconds;
      final value = total > 0
          ? (at.inMilliseconds / total).clamp(0.0, 1.0)
          : 0.0;
      String time(int seconds) => language.digits(elapsed(seconds));
      return Column(
        children: [
          VoiceWave(
            bars: voice.peaks,
            color: gold,
            progress: value,
            height: 54,
          ),
          Slider(
            padding: const EdgeInsets.symmetric(vertical: 22),
            activeColor: gold,
            inactiveColor: edge,
            value: value,
            onChanged: total > 0 ? voice.seek : null,
            semanticFormatterCallback: (v) => time((total * v / 1000).round()),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(time(at.inSeconds), style: _numbers),
              Text(
                total > 0 ? time(voice.duration.inSeconds) : '—',
                style: _numbers.copyWith(color: silver),
              ),
            ],
          ),
        ],
        crossAxisAlignment: CrossAxisAlignment.stretch,
      );
    },
  );
}
