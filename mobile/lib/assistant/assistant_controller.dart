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
      _show(AssistantStage.ready);
    } catch (_) {
      _show(AssistantStage.ready, 'Could not load saved conversations.');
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
        'Secure storage is unavailable. Try again to access Kuber AI.',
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
        revoked ? null : 'Cleared on this device. Remote revocation failed. Access expires within 15 minutes.',
      );
    } catch (_) {
      _cleanupPending = true;
      _show(
        AssistantStage.unavailable,
        'Secure storage cleanup failed. Retry before leaving.',
      );
    }
  }

  Future<void> setLanguage(AssistantLanguage next) async {
    if (!enabled || stage == AssistantStage.sending) return;
    await _preference(() async {
      await _preferences.select(next);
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
      if (!_disposed) _show(stage, 'Could not save this preference.');
    }
  }

  void _interrupt() {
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
    _show(AssistantStage.ready, 'Request cancelled.');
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
        'Local history may still be stored. Try clearing it again.',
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

  // Watch writes on this connection and commits from other connections.
  // No database transaction is held while waiting for a person or the network.
  Future<(int, int)> _version(Ledger ledger) async {
    final row = await ledger
        .customSelect(
          'SELECT total_changes() AS local_count, data_version FROM pragma_data_version',
        )
        .getSingle();
    return (row.read<int>('local_count'), row.read<int>('data_version'));
  }

  Future<bool> send(String reviewed) async {
    if (stage != AssistantStage.ready || coolingDown || reviewed.trim().isEmpty)
      return false;
    final turn = ++_generation;
    bool current() => !_disposed && turn == _generation;
    final ledger = personalLedger;
    final tools = _tools = ledger == null
        ? null
        : PersonalAssistantTools(ledger, now: device.now);
    final id = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final messages = <ChatMessage>[UserMessage(reviewed)];
    final approved = <ConsentSnapshot>[];
    final proposals = <DraftBatch>[];
    final code = language.code;
    var rounds = 0, calls = 0;
    (int, int)? version;
    pendingQuestion = reviewed;
    _deadline = Timer(turnDeadline, () {
      if (!current()) return;
      _interrupt();
      _show(
        AssistantStage.ready,
        'Request timed out. Review and send again when ready.',
      );
    });
    _show(AssistantStage.sending);
    try {
      while (current()) {
        if (version != null && await _version(ledger!) != version) {
          if (!current()) return false;
          _interrupt();
          _show(
            AssistantStage.ready,
            'Your ledger changed. Please request a fresh summary.',
          );
          return false;
        }
        if (!current()) return false;
        final reply = await device.transport.chat(ChatTurn(id, code, messages));
        if (!current()) return false;
        final message = reply.assistantMessage;
        if (reply.finishReason == 'stop' && message.calls.isEmpty) {
          final text = message.content!;
          _deadline?.cancel();
          // Commit the final pair to the display before saving. A storage
          // failure must never turn a paid success into a retry.
          pendingQuestion = null;
          exchanges = [
            ...exchanges,
            (
              turnId: id,
              question: reviewed,
              answer: text,
              savedAt: DateTime.now().toUtc(),
            ),
          ];
          if (exchanges.length > AssistantHistory.maxExchanges) {
            final oldest = exchanges.removeAt(0);
            drafts.remove(oldest.turnId);
            summaries.remove(oldest.turnId);
          }
          if (approved.isNotEmpty) summaries[id] = approved;
          if (proposals.isNotEmpty) drafts[id] = proposals;
          _show(AssistantStage.changing);
          try {
            await device.history.append(
              turnId: id,
              question: reviewed,
              answer: text,
            );
            if (current()) _show(AssistantStage.ready);
          } catch (_) {
            if (current())
              _show(
                AssistantStage.ready,
                'Reply available. Could not save local history.',
              );
          }
          return true;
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
        version ??= await _version(ledger);
        if (!current()) return false;
        messages.add(message);
        for (final call in message.calls) {
          final prepared = await tools.prepareCall(id, call);
          if (!current()) return false;
          if (prepared.draft case final draft?) {
            proposals.add(draft);
            messages.add(AssistantToolResult.draftReady(call.id));
            continue;
          }
          final snapshot = consent = prepared.snapshot!;
          final decision = _decision = Completer<bool>();
          notifyListeners();
          final allow = await decision.future;
          if (!current()) return false;
          final result = snapshot.decide(activeTurnId: id, approved: allow);
          if (snapshot.approved) approved.add(snapshot);
          messages.add(result);
        }
      }
    } catch (failure) {
      if (current()) {
        pendingQuestion = null;
        stage = AssistantStage.ready;
        if (failure is AssistantFailure &&
            failure.code == FailureCode.forbidden &&
            messages.last is AssistantMessage) {
          _show(
            stage,
            'A savings estimate needs an approved breakdown from last month.',
          );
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
  static String _failure(Object failure) => switch (failure is AssistantFailure
      ? failure.code
      : null) {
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

// The user reviews the exact sanitized text before it is sent. Pattern
// matching is best effort and cannot identify every name or identifier.
String previewText(String input) => input
    .trim()
    .replaceAll(
      RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]'),
      '',
    )
    .replaceAllMapped(RegExp(r'[०-९০-৯]'), (m) {
      final n = m[0]!.codeUnitAt(0);
      return (n - (n >= 0x09e6 ? 0x09e6 : 0x0966)).toString();
    })
    .replaceAll(
      RegExp(
        r'[\w.+-]+@[\w.-]+|\b[a-z]{5}\d{4}[a-z]\b|(?:\+?\d[ -]?){10,19}(?!\d)',
        caseSensitive: false,
      ),
      '[private]',
    );
