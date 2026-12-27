import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'assistant_config.dart';
import 'assistant_credentials.dart';
import 'assistant_history.dart';
import 'assistant_models.dart';
import 'assistant_transport.dart';

/// Create one instance for the Personal assistant. Never pass the installation
/// secret to a widget, tool, chat message or provider.
final class AssistantDevice {
  AssistantDevice(
    this.config, {
    FlutterSecureStorage storage = const FlutterSecureStorage(),
    http.Client Function() createClient = http.Client.new,
    this.now = DateTime.now,
  }) : _storage = storage,
       _credentials = AssistantCredentials(config.origin, storage: storage),
       history = AssistantHistory(config.origin, storage: storage) {
    _raw = HttpAssistantTransport(
      config,
      session: () => _session,
      createClient: createClient,
      now: now,
    );
    _transport = RenewingTransport(_raw, () => _session, _renew, now);
  }
  final AssistantConfig config;
  final FlutterSecureStorage _storage;
  final AssistantCredentials _credentials;
  final AssistantHistory history;
  final DateTime Function() now;
  late final HttpAssistantTransport _raw;
  late final RenewingTransport _transport;
  String get _key => 'kuber.ai.install.v1.${config.origin.origin}';
  String? _secret;
  AssistantSession? _session;
  int _generation = 0;
  Future<void> _pending = Future.value();
  Future<void> _serialize(Future<void> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.catchError((Object _) {});
    return next;
  }

  bool get enabled => _secret != null;
  AssistantTransport get transport {
    if (!enabled) throw const AssistantFailure(FailureCode.authRequired);
    return _transport;
  }

  /// No network during startup. A Day 1 consent record cannot authorize the new disclosure.
  Future<bool> restore() async {
    final generation = _generation;
    final secret = await _storage.read(key: _key);
    if (secret == null || !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(secret))
      return false;
    final saved = await _credentials.load(now());
    if (!saved.enabled || generation != _generation) return false;
    _secret = secret;
    _session = saved.session;
    return true;
  }

  Future<void>? _activating;

  /// Invoke only from the positive AI and local-history privacy decision.
  Future<void> activate({required bool consentGranted}) async {
    if (!consentGranted) throw const AssistantFailure(FailureCode.forbidden);
    if (enabled && (_session?.expiresAt.isAfter(now()) ?? false)) return;
    await (_activating ??= _activate().whenComplete(() => _activating = null));
  }

  Future<void> _activate() async {
    final generation = _generation;
    await _serialize(() async {
      if (generation != _generation) return;
      if (_secret case final existing?) {
        await _open(existing, generation);
        return;
      }
      var secret = await _storage.read(key: _key);
      if (secret == null || !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(secret)) {
        final random = Random.secure();
        secret = base64Url
            .encode(List.generate(32, (_) => random.nextInt(256)))
            .replaceAll('=', '');
        await _storage.write(key: _key, value: secret);
      }
      if (generation != _generation)
        throw const AssistantFailure(FailureCode.cancelled);
      await _open(secret, generation);
      if (generation == _generation) _secret = secret;
    });
    if (generation != _generation)
      throw const AssistantFailure(FailureCode.cancelled);
  }

  Future<void> _renew() => _serialize(() async {
    final secret = _secret;
    if (secret == null) throw const AssistantFailure(FailureCode.authRequired);
    await _open(secret, _generation);
  });

  Future<void> _open(String secret, int generation) async {
    final next = await _raw.redeemSession(secret);
    if (generation != _generation)
      throw const AssistantFailure(FailureCode.cancelled);
    _session = next;
    try {
      await _credentials.save(next);
    } catch (_) {
      if (generation == _generation) {
        await _revoke();
        _session = null;
      }
      rethrow;
    }
  }

  /// Keep the installation identity across disable/enable to preserve its cap.
  /// Returns false if remote revocation could not be confirmed.
  Future<bool> disable() async {
    _generation++;
    _transport.cancel();
    _secret = null;
    final pending = (_session?.expiresAt.isAfter(now()) ?? false)
        ? _revoke()
        : Future.value(true);
    _session = null;
    await _serialize(() async {
      await Future.wait([
        _credentials.clear(),
        history.clear(),
        _storage.delete(key: _raw.documentKey),
      ]);
    });
    return pending;
  }

  Future<bool> _revoke() async {
    try {
      await _raw.revokeSession();
      return true;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _generation++;
    _transport.cancel();
    _secret = null;
    _session = null;
  }
}
