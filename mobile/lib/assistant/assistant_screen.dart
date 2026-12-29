import 'ai_theme.dart';
import 'ai_motion.dart';
import 'personal_language.dart';
import 'document_screen.dart';
import 'savings_lesson.dart';
import 'savings_challenge.dart';
import 'savings_companion.dart';
import 'assistant_strings.dart';
import 'assistant_response.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../carbon.dart';
import '../ledger.dart';
import 'assistant_cards.dart';
import 'insights_screen.dart';
import 'assistant_config.dart';
import 'assistant_controller.dart';
import 'assistant_models.dart';
import 'assistant_onboarding.dart';
import 'assistant_settings.dart';
import 'assistant_voice.dart';
import 'assistant_widgets.dart';
import 'sarvam_models.dart';
import 'voice_dialog.dart';

Future<void> openAssistant(
  BuildContext context,
  AssistantConfig config, {
  required Ledger personalLedger,
  bool settings = false,
  AiService service = AiService.assistant,
}) async {
  final route = aiRoute<void>(switch (service) {
    AiService.lesson => SavingsLesson(language: context.personal),
    AiService.planner => SavingsChallengeScreen(language: context.personal),
    _ => AssistantScreen(
      config: config,
      personalLedger: personalLedger,
      settings: settings,
      service: service,
    ),
  });
  await Navigator.of(context).push(route);
  await route.completed;
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.config,
    this.personalLedger,
    this.settings = false,
    this.service = AiService.assistant,
    this.create,
    this.audio,
  }) : assert(personalLedger != null || create != null);
  final AssistantConfig config;
  final Ledger? personalLedger;
  final bool settings;
  final AiService service;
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
  late AiService service = widget.service;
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
              child: Text(c.language.tr('cancel')),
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
          c.language != AssistantLanguage.english
              ? c.language.tr(disable ? 'disable' : 'clearHistory')
              : disable
              ? 'Disable Kuber AI?'
              : 'Clear conversation history?',
          c.language != AssistantLanguage.english
              ? c.language.tr('clearDetail')
              : disable
              ? 'Remove this device’s AI history and revoke its session?'
              : 'Delete all saved questions and replies on this device? Your Personal ledger stays unchanged.',
          c.language != AssistantLanguage.english
              ? c.language.tr(disable ? 'disable' : 'clearHistory')
              : disable
              ? 'Disable'
              : 'Clear history',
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

  Future<void> _audio(AssistantLanguage lang, {String? clip}) async {
    if (!_ready || c.coolingDown) return;
    focus.unfocus();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AssistantAudioDialog(voice, lang, clip: clip),
    );
  }

  Future<void> _record() => _audio(c.language);

  Future<void> _listen(String text, AssistantLanguage lang) async {
    final buffer = StringBuffer();
    for (final character in text.characters) {
      if (buffer.length + character.length > 1000) break;
      buffer.write(character);
    }
    if (buffer.isNotEmpty) await _audio(lang, clip: buffer.toString());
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
    if (!safe.contains('[private]')) unawaited(_send(original: draft.text));
  }

  Future<void> _send({String? original}) async {
    final text = reviewed;
    if (text == null || !_ready) return;
    final sent = await c.send(original ?? text);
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

  InsightsScreen _insights({bool direct = false}) => InsightsScreen(
    analysis: service == AiService.analysis,
    canOpenChat: draft.text.isEmpty,
    onChat: direct
        ? (question) {
            setState(() => service = AiService.assistant);
            _select(question);
          }
        : null,
    ledger: c.personalLedger!,
    language: c.language,
    transport: c.device.transport,
    excluded: Set.unmodifiable(c.excluded),
    now: c.device.now,
  );

  Future<void> _language() async {
    focus.unfocus();
    final choice = await showModalBottomSheet<AssistantLanguage>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xff191b1b),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          children: [
            Text(c.language.tr('language'), style: heading),
            const SizedBox(height: 14),
            MayuraNote(c.language),
            const Divider(height: 26, color: edge),
            for (final lang in AssistantLanguage.values)
              ListTile(
                selected: c.language == lang,
                selectedColor: sage,
                selectedTileColor: const Color(0xff20342d),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(lang.label),
                trailing: c.language == lang ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, lang),
              ),
          ],
        ),
      ),
    );
    if (mounted && choice != null && choice != c.language)
      await c.setLanguage(choice);
  }

  @override
  Widget build(BuildContext context) {
    final l = c.language;
    if (c.stage == AssistantStage.disabled ||
        c.stage == AssistantStage.activating)
      return AssistantOnboarding(c);
    if (c.stage == AssistantStage.ready) {
      switch (service) {
        case AiService.prism:
        case AiService.analysis:
          return _insights(direct: true);
        case AiService.coach:
          return CoachScreen(language: l, transport: c.device.transport);
        case AiService.document:
          return DocumentScreen(
            ledger: c.personalLedger!,
            language: l,
            transport: c.device.transport,
          );
        default:
          break;
      }
    }
    final changing = c.stage == AssistantStage.changing;
    final intercept =
        voice.busy || _sending || settings || transcript || reviewed != null;
    final title = settings
        ? (l.index == 0 ? 'AI settings' : l.tr('settings'))
        : transcript && reviewed == null && !voice.busy
        ? (l.index == 0 ? 'Review transcript' : l.tr('edit'))
        : service.title(l);
    return PopScope<void>(
      canPop: !changing && !intercept,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && intercept && !changing) _back();
      },
      child: AiScaffold(
        service,
        l,
        title: title,
        subtitle: service != AiService.assistant
            ? null
            : transcript && reviewed == null
            ? 'Saaras v4 · ${l.tr('speechToText')}'
            : 'Sarvam 105B · ${l.label}',
        onBack: changing ? () {} : _back,
        actions: [
          if (_ready && !intercept) ...[
            IconButton(
              tooltip: l.tr('language'),
              icon: const Icon(Icons.translate, size: 20),
              onPressed: _language,
            ),
            if (c.personalLedger != null)
              IconButton(
                tooltip: l.tr('insights'),
                icon: const Icon(Icons.insights, size: 20),
                onPressed: () async {
                  focus.unfocus();
                  final question = await Navigator.of(context)
                      .push(aiRoute<String>(_insights()));
                  if (mounted && question != null && draft.text.isEmpty)
                    _select(question);
                },
              ),
            if (c.exchanges.isNotEmpty)
              IconButton(
                tooltip: l.index == 0 ? 'Clear history' : l.tr('clearHistory'),
                onPressed: () => _clear(),
                icon: const Icon(Icons.delete_outline, size: 20),
              ),
            IconButton.filledTonal(
              tooltip: l.index == 0 ? 'AI settings' : l.tr('settings'),
              onPressed: () {
                focus.unfocus();
                setState(() => settings = true);
              },
              icon: const Icon(Icons.tune, size: 20),
            ),
          ],
          if (_sending)
            IconButton(
              tooltip: l.index == 0 ? 'Cancel request' : l.tr('cancel'),
              onPressed: c.cancel,
              icon: const Icon(Icons.stop_circle_outlined),
            ),
        ],
        body: _body(changing),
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
    child: AiNotice(
      c.language.index == 0 || scriptOf(message) != null
          ? message
          : c.language.tr('error'),
      error: true,
    ),
  );

  Widget _body(bool changing) {
    if (changing || c.stage == AssistantStage.loading) return const AiWave();
    if (c.stage == AssistantStage.unavailable)
      return _page([
        if (c.notice != null) _notice(c.notice!),
        OutlinedButton(
          onPressed: c.load,
          child: Text(
            c.language == AssistantLanguage.english
                ? 'Retry secure storage'
                : c.language.tr('retry'),
          ),
        ),
      ]);
    if (settings)
      return _page([
        if (c.notice != null) _notice(c.notice!),
        AssistantSettings(
          c,
          clear: () => _clear(),
          disable: () => _clear(disable: true),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _back,
          child: Text(
            c.language == AssistantLanguage.english
                ? 'Open chat'
                : c.language.tr('ask'),
          ),
        ),
      ]);
    if (c.consent case final snapshot?) return _permission(snapshot);
    if (_sending)
      return _page([
        UserBubble(c.pendingQuestion!),
        AiCard(
          tint: AiService.assistant.accent,
          child: Column(
            children: [
              const AiWave(),
              aiGap,
              Semantics(
                liveRegion: true,
                child: Text(
                  c.translating
                      ? 'Mayura v1 · ${c.language.tr('translating')}'
                      : c.language.tr('wait'),
                  style: caption.copyWith(color: c.translating ? gold : silver),
                ),
              ),
            ],
          ),
        ),
        TextButton(onPressed: c.cancel, child: Text(c.language.tr('cancel'))),
      ]);
    if (reviewed case final message?)
      return _page([
        if (c.notice != null) _notice(c.notice!),
        Text(
          c.language != AssistantLanguage.english
              ? c.language.tr('review')
              : transcript
              ? 'Review transcript'
              : 'Review message',
          style: heading,
        ),
        const SizedBox(height: 12),
        AiCard(
          child: SelectableText(
            message,
            style: const TextStyle(color: ice, height: 1.5),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          c.language != AssistantLanguage.english ? c.language.tr('footer') : 'Only this text goes to Sarvam AI. Check for names, phone numbers and account details. Masking can miss them.',
          style: caption,
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: c.coolingDown ? null : _send,
          icon: const Icon(Icons.arrow_upward),
          label: Text(
            c.language != AssistantLanguage.english
                ? (retry ? c.language.tr('retry') : c.language.tr('send'))
                : retry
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
          child: Text(
            c.language == AssistantLanguage.english
                ? 'Edit message'
                : c.language.tr('edit'),
          ),
        ),
      ]);
    if (transcript)
      return _page([
        if ((voice.error ?? c.notice) case final String error) _notice(error),
        Text(c.language.tr('review'), style: caption),
        const SizedBox(height: 14),
        _field(expanded: true),
        Text(
          '${elapsed(voice.seconds)} · ${detected ?? (c.language.index == 0 ? 'Language not detected' : '—')}',
          style: caption,
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: _review, child: Text(c.language.tr('send'))),
        OutlinedButton.icon(
          onPressed: c.coolingDown ? null : _record,
          icon: const Icon(Icons.mic),
          label: Text(
            c.language == AssistantLanguage.english
                ? 'Record again'
                : c.language.tr('record'),
          ),
        ),
        TextButton(onPressed: _back, child: Text(c.language.tr('cancel'))),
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
    if (c.exchanges.isEmpty)
      return _page([
        AssistantWelcome(c, _select),
        const SizedBox(height: 12),
        Text(c.language.tr('footer'), style: caption),
      ]);
    return ListView.builder(
      controller: scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: c.exchanges.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return Text(c.language.tr('footer'), style: caption);
        final row = c.exchanges[c.exchanges.length - index];
        return Reveal(
          key: ValueKey(row.turnId),
          Column(
            children: [
              UserBubble(row.question),
              ReplyCard(
                row.answer,
                listenLabel: row.content.language.tr('listen'),
                listen: c.coolingDown
                    ? null
                    : () => _listen(
                        row.content.speech(row.answer),
                        row.content.language,
                      ),
                reuse: row.content.draft == null
                    ? () => _select(row.question)
                    : null,
                cards: [
                  for (final report in row.content.reports)
                    FinancialCard(report, row.content.language),
                  if (row.content.draft != null) DraftCard(row, c),
                ],
              ),
            ],
          ),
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
        AiCard(
          radius: 24,
          padding: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.verified_user_outlined, size: 34),
              const SizedBox(height: 12),
              Text(c.activeLanguage.tr('share'), style: heading),
              Text(c.activeLanguage.tr('retained'), style: caption),
              const SizedBox(height: 16),
              FinancialCard(Report.from(snapshot), c.activeLanguage),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => c.decide(snapshot, true),
                child: Text(c.activeLanguage.tr('allow')),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => c.decide(snapshot, false),
                child: Text(c.activeLanguage.tr('deny')),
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
      hintText: c.language.tr('ask'),
      hintMaxLines: 3,
      counterText: expanded ? null : '',
      filled: expanded,
      border: expanded ? null : InputBorder.none,
      enabledBorder: expanded ? null : InputBorder.none,
      focusedBorder: expanded ? null : InputBorder.none,
    ),
  );

  Widget _composer(double height) => AiCard(
    padding: 4,
    radius: 28,
    tint: AiService.assistant.accent,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: _field(lines: height < 280 ? 2 : 5)),
        IconButton(
          tooltip: c.language == AssistantLanguage.english
              ? 'Voice input'
              : c.language.tr('record'),
          onPressed: c.coolingDown ? null : _record,
          style: IconButton.styleFrom(backgroundColor: Colors.white10),
          icon: const Icon(Icons.mic_none),
        ),
        ValueListenableBuilder(
          valueListenable: draft,
          builder: (context, value, _) => IconButton.filled(
            tooltip: c.language.tr('send'),
            onPressed: previewText(value.text).trim().isEmpty ? null : _review,
            icon: const Icon(Icons.arrow_upward),
          ),
        ),
      ],
    ),
  );
}
