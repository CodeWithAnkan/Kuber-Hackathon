import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart';
import 'assistant_cards.dart';
import 'assistant_config.dart';
import 'assistant_controller.dart';
import 'assistant_models.dart';
import 'assistant_onboarding.dart';
import 'assistant_settings.dart';
import 'assistant_voice.dart';
import 'assistant_widgets.dart';

Future<void> openAssistant(
  BuildContext context,
  AssistantConfig config, {
  required Ledger personalLedger,
  bool settings = false,
}) async {
  final route = MaterialPageRoute<void>(
    allowSnapshotting: false,
    builder: (_) => AssistantScreen(
      config: config,
      personalLedger: personalLedger,
      settings: settings,
    ),
  );
  await Navigator.of(context).push(route);
  await route.completed;
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.config,
    this.personalLedger,
    this.settings = false,
    this.create,
    this.audio,
  }) : assert(personalLedger != null || create != null);
  final AssistantConfig config;
  final Ledger? personalLedger;
  final bool settings;
  final AssistantController Function()? create;
  final VoiceSession Function()? audio;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen>
    with WidgetsBindingObserver {
  late final AssistantController c;
  late final AssistantVoice voice;
  final draft = TextEditingController();
  final scroll = ScrollController();
  final focus = FocusNode();
  late bool settings;
  String? reviewed;
  bool transcript = false;
  String? detected;
  bool retry = false;
  bool get _sending => c.stage == AssistantStage.sending;
  bool get _ready => c.stage == AssistantStage.ready && !voice.busy;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    settings = widget.settings;
    c =
        widget.create?.call() ??
        AssistantController(
          widget.config,
          personalLedger: widget.personalLedger,
        );
    voice = AssistantVoice(c, create: widget.audio ?? DeviceVoiceSession.new);
    if (widget.audio == null) unawaited(DeviceVoiceSession.cleanStaleFiles());
    c.addListener(_changed);
    voice.addListener(_voiceChanged);
    c.load();
  }

  void _changed() {
    if (c.stage == AssistantStage.disabled) {
      settings = false;
      _resetDraft();
      voice.forget();
    }
    setState(() {});
  }

  void _voiceChanged() {
    if ((!voice.busy ? voice.transcript : null) case final Transcript result) {
      transcript = true;
      detected = AssistantLanguage.fromCode(result.languageCode)?.label;
      draft.text = result.transcript;
      voice.transcript = null;
      reviewed = null;
      retry = false;
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    if (state == AppLifecycleState.inactive &&
        voice.stage == VoiceStage.permission)
      return;
    unawaited(voice.cancel());
    voice.forget();
    if (_sending) c.cancel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    voice.removeListener(_voiceChanged);
    voice.dispose();
    c.removeListener(_changed);
    c.dispose();
    draft.dispose();
    scroll.dispose();
    focus.dispose();
    super.dispose();
  }

  void _resetDraft() {
    reviewed = null;
    retry = false;
    transcript = false;
    draft.clear();
    voice.error = null;
  }

  Future<bool> _confirm(String title, String detail, String action) =>
      showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(action),
            ),
          ],
        ),
      ).then((choice) => choice == true);

  Future<void> _clear({bool disable = false}) async {
    if (!await _confirm(
          disable ? 'Disable Kuber AI?' : 'Clear conversation history?',
          disable ? 'Remove this device’s AI history and revoke its session?' : 'Delete all saved questions and replies on this device? Your Personal ledger stays unchanged.',
          disable ? 'Disable' : 'Clear history',
        ) ||
        !mounted)
      return;
    _resetDraft();
    voice.forget();
    if (disable) {
      await c.disable();
    } else {
      await c.clear();
    }
  }

  Future<void> _record() async {
    focus.unfocus();
    if (!await _confirm(
          'Use voice input?',
          'Stop or reach 25 seconds to send this clip to Sarvam Saaras for transcription. Cancel to discard it. Avoid names, account numbers and contact details. A new transcript replaces the current draft. You review it before sending to chat.',
          'Record',
        ) ||
        !mounted ||
        !_ready)
      return;
    await voice.record();
  }

  Future<void> _listen(String text) async {
    focus.unfocus();
    final buffer = StringBuffer();
    for (final character in text.characters) {
      if (buffer.length + character.length > 1000) break;
      buffer.write(character);
    }
    final clip = buffer.toString();
    if (!await _confirm(
          'Listen in ${c.language.label}?',
          'Bulbul v4 Flash uses this ${clip == text ? 'reply' : 'excerpt'} for speech. It may include financial details.\n\n$clip',
          'Play',
        ) ||
        !mounted ||
        !_ready)
      return;
    await voice.listen(clip);
  }

  void _select(String prompt) {
    draft.text = prompt;
    focus.requestFocus();
  }

  void _review() {
    final safe = previewText(draft.text);
    if (safe.trim().isEmpty) return;
    focus.unfocus();
    voice.error = null;
    c.dismissNotice();
    setState(() {
      reviewed = safe;
      retry = false;
    });
  }

  Future<void> _send() async {
    final text = reviewed;
    if (text == null || !_ready) return;
    final sent = await c.send(text);
    if (!mounted || reviewed != text) return;
    setState(() {
      if (sent) {
        _resetDraft();
      } else {
        retry = true;
      }
    });
    if (sent) _latest();
  }

  void _latest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  void _back() {
    if (voice.busy) {
      voice.cancel();
    } else if (_sending) {
      c.cancel();
    } else if (reviewed != null) {
      setState(() => reviewed = null);
    } else if (transcript) {
      setState(_resetDraft);
    } else if (settings) {
      setState(() => settings = false);
      _latest();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (c.stage == AssistantStage.disabled ||
        c.stage == AssistantStage.activating)
      return AssistantOnboarding(c);
    final changing = c.stage == AssistantStage.changing;
    final intercept =
        voice.busy || _sending || settings || transcript || reviewed != null;
    final title = settings
        ? 'AI settings'
        : transcript && reviewed == null && !voice.busy
        ? 'Review transcript'
        : 'Kuber AI';
    return PopScope<void>(
      canPop: !changing && !intercept,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && intercept && !changing) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: changing ? null : _back,
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back),
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (c.active &&
                  !settings &&
                  MediaQuery.textScalerOf(context).scale(12) < 17)
                Text(
                  'Personal · ${c.language.label}',
                  style: caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
          actions: [
            if (_ready && !intercept) ...[
              if (c.exchanges.isNotEmpty)
                IconButton(
                  tooltip: 'Clear history',
                  onPressed: () => _clear(),
                  icon: const Icon(Icons.delete_outline),
                ),
              IconButton(
                tooltip: 'AI settings',
                onPressed: () {
                  focus.unfocus();
                  setState(() => settings = true);
                },
                icon: const Icon(Icons.tune),
              ),
            ],
            if (_sending)
              IconButton(
                tooltip: 'Cancel request',
                onPressed: c.cancel,
                icon: const Icon(Icons.stop_circle_outlined),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _body(changing),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(List<Widget> children, {Key? key}) => ListView(
    key: key,
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    children: children,
  );

  Widget _notice(String message) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Semantics(
      liveRegion: true,
      child: Glass(
        padding: 12,
        child: Row(
          children: [
            const Icon(Icons.info_outline, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: ice, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _body(bool changing) {
    if (changing || c.stage == AssistantStage.loading)
      return const Center(child: CircularProgressIndicator());
    if (c.stage == AssistantStage.unavailable)
      return _page([
        if (c.notice != null) _notice(c.notice!),
        OutlinedButton(
          onPressed: c.load,
          child: const Text('Retry secure storage'),
        ),
      ]);
    if (voice.busy) return VoicePanel(voice);
    if (settings)
      return _page([
        if (c.notice != null) _notice(c.notice!),
        AssistantSettings(
          c,
          clear: () => _clear(),
          disable: () => _clear(disable: true),
        ),
        const SizedBox(height: 18),
        FilledButton(onPressed: _back, child: const Text('Open chat')),
      ]);
    if (c.consent case final snapshot?) return _permission(snapshot);
    if (_sending)
      return _page([
        UserBubble(c.pendingQuestion!),
        const Glass(
          child: Column(
            children: [
              LinearProgressIndicator(semanticsLabel: 'Waiting for Kuber AI'),
              SizedBox(height: 14),
              Text('Preparing your reply…', style: caption),
            ],
          ),
        ),
        TextButton(onPressed: c.cancel, child: const Text('Cancel request')),
      ]);
    if (reviewed case final message?)
      return _page([
        if (c.notice != null) _notice(c.notice!),
        Text(
          transcript ? 'Review transcript' : 'Review message',
          style: heading,
        ),
        const SizedBox(height: 12),
        Glass(
          child: SelectableText(
            message,
            style: const TextStyle(color: ice, height: 1.5),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Only this text goes to Sarvam AI. Check for names, phone numbers and account details. Masking can miss them.',
          style: caption,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: c.coolingDown ? null : _send,
          icon: const Icon(Icons.arrow_upward),
          label: Text(
            retry
                ? 'Retry'
                : transcript
                ? 'Confirm & send'
                : 'Send',
          ),
        ),
        TextButton(
          onPressed: () {
            setState(() => reviewed = null);
            focus.requestFocus();
          },
          child: const Text('Edit message'),
        ),
      ]);
    if (transcript)
      return _page([
        if ((voice.error ?? c.notice) case final String error) _notice(error),
        const Text(
          'Saaras v4 · Check names and amounts before sending.',
          style: caption,
        ),
        const SizedBox(height: 14),
        _field(expanded: true),
        Text(
          '${elapsed(voice.seconds)} · ${detected ?? 'Language not detected'}',
          style: caption,
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: _review, child: const Text('Review message')),
        OutlinedButton.icon(
          onPressed: c.coolingDown ? null : _record,
          icon: const Icon(Icons.mic),
          label: const Text('Record again'),
        ),
        TextButton(onPressed: _back, child: const Text('Cancel')),
      ]);
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          Expanded(child: _conversation()),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * .68),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Column(
                  children: [
                    if ((voice.error ?? c.notice) case final String error)
                      _notice(error),
                    _composer(box.maxHeight),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _conversation() {
    if (c.exchanges.isEmpty) return _page([AssistantWelcome(c, _select)]);
    return ListView.builder(
      controller: scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: c.exchanges.length + 1,
      itemBuilder: (context, index) {
        if (index == 0)
          return const Text(
            'Each question starts fresh. Check AI suggestions before acting.',
            style: caption,
          );
        final row = c.exchanges[c.exchanges.length - index];
        return Column(
          key: ValueKey(row.turnId),
          children: [
            UserBubble(row.question),
            ReplyCard(
              row.answer,
              listen: c.coolingDown ? null : () => _listen(row.answer),
              reuse: () => _select(row.question),
              cards: [
                for (final summary
                    in c.summaries[row.turnId] ?? const <ConsentSnapshot>[])
                  FinancialCard(summary),
                for (final batch
                    in c.drafts[row.turnId] ?? const <DraftBatch>[])
                  DraftCard(batch),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _permission(ConsentSnapshot snapshot) => SingleChildScrollView(
    key: ValueKey(snapshot),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.pendingQuestion case final question?) UserBubble(question),
        Glass(
          radius: 24,
          padding: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.verified_user_outlined, size: 34),
              const SizedBox(height: 12),
              const Text(
                'You’re in control',
                style: heading,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Share this Personal summary with Sarvam AI for this question? It may be included again during this reply. Individual records stay on your device.',
                style: caption,
              ),
              const SizedBox(height: 16),
              FinancialCard(snapshot, preview: true),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => c.decide(snapshot, true),
                child: const Text('Allow once'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => c.decide(snapshot, false),
                child: const Text('Don’t allow'),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _field({bool expanded = false, int lines = 5}) => TextField(
    controller: draft,
    focusNode: focus,
    keyboardType: TextInputType.multiline,
    textInputAction: TextInputAction.newline,
    obscureText: false,
    autofillHints: null,
    autocorrect: true,
    enableSuggestions: true,
    enableIMEPersonalizedLearning: false,
    minLines: expanded ? 4 : 1,
    maxLines: expanded ? 9 : lines,
    maxLength: 2000,
    decoration: InputDecoration(
      hintText: 'Ask Kuber AI',
      counterText: expanded ? null : '',
      filled: expanded,
      border: expanded ? null : InputBorder.none,
      enabledBorder: expanded ? null : InputBorder.none,
      focusedBorder: expanded ? null : InputBorder.none,
    ),
  );

  Widget _composer(double height) => Glass(
    padding: 4,
    radius: 28,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: _field(lines: height < 280 ? 2 : 5)),
        IconButton(
          tooltip: 'Voice input',
          onPressed: c.coolingDown ? null : _record,
          icon: const Icon(Icons.mic_none),
        ),
        ValueListenableBuilder(
          valueListenable: draft,
          builder: (context, value, _) => IconButton.filled(
            tooltip: 'Review message',
            onPressed: previewText(value.text).trim().isEmpty ? null : _review,
            icon: const Icon(Icons.arrow_upward),
          ),
        ),
      ],
    ),
  );
}
