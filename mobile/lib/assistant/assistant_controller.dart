import 'assistant_strings.dart';
import 'assistant_intent.dart';
import 'purchase_calendar.dart' show purchaseCalendar, todayWords;
import 'insights.dart';
import 'assistant_response.dart';

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ledger.dart';
import 'assistant_history.dart';
import 'assistant_ledger.dart';
import 'assistant_tools.dart';
import 'assistant_config.dart';
import 'assistant_device.dart';
import 'assistant_models.dart';
import 'assistant_preferences.dart';

enum AssistantStage {
  loading,
  disabled,
  activating,
  ready,
  sending,
  changing,
  unavailable,
}

class AssistantController extends ChangeNotifier {
  AssistantController(
    this.config, {
    AssistantDevice? device,
    this.personalLedger,
    AssistantPreferences? preferences,
  }) : device = device ?? AssistantDevice(config),
       _preferences =
           preferences ?? AssistantPreferences(SharedPreferencesAsync());

  final AssistantConfig config;
  final AssistantDevice device;
  final AssistantPreferences _preferences;
  int _generation = 0;
  bool _disposed = false;

  AssistantStage stage = AssistantStage.loading;
  AssistantLanguage language = AssistantLanguage.english;
  bool detect = true;
  bool autoReply = true;
  AssistantLanguage get activeLanguage => autoReply && pendingQuestion != null
      ? detectedLanguage(pendingQuestion!, language)
      : language;
  final excluded = <String>{};
  Future<void> setAutoReply(bool value) => _preference(() async {
    await _preferences.autoReply(value);
    autoReply = value;
  });
  void exclude(String key, bool value) {
    if (value) {
      excluded.add(key);
    } else {
      excluded.remove(key);
    }
    notifyListeners();
  }

  final Ledger? personalLedger;
  List<LocalExchange> exchanges = const [];
  String? get question => exchanges.lastOrNull?.question;
  String? get answer => exchanges.lastOrNull?.answer;
  String? notice, pendingQuestion;
  ConsentSnapshot? consent;
  Completer<bool>? _decision;
  PersonalAssistantTools? _tools;
  Timer? _deadline;
  final summaries = <String, List<ConsentSnapshot>>{};
  final drafts = <String, List<DraftBatch>>{};
  DateTime? retryAt;
  bool get coolingDown => retryAt?.isAfter(DateTime.now()) ?? false;
  Timer? _cooldown;
  void noteFailure(Object error) {
    if (_disposed) return;
    if (error case AssistantFailure(retryAfter: final wait?)) {
      retryAt = DateTime.now().add(wait);
      _cooldown?.cancel();
      _cooldown = Timer(wait, () {
        retryAt = null;
        if (!_disposed) notifyListeners();
      });
    }
    _show(stage, _failure(error));
  }

  void dismissNotice() => _show(stage);
  Future<void> _restoreHistory() async {
    try {
      exchanges = await device.history.load();
      for (final row in exchanges) {
        final d = row.content.draft;
        if (d == null) continue;
        drafts[row.turnId] = [d];
        if (d.state == DraftState.confirming && personalLedger != null) {
          final saved = await d.persisted(personalLedger!);
          await _update(
            row,
            d.revise(status: saved ? DraftState.committed : DraftState.editing),
          );
        }
      }
      _show(AssistantStage.ready);
    } catch (_) {
      _show(
        AssistantStage.ready,
        language.index == 0
            ? 'Could not load saved conversations.'
            : language.tr('historyError'),
      );
    }
  }

  bool get active =>
      stage == AssistantStage.ready || stage == AssistantStage.sending;
  bool get enabled => active;

  void _show(AssistantStage next, [String? message]) {
    if (_disposed) return;
    stage = next;
    notice = message;
    notifyListeners();
  }

  bool _cleanupPending = false;

  Future<void> load() async {
    if (_cleanupPending) {
      await disable();
      return;
    }
    if (stage != AssistantStage.loading && stage != AssistantStage.unavailable)
      return;
    _show(AssistantStage.loading);
    try {
      language = await _preferences.language();
      autoReply = await _preferences.automaticReply();
      detect = await _preferences.detect();
      if (_disposed) return;
      final restored = await device.restore();
      if (restored) {
        await _restoreHistory();
      } else {
        _show(AssistantStage.disabled);
      }
    } catch (_) {
      _show(
        AssistantStage.unavailable,
        language.index == 0
            ? 'Secure storage is unavailable. Try again to access Kuber AI.'
            : language.tr('storage'),
      );
    }
  }

  Future<void> enable({required bool consentGranted}) async {
    if (coolingDown || !consentGranted || stage != AssistantStage.disabled)
      return;
    _show(AssistantStage.activating);
    try {
      await device.activate(consentGranted: consentGranted);
      await _restoreHistory();
    } catch (failure) {
      stage = AssistantStage.disabled;
      noteFailure(failure);
    }
  }

  Future<void> disable() async {
    if (!active && !_cleanupPending) return;
    _interrupt();
    _forget();
    _show(AssistantStage.changing);
    try {
      final revoked = await device.disable();
      _cleanupPending = false;
      _show(
        AssistantStage.disabled,
        revoked
            ? null
            : language.index == 0
            ? 'Cleared on this device. Remote revocation failed. Access expires within 15 minutes.'
            : language.tr('revocation'),
      );
    } catch (_) {
      _cleanupPending = true;
      _show(
        AssistantStage.unavailable,
        language.index == 0
            ? 'Secure storage cleanup failed. Retry before leaving.'
            : language.tr('storage'),
      );
    }
  }

  Future<void> setLanguage(AssistantLanguage next) async {
    if (stage != AssistantStage.ready && stage != AssistantStage.disabled)
      return;
    await _preference(() async {
      await _preferences.select(next);
      await _preferences.autoReply(false);
      autoReply = false;
      language = next;
    });
  }

  Future<void> setDetection(bool value) async {
    if (!enabled || stage == AssistantStage.sending) return;
    await _preference(() async {
      await _preferences.autoDetect(value);
      detect = value;
    });
  }

  Future<void> _preference(Future<void> Function() save) async {
    try {
      await save();
      if (!_disposed) notifyListeners();
    } catch (_) {
      if (!_disposed)
        _show(
          stage,
          language.index == 0
              ? 'Could not save this preference.'
              : language.tr('failed'),
        );
    }
  }

  bool _translating = false;
  bool get translating => _translating;

  void _interrupt() {
    _translating = false;
    _generation++;
    _deadline?.cancel();
    _tools?.discard();
    _tools = null;
    _decision?.complete(false);
    _decision = null;
    consent = null;
    pendingQuestion = null;
    if (device.enabled) device.transport.cancel();
  }

  void cancel() {
    if (stage != AssistantStage.sending) return;
    _interrupt();
    _show(
      AssistantStage.ready,
      language.index == 0 ? 'Request cancelled.' : language.tr('cancel'),
    );
  }

  void _forget() {
    exchanges = const [];
    drafts.clear();
    summaries.clear();
  }

  Future<void> clear() async {
    if (!active) return;
    _interrupt();
    _forget();
    _show(AssistantStage.changing);
    try {
      await device.history.clear();
      _show(AssistantStage.ready);
    } catch (_) {
      _show(
        AssistantStage.ready,
        language.index == 0
            ? 'Local history may still be stored. Try clearing it again.'
            : language.tr('historyError'),
      );
    }
  }

  void decide(ConsentSnapshot snapshot, bool allow) {
    if (!identical(consent, snapshot)) return;
    _decision?.complete(allow);
    _decision = null;
    consent = null;
    _show(AssistantStage.sending);
  }

  Future<void> _update(LocalExchange row, DraftBatch batch) async {
    final l = row.content.language;
    final text = switch (batch.state) {
      DraftState.committed =>
        l.tr('saved', l.amount(batch.totalPaise)) +
            (batch.items.length == 1 &&
                    assistantCategories.contains(batch.items.single.category)
                ? ' ' +
                      l.tr('category') +
                      ' · ' +
                      l.categoryName(batch.items.single.category) +
                      '.'
                : ''),
      DraftState.discarded => l.tr('discarded'),
      _ => l.tr('check'),
    };
    final content = ReplyContent(l, draft: batch, reports: row.content.reports);
    await device.history.append(
      turnId: row.turnId,
      question: row.question,
      answer: text,
      content: content,
      replace: true,
    );
    drafts[row.turnId] = [batch];
    exchanges = await device.history.load();
  }

  Future<void> review(
    LocalExchange row,
    DraftBatch next, {
    bool save = false,
    bool discard = false,
  }) async {
    final original = row.content.draft;
    if (stage != AssistantStage.ready ||
        original == null ||
        original.state != DraftState.editing ||
        !exchanges.contains(row) ||
        next.id != original.id ||
        next.state != DraftState.editing ||
        next.items.any(
          (i) => !original.items.any((o) => o.operationId == i.operationId),
        ))
      return;
    _show(AssistantStage.changing);
    try {
      next.validate(device.now());
      if (save && discard) throw const FormatException();
      if (save) {
        // Journal the exact confirmed IDs before the local transaction.
        await _update(row, next.revise(status: DraftState.confirming));
        try {
          await next.commit(personalLedger!);
        } catch (_) {
          if (!await next.persisted(personalLedger!)) {
            await _update(row, next);
            rethrow;
          }
        }
      }
      await _update(
        row,
        next.revise(
          status: save
              ? DraftState.committed
              : discard
              ? DraftState.discarded
              : DraftState.editing,
        ),
      );
      _show(AssistantStage.ready);
    } catch (_) {
      _show(AssistantStage.ready, language.tr('error'));
    }
  }

  Future<bool> send(String reviewed) async {
    final original = reviewed.trim();
    reviewed = previewText(reviewed);
    final display = asciiDigits(original) == reviewed ? original : reviewed;
    if (stage != AssistantStage.ready ||
        coolingDown ||
        reviewed.trim().isEmpty ||
        reviewed.length > 2000)
      return false;
    final turn = ++_generation;
    bool current() => !_disposed && turn == _generation;
    final ledger = personalLedger;
    final tools = _tools = ledger == null
        ? null
        : PersonalAssistantTools(ledger, now: device.now, excluded: excluded);
    final id = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final messages = <ChatMessage>[UserMessage(reviewed)];
    final approved = <ConsentSnapshot>[];
    final proposals = <DraftBatch>[];
    final lang = autoReply ? detectedLanguage(reviewed, language) : language;
    final code = lang.code;
    final reports = <Report>[];

    Future<String> translate(String text, String source, String target) async {
      final request = device.transport.translate(text, source, target);
      _translating = true;
      notifyListeners();
      try {
        return await request;
      } finally {
        if (current()) {
          _translating = false;
          notifyListeners();
        }
      }
    }

    Future<bool> finish(String text) async {
      if (!current()) return false;
      _deadline?.cancel();
      pendingQuestion = null;
      final content = ReplyContent(
        lang,
        reports: reports,
        draft: proposals.firstOrNull,
      );
      if (approved.isNotEmpty) summaries[id] = approved;
      if (proposals.isNotEmpty) drafts[id] = proposals;
      _show(AssistantStage.changing);
      try {
        await device.history.append(
          turnId: id,
          question: display,
          answer: text,
          content: content,
        );
        exchanges = await device.history.load();
        summaries.removeWhere((k, _) => !exchanges.any((r) => r.turnId == k));
        drafts.removeWhere((k, _) => !exchanges.any((r) => r.turnId == k));
        if (current()) _show(AssistantStage.ready);
      } catch (_) {
        exchanges = [
          ...exchanges,
          (
            turnId: id,
            question: display,
            answer: text,
            savedAt: DateTime.now().toUtc(),
            content: content,
          ),
        ];
        if (current())
          _show(
            AssistantStage.ready,
            language.index == 0
                ? 'Reply available. Could not save local history.'
                : language.tr('historyError'),
          );
      }
      return true;
    }

    var rounds = 0, calls = 0;
    (int, int)? version;
    pendingQuestion = display;
    _deadline = Timer(turnDeadline, () {
      if (!current()) return;
      _interrupt();
      _show(
        AssistantStage.ready,
        language.index == 0
            ? 'Request timed out. Review and send again when ready.'
            : language.tr('timeout'),
      );
    });
    _show(AssistantStage.sending);
    try {
      if (redirect(reviewed)) return await finish(lang.tr('redirect'));
      final previous = exchanges
          .lastOrNull
          ?.content
          .reports
          .singleOrNull
          ?.data['targetPaise'];
      final followUp =
          previous is int &&
          previous > 0 &&
          previous <= maxPaise &&
          savingsPeriod(reviewed, device.now()) != null &&
          savingsFollowUp(reviewed);
      final targetRequest =
          followUp ||
          savingsIntent.hasMatch(reviewed) ||
          reviewed.toLowerCase().contains('reduce my spending');
      final targetText = targetRequest
          ? withoutSavingsDates(reviewed)
          : reviewed;
      final numbers = followUp ? [previous] : amounts(targetText);
      final explicitPeriod = targetRequest
          ? savingsPeriod(reviewed, device.now())
          : null;
      if (tools != null) {
        final focus = discretionaryQuestion(reviewed);
        if (focus != null && ledger != null) {
          final snapshot = await FinancialSnapshot.read(
            ledger,
            InsightTopic.category,
            device.now(),
            category: focus,
          );
          if (snapshot != null &&
              await snapshot.current(ledger, device.now())) {
            return await finish(
              [
                lang.categoryName(focus) + ' · ' + lang.tr('partial') + '.',
                lang.tr('used', lang.digits(snapshot.usedPercent)),
                lang.tr(snapshot.available < 0 ? 'over' : 'left') +
                    ' ' +
                    lang.amount(snapshot.available.abs()) +
                    '.',
                lang.tr('delayBuy') + '.',
                if (focus == 'shopping') lang.tr('skipFee') + '.',
              ].join(' '),
            );
          }
        }
        final repeated = exchanges
            .where(
              (e) =>
                  previewText(e.question) == reviewed &&
                  e.content.draft != null &&
                  (e.content.draft!.state == DraftState.editing ||
                      day(e.savedAt.toLocal()) == day(device.now())) &&
                  e.content.draft!.state != DraftState.discarded,
            )
            .lastOrNull;
        if (repeated != null) {
          pendingQuestion = null;
          _show(AssistantStage.ready, repeated.answer);
          return true;
        }
        final now = device.now();
        final calendar = purchaseCalendar(reviewed, now);
        if (!targetRequest &&
            completed.hasMatch(reviewed) &&
            calendar.mentioned &&
            (calendar.moneyText != reviewed ||
                calendar.date == null ||
                (!todayWords.hasMatch(reviewed) &&
                    !yesterday.hasMatch(reviewed)))) {
          final batch = datedExpenses(reviewed, device.now());
          if (batch != null) proposals.add(batch);
          return await finish(lang.tr(batch == null ? 'clarify' : 'check'));
        }
        final local = localExpense(reviewed, device.now());
        if (local != null) {
          final prepared = await tools.prepareCall(id, local);
          proposals.add(prepared.draft!);
          return await finish(lang.tr('check'));
        }
        if (explicitPeriod == -1) return await finish(lang.tr('chooseMonth'));
        if (numbers.length == 1 &&
            numbers.single > 0 &&
            numbers.single <= maxPaise &&
            targetRequest &&
            validMoneyInput(targetText) &&
            !reviewed.contains('[private]') &&
            !RegExp(
              r'\b(?:draft|ledger|spent|salary|income|earn|earned|paid|balance|already|saved|have|bills?|each week|weekly|daily|yearly|annually)\b|बचाए|खर्च किए',
              caseSensitive: false,
            ).hasMatch(reviewed) &&
            (explicitPeriod != null ||
                RegExp(
                  r'₹|month|मही|মাস|rupees|[\u0900-\u0dff]',
                  caseSensitive: false,
                ).hasMatch(reviewed))) {
          final estimate = await tools.savings(
            numbers.single,
            offset: explicitPeriod,
          );
          if (estimate == null)
            return await finish(
              lang.tr(explicitPeriod == null ? 'empty' : 'noMonth'),
            );
          final snapshot = ConsentSnapshot.savings(
            const AssistantToolCall('local', 'propose_savings', '{}'),
            id,
            device.now(),
            estimate.start,
            estimate.plan,
          );
          final report = Report.from(snapshot, {
            'partial': estimate.partial,
            if (estimate.comparisonStart != null) ...{
              'comparisonStart': day(estimate.comparisonStart!),
              'comparisonPaise': estimate.comparisonPaise,
              if (estimate.monthlyScenarioPaise != null)
                'monthlyScenarioPaise': estimate.monthlyScenarioPaise,
            },
            'commitments': estimate.commitments,
          });
          reports.add(report);
          return await finish(report.explain(lang));
        }
      }
      // Mayura only assists ambiguous Romanized or code-mixed, fact-free questions.
      final script = scriptOf(reviewed);
      bool translated = false;
      if ((script != null && RegExp('[A-Za-z]{3}').hasMatch(reviewed) ||
              script == null && romanizedFinance.hasMatch(reviewed)) &&
          safeTranslation(reviewed) &&
          !completed.hasMatch(reviewed) &&
          reviewed.length <= 500) {
        try {
          final hint = await translate(reviewed, 'auto', 'en-IN');
          if (!current()) return false;

          if (!unsafeReply(hint) &&
              previewText(hint) == hint &&
              scriptOf(hint) == null &&
              safeTranslation(hint) &&
              !completed.hasMatch(hint)) {
            translated = true;
            messages[0] = UserMessage('$reviewed\nLanguage hint: $hint');
          }
        } on AssistantFailure {
          /* Original remains authoritative. */
        }
      }
      while (current()) {
        if (version != null && await ledgerVersion(ledger!) != version) {
          if (!current()) return false;
          _interrupt();
          _show(
            AssistantStage.ready,
            language.index == 0
                ? 'Your ledger changed. Please request a fresh summary.'
                : language.tr('stale'),
          );
          return false;
        }
        if (!current()) return false;
        final reply = await device.transport.chat(ChatTurn(id, code, messages));
        if (!current()) return false;
        if (version != null && await ledgerVersion(ledger!) != version)
          throw const AssistantFailure(FailureCode.validation);
        if (!current()) return false;
        final message = reply.assistantMessage;
        if (reply.finishReason == 'stop' && message.calls.isEmpty) {
          if (proposals.isNotEmpty) return await finish(lang.tr('check'));
          if (reports.isNotEmpty)
            return await finish(reports.map((r) => r.explain(lang)).join(' '));
          if (tools != null && rounds == 0 && asksBudget(reviewed)) {
            final local = AssistantToolCall(
              'budget',
              'get_budget_status',
              '{"month":"${monthKey(device.now())}"}',
            );
            final data = await tools.prepareCall(id, local);
            final report = Report.from(
              data.snapshot!,
              tools.localDetails['budget'],
            );
            reports.add(report);
            return await finish(report.explain(lang));
          }
          var text = message.content ?? '';
          if (tools != null &&
              rounds == 0 &&
              completed.hasMatch(reviewed) &&
              numbers.isNotEmpty &&
              !futureOrQuestion.hasMatch(reviewed))
            return await finish(lang.tr('clarify'));
          if (unsafeReply(text) || redirect(text) || previewText(text) != text)
            return await finish(lang.tr('redirect'));
          if (lang != AssistantLanguage.english &&
              scriptOf(text) == null &&
              safeTranslation(text) &&
              text.split(' ').length > 3) {
            try {
              final translated = await translate(text, 'en-IN', code);
              if (!current()) return false;
              if (previewText(translated) == translated &&
                  !unsafeReply(translated) &&
                  safeTranslation(translated) &&
                  detectedLanguage(translated, lang) == lang &&
                  scriptOf(translated) != null)
                text = translated;
            } on AssistantFailure {
              /* Keep the original answer. */
            }
          }
          return await finish(text);
        }
        calls += message.calls.length;
        if (reply.finishReason != 'tool_calls' ||
            message.calls.isEmpty ||
            ++rounds > maxToolRounds ||
            calls > maxToolCalls) {
          throw const AssistantFailure(FailureCode.upstreamBadResponse);
        }
        if (tools == null || ledger == null) {
          throw const AssistantFailure(FailureCode.unavailable);
        }
        version ??= await ledgerVersion(ledger);
        if (!current()) return false;
        messages.add(message);
        for (final call in message.calls) {
          if (translated &&
              (call.name == ToolName.expenses.wire ||
                  call.name == ToolName.savings.wire))
            throw const AssistantFailure(FailureCode.validation);
          if (targetRequest &&
              numbers.length == 1 &&
              (call.name == ToolName.categories.wire ||
                  call.name == ToolName.savings.wire)) {
            final expected = await tools.savings(
              numbers.single,
              offset: explicitPeriod,
            );
            if (!current()) return false;
            if (expected == null) return await finish(lang.tr('noMonth'));
            final args = validateTool(call, device.now());
            final month = args is SavingsArguments
                ? args.month
                : (args as SummaryArguments).month;
            if (month != monthKey(expected.start))
              throw const AssistantFailure(FailureCode.validation);
          }
          final prepared = await tools.prepareCall(id, call);
          if (!current()) return false;
          if (prepared.draft case final draft?) {
            final now = device.now();
            final expected = day(
              DateTime(
                now.year,
                now.month,
                now.day - (yesterday.hasMatch(reviewed) ? 1 : 0),
              ),
            );
            if (proposals.isNotEmpty ||
                draft.vendor != null &&
                    (!reviewed.toLowerCase().contains(
                          draft.vendor!.toLowerCase(),
                        ) ||
                        previewText(draft.vendor!) != draft.vendor) ||
                !completed.hasMatch(reviewed) ||
                !confirmable(reviewed) ||
                numbers.isEmpty ||
                !listEquals(
                  numbers,
                  draft.items.map((i) => i.amountPaise).toList(),
                ) ||
                day(draft.date) != expected ||
                draft.items.any(
                  (i) =>
                      i.description.contains('_') ||
                      redirect(i.description) ||
                      previewText(i.description) != i.description,
                ))
              throw const AssistantFailure(FailureCode.validation);
            proposals.add(draft);
            return await finish(lang.tr('check'));
          }
          if (prepared.plan case final plan?) {
            if (!targetRequest ||
                numbers.length != 1 ||
                numbers.single != plan.targetPaise ||
                !validMoneyInput(targetText)) {
              throw const AssistantFailure(FailureCode.validation);
            }
          }
          final snapshot = consent = prepared.snapshot!;
          final decision = _decision = Completer<bool>();
          notifyListeners();
          final allow = await decision.future;
          if (!current()) return false;
          final result = snapshot.decide(activeTurnId: id, approved: allow);
          if (snapshot.approved) {
            approved.add(snapshot);
            if (prepared.plan != null)
              reports.removeWhere((r) => r.name == ToolName.categories.wire);
            reports.add(Report.from(snapshot, tools.localDetails[call.id]));
          }
          messages.add(result);
        }
      }
    } catch (failure) {
      if (current()) {
        pendingQuestion = null;
        stage = AssistantStage.ready;
        if (failure is AssistantFailure &&
            reports.isNotEmpty &&
            const {
              FailureCode.unavailable,
              FailureCode.timeout,
            }.contains(failure.code) &&
            ledger != null &&
            await ledgerVersion(ledger) == version) {
          return await finish(reports.map((r) => r.explain(lang)).join(' '));
        }
        if (failure is AssistantFailure &&
            failure.code == FailureCode.forbidden &&
            messages.last is AssistantMessage) {
          _show(stage, language.tr('needApproval'));
        } else {
          noteFailure(failure);
        }
      }
    } finally {
      tools?.discard();
      if (current()) {
        _deadline?.cancel();
        _tools = null;
      }
    }
    return false;
  }

  static final _random = Random.secure();
  String _failure(Object failure) {
    if (language != AssistantLanguage.english) {
      if (failure is AssistantFailure &&
          (failure.code == FailureCode.unavailable ||
              failure.code == FailureCode.offline)) {
        return language.tr('error') + ' ' + language.tr('offline');
      }
      return language.tr(switch (failure is AssistantFailure
          ? failure.code
          : null) {
        FailureCode.quotaExhausted => 'quota',
        FailureCode.timeout => 'timeout',
        FailureCode.rateLimited => 'busy',
        FailureCode.validation => 'review',
        _ => 'error',
      });
    }
    return switch (failure is AssistantFailure ? failure.code : null) {
      FailureCode.authRequired ||
      FailureCode.forbidden => 'Could not reconnect. Try again when ready.',
      FailureCode.upstreamBadResponse => 'The assistant returned an incomplete or invalid reply. Try a simpler question.',
      FailureCode.rateLimited =>
        failure is AssistantFailure && failure.retryAfter != null
            ? 'Too many requests. Wait ${failure.retryAfter!.inSeconds} seconds before retrying.'
            : 'Too many requests. Try again later.',
      FailureCode.quotaExhausted => 'The daily demo allowance has been used.',
      FailureCode.timeout => 'Request timed out. Try again when ready.',
      FailureCode.unavailable =>
        'Kuber AI is unavailable. You can still use your local ledger.',
      FailureCode.offline =>
        'Check your connection. Your local ledger is available offline.',
      FailureCode.tooLarge => 'Shorten your message before sending.',
      FailureCode.validation => 'Check your entry and try again.',
      _ => 'Could not complete the request. Try again when ready.',
    };
  }

  @override
  void dispose() {
    _disposed = true;
    _cooldown?.cancel();
    _interrupt();
    device.dispose();
    _forget();
    super.dispose();
  }
}

// Masked text is reviewed before sending. Pattern
// matching is best effort and cannot identify every name or identifier.
String previewText(String input) => asciiDigits(input)
    .trim()
    .replaceAll(
      RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]'),
      '',
    )
    .replaceAll(
      RegExp(
        r'(?:\b(?:otp|pin|cvv|ifsc|password|passcode|api[ _-]?key|account(?: number| no\.?)?|a/c)\b|पासवर्ड|ओटीपी|পাসওয়ার্ড|ওটিপি)\s*(?:is|है|:|=|-)?\s*[\w./+_-]{3,}|\b[A-Z]{4}0[A-Z0-9]{6}\b|[\w.+-]+@[\w.-]+|\b[a-z]{5}\d{4}[a-z]\b|(?:\+?\d[ -]?){10,19}(?!\d)',
        caseSensitive: false,
      ),
      '[private]',
    );
