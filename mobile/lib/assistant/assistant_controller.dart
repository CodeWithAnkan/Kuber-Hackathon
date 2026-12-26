import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  String? question, answer, notice;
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
      _show(restored ? AssistantStage.ready : AssistantStage.disabled);
    } catch (_) {
      _show(
        AssistantStage.unavailable,
        'Secure storage is unavailable. Try again to access Kuber AI.',
      );
    }
  }

  Future<void> enable({required bool consentGranted}) async {
    if (!consentGranted || stage != AssistantStage.disabled) return;
    _show(AssistantStage.activating);
    try {
      await device.activate(consentGranted: consentGranted);
      _show(AssistantStage.ready);
    } catch (failure) {
      _show(AssistantStage.disabled, _failure(failure));
    }
  }

  Future<void> disable() async {
    if (!active && !_cleanupPending) return;
    _generation++;
    question = answer = null;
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

  void cancel() {
    if (stage != AssistantStage.sending) return;
    _generation++;
    device.transport.cancel();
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
      final reply = await device.transport.chat(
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
      try {
        await device.history.append(
          turnId: id,
          question: reviewed,
          answer: answer!,
        );
      } catch (_) {
        if (turn == _generation)
          _show(
            AssistantStage.ready,
            'Reply available. Could not save local history.',
          );
        return;
      }
      if (turn == _generation) _show(AssistantStage.ready);
    } catch (failure) {
      if (_disposed || turn != _generation) return;
      _show(AssistantStage.ready, _failure(failure));
    }
  }

  static final _random = Random.secure();
  static String _failure(Object failure) =>
      switch (failure is AssistantFailure ? failure.code : null) {
        FailureCode.authRequired ||
        FailureCode.forbidden => 'Could not reconnect. Try again when ready.',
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
    _generation++;
    device.dispose();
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
