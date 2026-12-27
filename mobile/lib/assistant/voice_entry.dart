import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'assistant_config.dart';
import 'assistant_device.dart';
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_voice.dart';
import 'dictation.dart';

/// Opens from Personal Home or a blank form. Restoring opt-in is local and
/// recording requires a separate affirmative choice on each invocation.
class VoiceEntry {
  const VoiceEntry(
    this.config, {
    this.audio = DeviceVoiceSession.new,
    this.device = AssistantDevice.new,
  });
  final AssistantConfig config;
  final VoiceSession Function() audio;
  final AssistantDevice Function(AssistantConfig) device;
  Future<VoiceProposal?> open(
    BuildContext context,
    AssistantLanguage language,
    bool expense,
  ) => showDialog<VoiceProposal>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _RecordDialog(this, language, expense),
  );
}

class _RecordDialog extends StatefulWidget {
  const _RecordDialog(this.entry, this.language, this.expense);
  final VoiceEntry entry;
  final AssistantLanguage language;
  final bool expense;
  @override
  State<_RecordDialog> createState() => _RecordDialogState();
}

class _RecordDialogState extends State<_RecordDialog>
    with WidgetsBindingObserver {
  late final device = widget.entry.device(widget.entry.config);
  VoiceSession? session;
  Timer? timer;
  VoiceStage stage = VoiceStage.idle;
  bool cancelled = false;
  String? error;
  AssistantLanguage get l => widget.language;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive && stage == VoiceStage.permission)
      return;
    if (!cancelled && mounted) finish();
  }

  void finish([VoiceProposal? proposal]) {
    if (cancelled) return;
    cancel();
    Navigator.of(context).pop(proposal);
  }

  void cancel() {
    if (cancelled) return;
    cancelled = true;
    timer?.cancel();
    device.dispose();
    unawaited(close());
  }

  Future<void> close() async {
    final mic = session;
    session = null;
    try {
      await mic?.close();
    } catch (_) {
      /* Stale audio is removed on next use. */
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cancel();
    super.dispose();
  }

  void fail(String message) {
    if (cancelled) return;
    timer?.cancel();
    unawaited(close());
    setState(() {
      error = message;
      stage = VoiceStage.idle;
    });
  }

  Future<void> record() async {
    if (stage != VoiceStage.idle || cancelled) return;
    setState(() {
      error = null;
      stage = VoiceStage.permission;
    });
    try {
      if (!await device.restore()) {
        fail(l.tr('activateVoice'));
        return;
      }
      if (cancelled) return;
      final mic = session = widget.entry.audio();
      if (mic is DeviceVoiceSession) await DeviceVoiceSession.cleanStaleFiles();
      if (cancelled) return;
      if (!await mic.permission()) {
        fail(l.tr('permission'));
        return;
      }
      if (cancelled) return;
      await mic.start(() {
        if (!cancelled && stage == VoiceStage.recording)
          fail(l.tr('clipError'));
      });
      if (cancelled) return;
      setState(() => stage = VoiceStage.recording);
      timer = Timer(const Duration(seconds: 25), stop);
    } catch (_) {
      fail(l.tr('clipError'));
    }
  }

  Future<void> stop() async {
    if (cancelled || stage != VoiceStage.recording) return;
    timer?.cancel();
    setState(() => stage = VoiceStage.transcribing);
    try {
      final clip = await session!.stop();
      await close();
      if (cancelled) return;
      final proposal = await device.transport.dictate(
        clip,
        l.code,
        expense: widget.expense,
      );
      if (!cancelled) finish(proposal);
    } on AssistantFailure catch (e) {
      fail(
        l.tr(switch (e.code) {
          FailureCode.validation => 'voiceUnclear',
          FailureCode.upstreamBadResponse => 'voiceUnclear',
          FailureCode.rateLimited => 'busy',
          FailureCode.offline => 'offline',
          FailureCode.quotaExhausted => 'quota',
          FailureCode.timeout => 'timeout',
          _ => 'clipError',
        }),
      );
    } catch (_) {
      fail(l.tr('clipError'));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<VoiceProposal>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) cancel();
    },
    child: AlertDialog(
      scrollable: true,
      title: Text(l.tr('voiceEntry')),
      content: Semantics(
        liveRegion: true,
        child: Text(
          [
            l.label,
            if (error != null) error!,
            if (stage == VoiceStage.idle && widget.expense) l.tr('voiceHint'),
            if (stage == VoiceStage.idle && !widget.expense)
              [l.tr('merchant'), l.tr('value'), l.tr('due')].join(' · '),
            l.tr(switch (stage) {
              VoiceStage.idle => 'voiceConsent',
              VoiceStage.recording => 'hearing',
              VoiceStage.transcribing => 'transcribe',
              _ => 'working',
            }),
          ].join('\n\n'),
        ),
      ),
      actions: [
        TextButton(onPressed: () => finish(), child: Text(l.tr('cancel'))),
        if (stage == VoiceStage.idle)
          FilledButton(onPressed: record, child: Text(l.tr('record'))),
        if (stage == VoiceStage.recording)
          FilledButton(onPressed: stop, child: Text(l.tr('stop'))),
      ],
    ),
  );
}
