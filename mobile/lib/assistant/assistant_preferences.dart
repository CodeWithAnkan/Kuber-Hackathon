import 'package:shared_preferences/shared_preferences.dart';

import 'assistant_config.dart';

/// Only non-sensitive UI choices go into ordinary preferences.
class AssistantPreferences {
  AssistantPreferences(this._store);
  final SharedPreferencesAsync _store;
  static const _language = 'kuber.ai.language';
  static const _detect = 'kuber.ai.detect';

  Future<AssistantLanguage> language() async =>
      AssistantLanguage.fromCode(await _store.getString(_language)) ??
      AssistantLanguage.english;
  Future<bool> detect() async => await _store.getBool(_detect) ?? true;
  Future<void> select(AssistantLanguage value) =>
      _store.setString(_language, value.code);
  Future<void> autoDetect(bool value) => _store.setBool(_detect, value);
}
