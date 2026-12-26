import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'assistant_models.dart';

/// One atomic, origin-bound record. A new disclosure version requires opt-in.
/// An absent record means disabled. An expired token leaves consent in place.
class AssistantCredentials {
  AssistantCredentials(this.origin, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  final Uri origin;
  static const _key = 'kuber.ai.session';
  // Direct submission, translation and structured history require a fresh disclosure.
  static const _consentVersion = 4;

  Future<({bool enabled, AssistantSession? session})> load(DateTime now) async {
    const disabled = (enabled: false, session: null);
    final value = await _storage.read(key: _key);
    if (value == null) return disabled;
    final Object? data;
    try {
      data = jsonDecode(value);
    } on FormatException {
      await clear();
      return disabled;
    }
    if (data is! Map ||
        data['origin'] != origin.origin ||
        (data['expiry'] != null && data['expiry'] is! String) ||
        data['consent'] != _consentVersion) {
      await clear();
      return disabled;
    }
    final token = data['token'];
    final expiry = DateTime.tryParse(data['expiry'] as String? ?? '');
    if (token is String &&
        RegExp(r'^[a-zA-Z0-9._~-]+$').hasMatch(token) &&
        expiry != null &&
        expiry.isAfter(now) &&
        !expiry.isAfter(now.add(const Duration(minutes: 15)))) {
      return (enabled: true, session: AssistantSession(token, expiry));
    }
    if (token != null) await save(null);
    return (enabled: true, session: null);
  }

  Future<void> save(AssistantSession? session) => _storage.write(
    key: _key,
    value: jsonEncode({
      'origin': origin.origin,
      'consent': _consentVersion,
      if (session != null) ...{
        'token': session.accessToken,
        'expiry': session.expiresAt.toUtc().toIso8601String(),
      },
    }),
  );

  Future<void> clear() => _storage.delete(key: _key);
}
