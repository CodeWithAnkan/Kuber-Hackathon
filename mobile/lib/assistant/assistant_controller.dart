import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'assistant_config.dart';
import 'assistant_credentials.dart';
import 'assistant_models.dart';
import 'assistant_preferences.dart';
import 'assistant_transport.dart';

enum AssistantStage {
  loading,
  disabled,
  locked,
  ready,
  sending,
  changing,
  unavailable,
}

class AssistantController extends ChangeNotifier {
  AssistantController(
    this.config, {
    AssistantTransport? transport,
    AssistantCredentials? credentials,
    AssistantPreferences? preferences,
    this.now = DateTime.now,
  }) : _credentials = credentials ?? AssistantCredentials(config.origin),
       _preferences =
           preferences ?? AssistantPreferences(SharedPreferencesAsync()) {
    _transport = RenewingTransport(
      transport ??
          HttpAssistantTransport(config, session: () => _session, now: now),
      () => _session,
      _renew,
      now,
    );
  }

  final AssistantConfig config;
  final AssistantCredentials _credentials;
  final AssistantPreferences _preferences;
  final DateTime Function() now;
  late final AssistantTransport _transport;
  AssistantSession? _session;
  String? _code;
  String? _publicCode;
  String? get demoCode => _publicCode;
  bool fetchingCode = false;

  Future<void> fetchDemoCode() async {
    if (_disposed || stage != AssistantStage.locked || fetchingCode) return;
    final generation = _generation;
    fetchingCode = true;
    _show(AssistantStage.locked);
    try {
      final value = await _transport.demoCode();
      if (_disposed || generation != _generation) return;
      _publicCode = value;
      _show(AssistantStage.locked);
    } catch (error) {
      if (!_disposed && generation == _generation)
        _show(AssistantStage.locked, _failure(error));
    } finally {
      if (!_disposed && generation == _generation) {
        fetchingCode = false;
        notifyListeners();
      }
    }
  }

  Future<void>? _writes;
  // Serialize renewal and disable so a late save cannot undo a local logout.
  Future<void> _write(Future<void> Function() action) {
    final pending = (_writes ?? Future<void>.value()).then((_) => action());
    _writes = pending.catchError((Object _) {});
    return pending;
  }

  int _generation = 0;
  bool _disposed = false;

  AssistantStage stage = AssistantStage.loading;
  AssistantLanguage language = AssistantLanguage.english;
  bool detect = true;
  String? question, answer, notice;
  bool get active =>
      stage == AssistantStage.ready || stage == AssistantStage.sending;
  bool get enabled => active || stage == AssistantStage.locked;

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
      final saved = await _credentials.load(now());
      if (_disposed) return;
      _publicCode = _code = saved.code;
      _session = saved.session;
      if (_code != null || _session != null) {
        _show(AssistantStage.ready);
      } else {
        _show(saved.enabled ? AssistantStage.locked : AssistantStage.disabled);
        if (saved.enabled) await fetchDemoCode();
      }
    } catch (_) {
      _show(
        AssistantStage.unavailable,
        'Secure storage is unavailable. Try again to access Kuber AI.',
      );
    }
  }

  Future<void> _renew() async {
    final code = _code;
    if (code == null) throw const AssistantFailure(FailureCode.authRequired);
    final generation = _generation;
    bool stale() => _disposed || generation != _generation;
    final AssistantSession next;
    try {
      next = await _transport.redeemSession(code);
    } on AssistantFailure catch (error) {
      if (!stale() && error.code == FailureCode.forbidden) {
        _code = null;
        _session = null;
        await _write(() => _credentials.save(null));
        throw const AssistantFailure(FailureCode.authRequired);
      }
      rethrow;
    }
    if (stale()) throw const AssistantFailure(FailureCode.cancelled);
    _session = next;
    await _write(() => _credentials.save(next, code: code));
  }

  Future<void> enable() async {
    if (stage != AssistantStage.disabled) return;
    _show(AssistantStage.changing);
    try {
      await _credentials.save(null);
      _show(AssistantStage.locked);
      await fetchDemoCode();
    } catch (_) {
      _show(AssistantStage.disabled, 'Could not store consent on this device.');
    }
  }

  Future<void> unlock(String code) async {
    if (stage != AssistantStage.locked || code.trim().isEmpty) return;
    _show(AssistantStage.changing);
    try {
      final next = await _transport.redeemSession(code.trim());
      if (_disposed) return;
      try {
        await _write(() => _credentials.save(next, code: code.trim()));
      } catch (_) {
        _session = next;
        await disable();
        if (stage == AssistantStage.disabled) {
          _show(stage, 'Secure storage failed. Try connecting again.');
        }
        return;
      }
      if (!_disposed) {
        _code = code.trim();
        _session = next;
        _show(AssistantStage.ready);
      }
    } catch (failure) {
      _show(AssistantStage.locked, _failure(failure));
    }
  }

  Future<void> disable() async {
    if (!enabled && !_cleanupPending && _session == null) return;
    _generation++;
    fetchingCode = false;
    _publicCode = null;
    _code = null;
    _transport.cancel();
    question = answer = null;
    _show(AssistantStage.changing);
    final live = _session?.expiresAt.isAfter(now()) ?? false;
    // The existing transport reads its token synchronously before sending.
    final pending = live ? _revoke() : Future.value(!_cleanupPending);
    _session = null;
    try {
      await _write(_credentials.clear);
      _cleanupPending = false;
      _show(
        AssistantStage.disabled,
        await pending ? null : 'Cleared on this device. Remote revocation failed. Access expires within 15 minutes.',
      );
    } catch (_) {
      _cleanupPending = true;
      _show(
        AssistantStage.unavailable,
        'Secure storage cleanup failed. Retry before leaving.',
      );
    }
  }

  Future<bool> _revoke() async {
    try {
      await _transport.revokeSession();
      return true;
    } catch (_) {
      return false;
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

  void cancel() {
    if (stage != AssistantStage.sending) return;
    _generation++;
    _transport.cancel();
    _show(AssistantStage.ready, 'Request cancelled.');
  }

  void clear() {
    cancel();
    question = answer = null;
    _show(stage);
  }

  Future<void> send(String reviewed) async {
    if (stage != AssistantStage.ready || reviewed.trim().isEmpty) return;
    final turn = ++_generation;
    _show(AssistantStage.sending);
    try {
      final id = List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      final reply = await _transport.chat(
        ChatTurn(id, language.code, [UserMessage(reviewed)]),
      );
      if (_disposed || turn != _generation) return;
      question = reviewed;
      answer = null;
      final message = reply.assistantMessage;
      if (message.calls.isNotEmpty || reply.finishReason != 'stop') {
        _show(
          AssistantStage.ready,
          'This needs a Personal ledger tool. Ledger access is unavailable in this build. Ask a general budgeting question.',
        );
        return;
      }
      answer = message.content;
      _show(AssistantStage.ready);
    } catch (failure) {
      if (_disposed || turn != _generation) return;
      if (failure is AssistantFailure &&
          failure.code == FailureCode.authRequired) {
        _session = null;
        _show(
          _code == null ? AssistantStage.locked : AssistantStage.ready,
          _code == null
              ? 'Use the shared demo code to reconnect.'
              : 'Could not reconnect. Try again when ready.',
        );
      } else {
        _show(AssistantStage.ready, _failure(failure));
      }
    }
  }

  static final _random = Random.secure();
  static String _failure(Object failure) => switch (failure is AssistantFailure
      ? failure.code
      : null) {
    FailureCode.forbidden => 'Could not verify demo access. Try again later.',
    FailureCode.rateLimited => 'Too many requests. Try again later.',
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
    _publicCode = null;
    _code = null;
    _generation++;
    _transport.cancel();
    _session = null;
    question = answer = null;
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
