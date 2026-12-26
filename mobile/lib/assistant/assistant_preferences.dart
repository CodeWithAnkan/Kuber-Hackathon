import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'assistant_config.dart';

/// Only non-sensitive UI choices go into ordinary preferences.
class AssistantPreferences {
  AssistantPreferences(this._store);
  final SharedPreferencesAsync _store;
  static final current = ValueNotifier(AssistantLanguage.english);
  static Future<void> restoreLanguage() async {
    try {
      current.value = await AssistantPreferences(SharedPreferencesAsync())
          .language();
    } catch (_) {
      /* Personal ledger remains usable offline. */
    }
  }

  static const _language = 'kuber.ai.language';
  static const _detect = 'kuber.ai.detect';

  Future<AssistantLanguage> language() async =>
      AssistantLanguage.fromCode(await _store.getString(_language)) ??
      AssistantLanguage.english;
  Future<bool> automaticReply() async =>
      await _store.getBool('kuber.ai.autoReply') ?? true;
  Future<void> autoReply(bool enabled) =>
      _store.setBool('kuber.ai.autoReply', enabled);
  Future<bool> detect() async => await _store.getBool(_detect) ?? true;
  Future<void> select(AssistantLanguage value) async {
    await _store.setString(_language, value.code);
    current.value = value;
  }

  Future<void> autoDetect(bool value) => _store.setBool(_detect, value);
}
