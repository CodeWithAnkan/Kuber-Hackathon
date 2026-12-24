import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ledger.dart';

typedef FamilyJson = Map<String, dynamic>;

List<FamilyJson> familyRows(dynamic value) =>
    (value as List? ?? []).cast<FamilyJson>();

class FamilyService extends ChangeNotifier {
  FamilyService(this.ledger, this.client, this.origin);

  static const url = String.fromEnvironment('FAMILY_SUPABASE_URL');
  static const key = String.fromEnvironment('FAMILY_SUPABASE_KEY');
  static const host = String.fromEnvironment('FAMILY_INVITE_HOST');
  static const googleWebClientId = String.fromEnvironment(
    'FAMILY_GOOGLE_WEB_CLIENT_ID',
  );
  static final _googleReady = GoogleSignIn.instance.initialize(
    serverClientId: googleWebClientId,
  );
  static bool get configured =>
      Uri.tryParse(url)?.scheme == 'https' &&
      Uri.parse(url).host.isNotEmpty &&
      key.startsWith('sb_publishable_') &&
      googleWebClientId.endsWith('.apps.googleusercontent.com') &&
      RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(host);

  static Future<FamilyService?> open(Ledger ledger) async {
    if (!configured) return null;
    await Supabase.initialize(
      url: url,
      publishableKey: key,
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
    final service = FamilyService(
      ledger,
      Supabase.instance.client,
      Uri.https(host),
    );
    try {
      await service.loadCache();
      final savedInvite = await service._readValue('pending_invite');
      if (savedInvite != null && _tokenFormat.hasMatch(savedInvite)) {
        service.inviteToken = savedInvite;
      }
      service._auth = service.client.auth.onAuthStateChange.listen((_) {
        if (!service._closed && service.account != service._account) {
          service._accountReload = service._reloadAccount();
        }
      }, onError: service._connectionError);
      final links = AppLinks();
      service._links = links.uriLinkStream.listen(
        service._acceptLink,
        onError: service._connectionError,
      );
      final initial = await links.getInitialLink();
      if (initial != null) service._acceptLink(initial);
      service._timer = Timer.periodic(
        const Duration(seconds: 20),
        (_) => service.sync(),
      );
      unawaited(service.sync());
      return service;
    } catch (_) {
      service.dispose();
      rethrow;
    }
  }

  final Ledger ledger;
  final SupabaseClient client;
  final Uri origin;
  String? get account => client.auth.currentUser?.id;
  String? get accountName =>
      client.auth.currentUser?.userMetadata?['full_name'] as String?;
  String? _account;
  Map<String, dynamic> _state = {};
  FamilyJson get group =>
      account == _account ? (_state['group'] as FamilyJson? ?? {}) : {};
  String? get familyId => group['id'] as String?;
  String? get familyName => group['name'] as String?;
  bool get admin => account != null && group['admin'] == account;
  List<FamilyJson> get members => familyRows(group['members']);
  bool _deleting = false;

  bool canManage(FamilyJson item) =>
      familyId != null &&
      account != null &&
      (item['owner'] == account ||
          (admin &&
              item['kind'] != 'comment' &&
              item['owner'] != null &&
              !members.any((m) => m['id'] == item['owner'])));
  String? error;
  String? inviteToken;
  int get pending => _queue.length;
  bool _syncing = false, _closed = false;
  Future<void>? _runningSync, _accountReload;
  Timer? _timer;
  StreamSubscription<AuthState>? _auth;
  StreamSubscription<Uri>? _links;
  Future<void> _disk = Future.value();

  List<FamilyJson> get _queue =>
      (_state['queue'] ??= <FamilyJson>[]) is List<FamilyJson>
      ? _state['queue'] as List<FamilyJson>
      : _state['queue'] = familyRows(_state['queue']).toList();

  FamilyJson get _bindings => _state['bindings'] ??= <String, dynamic>{};

  List<FamilyJson> get items {
    final entries = {
      for (final item in familyRows(group['items'])) item['id']: item,
    };
    for (final update in _queue) {
      if (update['family'] != familyId || update['conflict'] == true) continue;
      final id = update['id'];
      if (update.containsKey('original_owner') &&
          (entries[id]?['owner'] != update['original_owner'] ||
              !canManage(entries[id]!)))
        continue;
      if (update['removed'] == true) {
        entries.remove(id);
      } else {
        entries[id] = {
          ...?entries[id],
          ...update,
          'owner': entries[id]?['owner'] ?? account,
          'author': entries[id]?['author'] ?? accountName ?? 'You',
          'updated': update['when'],
          'pending': true,
        };
      }
    }
    for (final link in _bindings.entries) {
      if (link.value['active'] == false) entries.remove(link.key);
    }
    return entries.values
        .where(
          (item) =>
              item['kind'] != 'comment' || entries.containsKey(item['parent']),
        )
        .toList();
  }

  List<FamilyJson> get conflicts =>
      _queue.where((op) => op['conflict'] == true).toList();

  static Future<void> createStorage(Ledger ledger) => ledger.customStatement(
    'CREATE TABLE IF NOT EXISTS family_local (account TEXT PRIMARY KEY, state TEXT NOT NULL)',
  );

  Future<T> _local<T>(Future<T> Function() body) {
    final result = _disk.then((_) => body());
    _disk = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<void> loadCache() async {
    await _local(() async {
      final user = account;
      await createStorage(ledger);
      final saved = user == null ? null : await _readValue(user);
      _state = saved == null ? {} : jsonDecode(saved) as FamilyJson;
      _account = user;
      if (familyId != null) {
        await _captureChanges();
        await _persist();
      }
      error = null;
    });
    _changed();
  }

  Future<void> _reloadAccount() async {
    try {
      await loadCache();
      await _runningSync;
      await sync();
    } catch (failure) {
      _connectionError(failure);
    }
  }

  Future<String?> _readValue(String name) async {
    final row = await ledger
        .customSelect(
          'SELECT state FROM family_local WHERE account=?',
          variables: [Variable(name)],
        )
        .getSingleOrNull();
    return row?.read<String>('state');
  }

  Future<void> _persist() => ledger.customStatement(
    'INSERT INTO family_local VALUES (?,?) ON CONFLICT(account) DO UPDATE SET state=excluded.state',
    [_account!, jsonEncode(_state)],
  );

  void _changed() {
    if (!_closed) notifyListeners();
  }

  void _connectionError(Object failure) {
    error = message(failure);
    _changed();
  }

  Future<FamilyJson> call(String action, [FamilyJson args = const {}]) async {
    final user = account;
    if (user == null) throw StateError('Sign into Kuber first');
    final result = await client
        .rpc(
          'kuber_family',
          params: {
            'action': action,
            'args': {...args, 'actor': user},
          },
        )
        .timeout(const Duration(seconds: 12));
    if (account != user) throw StateError('The active account changed');
    return result as FamilyJson;
  }

  Future<void> signIn() async {
    if (inviteToken case final String token) {
      await ledger.customStatement(
        "INSERT OR REPLACE INTO family_local VALUES ('pending_invite', ?)",
        [token],
      );
    }
    final GoogleSignInAccount googleAccount;
    try {
      await _googleReady;
      googleAccount = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return;
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          e.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw StateError(
          'Google sign-in is not configured for this Kuber build.',
        );
      }
      throw StateError('Google sign-in could not finish. Please try again.');
    }
    final idToken = googleAccount.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google could not verify this account. Please try again.',
      );
    }
    await client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    // Check membership before offering to create a family for this account.
    await _accountReload;
  }

  Future<void> signOut() async {
    await _local(() async {
      await _captureChanges();
      if (_queue.isNotEmpty)
        throw StateError('Sync pending changes before signing out');
      if (_account != null) {
        // Keep only local record associations so signing in again cannot
        // accidentally create duplicates. Shared data is downloaded again.
        _state.remove('group');
        _state.remove('last_sync');
        await _persist();
      }
    });
    await _endSession();
  }

  Future<void> deleteAccount(String expected) async {
    if (_deleting) throw StateError('Account deletion is in progress');
    _deleting = true;
    try {
      await _runningSync;
      if (account != expected) throw StateError('The active account changed');
      final result = await call('delete_account', {'confirm': expected});
      if (result['deleted'] != true)
        throw StateError('Deletion was not confirmed');
      await _forgetDeletedAccount(expected);
    } finally {
      _deleting = false;
    }
  }

  Future<void> _forgetDeletedAccount(String user) async {
    await _local(() async {
      if (account != user) return;
      await ledger.customStatement(
        "DELETE FROM family_local WHERE account IN (?, 'pending_invite')",
        [user],
      );
      _state = {};
      _account = null;
      inviteToken = null;
      error = null;
    });
    if (account == user) await _endSession();
    _changed();
  }

  Future<void> _endSession() async {
    try {
      await client.auth.signOut(scope: SignOutScope.local);
    } on AuthException {
      if (account != null) rethrow;
    }
    try {
      await _googleReady;
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Kuber is already signed out even if Android cannot clear its picker state.
    }
  }

  static final _tokenFormat = RegExp(r'^[a-f0-9]{32}$');

  Uri inviteLink(String token) => origin.replace(path: '/join/$token');

  Future<FamilyJson> preview(String token) async {
    if (account != null) return call('preview', {'token': token});
    final data =
        await client
                .rpc('kuber_family_preview', params: {'invite_token': token})
                .timeout(const Duration(seconds: 12))
            as FamilyJson;
    if (data.isEmpty)
      throw StateError('Ask the family administrator for a fresh invite');
    return data;
  }

  String? inviteCode(String input) {
    final link = Uri.tryParse(input.trim());
    if (link == null ||
        link.originOrEmpty != origin.origin ||
        link.pathSegments.length != 2 ||
        link.pathSegments.first != 'join' ||
        !_tokenFormat.hasMatch(link.pathSegments.last)) {
      return null;
    }
    return link.pathSegments.last;
  }

  bool readInvite(String input) {
    final code = inviteCode(input);
    if (code == null) return false;
    inviteToken = code;
    _changed();
    return true;
  }

  void _acceptLink(Uri link) => readInvite(link.toString());

  void dismissInvite() {
    inviteToken = null;
    unawaited(
      ledger.customStatement(
        "DELETE FROM family_local WHERE account='pending_invite'",
      ),
    );
    _changed();
  }

  String? localOperation(String shareId) =>
      (_bindings[shareId] as FamilyJson?)?['local'] as String?;

  /// Reconnect an own shared entry to the personal ledger on a second device.
  Future<String> attachOwnEntry(FamilyJson item) => _local(() async {
    if (account == null || item['owner'] != account || familyId == null) {
      throw StateError('Only the creator can change this entry');
    }
    final id = item['id'] as String;
    final existing = localOperation(id);
    if (existing != null) return existing;
    final kind = item['kind'] as String;
    final data = item['data'] as FamilyJson;
    final label = data['label'] as String;
    final tags = (data['tags'] as List).cast<String>();
    final amount = data['paise'] as int;
    final note = data['note'] as String;
    final date = DateTime.tryParse(data['date'] as String? ?? '');
    await ledger.transaction(() async {
      if (kind == 'bill') {
        await ledger.add(
          label,
          amount,
          DateTime.tryParse(data['due'] as String? ?? ''),
          invoice: DateTime.tryParse(data['invoice'] as String? ?? ''),
          paidOn: date,
          tags: tags,
          note: note,
          operationId: id,
        );
      } else {
        await ledger.spend(
          label,
          amount,
          date!,
          tags: tags,
          note: note,
          vendor: data['vendor'] as String?,
          operationId: id,
        );
      }
      _bindings[id] = {
        'local': id,
        'kind': kind,
        'active': true,
        'data': await _entry(id, kind),
        'revision': item['revision'],
      };
      await _persist();
    });
    return id;
  });

  bool isShared(String? operation, String kind) =>
      operation != null &&
      _bindings.values.any(
        (value) =>
            value['local'] == operation &&
            value['kind'] == kind &&
            value['active'] == true,
      );

  static String message(Object error) => switch (error) {
    PostgrestException(:final message) => message,
    AuthException(:final message) => message,
    StateError(:final message) => message.toString(),
    _ => 'Could not connect to Family. Try again when you are online.',
  };

  Future<FamilyJson?> _entry(String operation, String kind) async {
    final bill = kind == 'bill';
    final sql = bill
        ? '''
          SELECT b.vendor AS label,NULL AS vendor,b.paise,b.note,b.tags,
          b.due,b.invoice_date AS invoice,e.spent_on AS date
          FROM bills b LEFT JOIN expenses e ON e.bill_id=b.id
          WHERE b.operation_id=? AND b.schedule_id IS NULL
          '''
        : '''
          SELECT description AS label,vendor,paise,note,tags,spent_on AS date,
          NULL AS due,NULL AS invoice FROM expenses
          WHERE operation_id=? AND bill_id IS NULL AND source='manual'
          ''';
    final row = await ledger
        .customSelect(sql, variables: [Variable(operation)])
        .getSingleOrNull();
    if (row == null) return null;
    return {...row.data, 'tags': jsonDecode(row.read<String>('tags'))};
  }

  FamilyJson _enqueue(
    String id,
    String kind,
    FamilyJson? data, {
    int? base,
    String? parent,
  }) {
    final entry = familyRows(group['items'])
        .where((i) => i['id'] == id)
        .firstOrNull;
    final update = <String, dynamic>{
      'operation': newOperationId(),
      'family': familyId,
      'id': id,
      'kind': kind,
      'parent': parent,
      'data': data,
      'removed': data == null,
      'base': base ?? entry?['revision'] ?? 0,
      'when': DateTime.now().toUtc().toIso8601String(),
      'attempted': false,
    };
    _queue.add(update);
    return update;
  }

  /// Commit the personal form and sharing choice in the same SQLite transaction.
  Future<void> saveEntry({
    required List<String> operations,
    required String kind,
    required bool share,
    required Future<void> Function() save,
  }) async {
    final expectedAccount = account;
    final expectedFamily = familyId;
    await _local(() async {
      final before = jsonEncode(_state);
      try {
        await ledger.transaction(() async {
          if (expectedAccount == null ||
              account != expectedAccount ||
              expectedFamily == null ||
              familyId != expectedFamily) {
            throw StateError(
              'Reopen the editor after switching family or account',
            );
          }
          await _checkRestore();
          await save();
          for (final operation in operations) {
            final binding = _bindings.entries
                .where(
                  (entry) =>
                      entry.value['local'] == operation &&
                      entry.value['kind'] == kind &&
                      entry.value['active'] == true,
                )
                .firstOrNull;
            if (binding == null && share) {
              final data = await _entry(operation, kind);
              if (data == null) throw StateError('This entry cannot be shared');
              final id = newOperationId();
              _bindings[id] = {
                'local': operation,
                'kind': kind,
                'active': true,
                'data': null,
                'revision': 0,
              };
              _enqueue(id, kind, data);
            } else if (binding != null && !share) {
              binding.value['active'] = false;
            }
          }
          await _captureChanges();
          await _persist();
        });
      } catch (_) {
        _state = jsonDecode(before) as FamilyJson;
        rethrow;
      }
    });
    _changed();
    unawaited(sync());
  }

  Future<void> _checkRestore() async {
    final epoch = await _readValue('backup_epoch');
    if (_state['backup_epoch'] != epoch) {
      _state.remove('bindings');
      _state['backup_epoch'] = epoch;
    }
  }

  Future<void> _captureChanges() => ledger.transaction(() async {
    await _checkRestore();
    if (familyId == null) return;
    for (final binding in _bindings.entries.toList()) {
      final id = binding.key;
      final link = binding.value as FamilyJson;
      final kind = link['kind'] as String;
      final current = link['active'] == true
          ? await _entry(link['local'] as String, kind)
          : null;
      final pending = _queue.where((op) => op['id'] == id).firstOrNull;
      if (current == null) {
        _queue.removeWhere((op) => op['parent'] == id);
      }
      final revision = link['revision'] as int;
      final confirmed = revision == 0 ? null : link['data'];
      final desired = pending == null ? confirmed : pending['data'];
      if (jsonEncode(current) == jsonEncode(desired)) continue;

      // A request may have reached PostgreSQL even if its response was lost.
      // Keep its ID for reconciliation, never the superseded financial data.
      final previous = <String>[
        if (pending?['previous'] case final List ids) ...ids.cast<String>(),
        if (pending != null && pending['attempted'] != false)
          pending['operation'] as String,
      ];
      if (pending != null) _queue.remove(pending);
      if (previous.isEmpty && jsonEncode(current) == jsonEncode(confirmed)) {
        if (current == null) _bindings.remove(id);
        continue;
      }
      final replacement = _enqueue(id, kind, current, base: revision);
      if (previous.isNotEmpty) replacement['previous'] = previous;
      // A comment may have been queued before its parent was edited.
      final child = _queue.indexWhere((op) => op['parent'] == id);
      if (child >= 0) {
        _queue.removeLast();
        _queue.insert(child, replacement);
      }
    }
  });

  Future<void> comment(
    String parent,
    String text, {
    FamilyJson? original,
  }) async {
    final value = text.trim();
    if (value.runes.length > 30 || (value.isEmpty && original == null)) {
      throw StateError('Enter a comment of up to 30 characters');
    }
    await _local(() async {
      if (familyId == null) throw StateError('Family access is unavailable');
      if (!items.any(
        (item) => item['id'] == parent && item['kind'] != 'comment',
      )) {
        throw StateError('This entry is no longer shared');
      }
      final id = (original?['id'] as String?) ?? newOperationId();
      if (_queue.any((op) => op['id'] == id)) {
        throw StateError('Sync the previous change first');
      }
      _enqueue(
        id,
        'comment',
        value.isEmpty ? null : {'text': value},
        parent: parent,
      );
      await _persist();
    });
    _changed();
    unawaited(sync());
  }

  Future<void> removeRemoteEntry(FamilyJson item) =>
      changeRemoteEntry(item, null);

  // Family-only changes must never create a personal bill or expense for the admin.
  Future<void> changeRemoteEntry(FamilyJson item, FamilyJson? data) async {
    await _local(() async {
      final id = item['id'] as String;
      final current = familyRows(group['items'])
          .where((i) => i['id'] == id)
          .firstOrNull;
      if (current == null ||
          !canManage(current) ||
          current['owner'] != item['owner'] ||
          current['revision'] != item['revision']) {
        throw StateError('This entry changed. Reopen it to continue.');
      }
      if (_queue.any((op) => op['id'] == id)) {
        throw StateError('Sync the previous change first');
      }
      final op = _enqueue(
        id,
        item['kind'] as String,
        data,
        base: item['revision'] as int,
      );
      if (item['owner'] != account) op['original_owner'] = item['owner'];
      try {
        await _persist();
      } catch (_) {
        _queue.remove(op);
        rethrow;
      }
    });
    _changed();
    unawaited(sync());
  }

  Future<void> resolve(FamilyJson op, {required bool retry}) async {
    await _local(() async {
      final current = op['current'] as FamilyJson?;
      if (retry &&
          current != null &&
          current['removed'] != true &&
          canManage(current)) {
        op['base'] = current['revision'];
        op['operation'] = newOperationId();
        op.remove('conflict');
        op.remove('current');
        op.remove('reason');
        op.remove('previous');
        op['attempted'] = false;
      } else {
        _bindings.remove(op['id']);
        _queue.remove(op);
      }
      await _persist();
    });
    _changed();
    unawaited(sync());
  }

  Future<void> sync() =>
      _runningSync ??= _synchronize().whenComplete(() => _runningSync = null);

  /// A snapshot already on its way may predate a membership change.
  Future<void> refreshMembership() async {
    await _runningSync;
    await sync();
  }

  String _visibleState() =>
      jsonEncode([familyId, group['version'] ?? group, _queue, error]);

  Future<void> _synchronize() async {
    final user = account;
    if (_syncing || _deleting || _closed || user == null || user != _account)
      return;
    _syncing = true;
    final before = _visibleState();
    try {
      await _local(() async {
        if (account != user || _account != user) return;
        final local = jsonEncode([_queue, _bindings]);
        await _captureChanges();
        if (local != jsonEncode([_queue, _bindings])) await _persist();
      });
      if (account != user || _account != user) return;
      final remote = await call('state', {
        if (group['version'] != null) ...{
          'family': familyId,
          'version': group['version'],
        },
      });
      error = null;
      await _local(() async {
        if (account != user ||
            _account != user ||
            remote['unchanged'] == true ||
            (remote.isEmpty && group.isEmpty && _state['bound_family'] == null))
          return;
        if (_state['bound_family'] != null &&
            _state['bound_family'] != remote['id']) {
          _state.remove('queue');
          _state.remove('bindings');
        }
        _state['group'] = remote;
        _state['bound_family'] = remote['id'];
        await _persist();
      });
      while (!_closed && account == user && _account == user) {
        final update = await _local(() async {
          if (account != user || _account != user) return null;
          final next = _queue
              .where(
                (op) =>
                    op['conflict'] != true &&
                    (op['parent'] == null ||
                        !_queue.any((parent) => parent['id'] == op['parent'])),
              )
              .firstOrNull;
          if (next != null && next['attempted'] != true) {
            next['attempted'] = true;
            await _persist();
          }
          return next;
        });
        if (update == null) break;
        final request = {...update}
          ..remove('when')
          ..remove('attempted');
        FamilyJson result;
        try {
          result = await call('write', request);
        } on PostgrestException catch (failure) {
          // An invalid entry must not block unrelated queued changes.
          if (failure.code != 'P0001' &&
              failure.code != '22001' &&
              failure.code != '22P02' &&
              failure.code != '22003') {
            rethrow;
          }
          result = {'conflict': true, 'reason': failure.message};
        }
        await _local(() async {
          if (account != user || _account != user) return;
          // The user may have changed or withdrawn this upload in flight.
          if (!_queue.contains(update)) return;
          if (result['conflict'] == true) {
            update['conflict'] = true;
            update['current'] = result['current'];
            update['reason'] = result['reason'];
          } else {
            final item = result['item'] as FamilyJson;
            final id = item['id'];
            final all = familyRows(group['items']);
            final existing = all.indexWhere((e) => e['id'] == id);
            final previousRevision = existing < 0
                ? 0
                : all[existing]['revision'] as int;
            if (previousRevision <= (item['revision'] as int)) {
              if (existing >= 0) all.removeAt(existing);
              if (item['removed'] != true) all.insert(0, item);
              group['items'] = all;
            }
            if (item['removed'] == true) {
              _bindings.remove(id);
            } else if (_bindings[id] case final FamilyJson link) {
              link['revision'] = item['revision'];
              link['data'] = request['data'];
            }
            _queue.remove(update);
          }
          await _captureChanges();
          await _persist();
        });
      }
    } catch (e) {
      if (e is PostgrestException && e.code == 'KU001') {
        await _forgetDeletedAccount(user);
      } else if (account == user) {
        error = message(e);
      }
    } finally {
      _syncing = false;
      if (account == user && before != _visibleState()) _changed();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    unawaited(_links?.cancel());
    unawaited(_auth?.cancel());
    super.dispose();
  }
}

extension on Uri {
  String? get originOrEmpty =>
      scheme == 'https' && hasAuthority ? origin : null;
}
