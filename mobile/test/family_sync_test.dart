import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuberai_mobile/family.dart';
import 'package:kuberai_mobile/ledger.dart';
import 'package:kuberai_mobile/main.dart';
import 'package:kuberai_mobile/carbon.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
    'Home explains missing Family settings and keeps Personal available',
    (tester) async {
      final ledger = Ledger(NativeDatabase.memory());
      addTearDown(ledger.close);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: carbonTheme(),
            home: LedgerScreen(ledger: ledger),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Family'));
      await tester.pumpAndSettle();
      expect(find.textContaining('configured Kuber build'), findsOneWidget);
      await tester.tap(find.text('Personal'));
      await tester.pumpAndSettle();
      expect(find.text('No outstanding bills.'), findsOneWidget);
    },
    skip: FamilyService.configured,
  );

  group('native Google sign-in', () {
    final google = _GooglePicker();
    final original = GoogleSignInPlatform.instance;
    late FamilyService family;
    late List<http.Request> requests;

    setUpAll(() => GoogleSignInPlatform.instance = google);
    tearDownAll(() => GoogleSignInPlatform.instance = original);

    setUp(() async {
      google.failure = null;
      google.idToken = 'test-id-token';
      requests = [];
      final ledger = Ledger(NativeDatabase.memory());
      addTearDown(ledger.close);
      final client = SupabaseClient(
        'https://family-test.invalid',
        'test-publishable-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/auth/v1/logout') return _json(request, {});
          return _json(request, jsonDecode(_session()) as FamilyJson);
        }),
      );
      addTearDown(client.dispose);
      family = FamilyService(ledger, client, Uri.https('join.example.test'));
      addTearDown(family.dispose);
      await family.loadCache();
    });

    test(
      'cancel and retry preserve an invite without joining or redirecting',
      () async {
        final token = 'a' * 32;
        expect(family.readInvite(family.inviteLink(token).toString()), isTrue);
        google.failure = GoogleSignInExceptionCode.canceled;
        await family.signIn();
        expect(family.account, isNull);
        expect(requests, isEmpty);
        expect(family.inviteToken, token);

        google.failure = null;
        await family.signIn();
        expect(google.initializations, 1);
        expect(family.account, _account);
        expect(family.inviteToken, token);
        final request = requests.single;
        expect(request.url.path, '/auth/v1/token');
        expect(request.url.queryParameters, {'grant_type': 'id_token'});
        final body = jsonDecode(request.body) as FamilyJson;
        expect(body['provider'], 'google');
        expect(body['id_token'], google.idToken);

        await family.loadCache();
        await family.signOut();
        expect(family.account, isNull);
        expect(google.signOuts, 1);
      },
    );

    test(
      'missing credentials and setup errors never start a session',
      () async {
        google.idToken = null;
        await expectLater(family.signIn(), throwsStateError);
        google.failure = GoogleSignInExceptionCode.clientConfigurationError;
        await expectLater(family.signIn(), throwsStateError);
        expect(family.account, isNull);
        expect(requests, isEmpty);
      },
    );
  });

  group('changes before reconnect', () {
    late Ledger ledger;
    late _FamilyServer server;
    late SupabaseClient client;
    late FamilyService service;
    final date = DateTime(2025, 1, 10);
    final operation = newOperationId();

    Future<void> restart() async {
      service = FamilyService(ledger, client, Uri.https('join.example.test'));
      await service.loadCache();
    }

    setUp(() async {
      ledger = Ledger(NativeDatabase.memory());
      server = _FamilyServer();
      client = SupabaseClient(
        'https://family-test.invalid',
        'test-publishable-key',
        httpClient: MockClient(server.respond),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      await client.auth.recoverSession(_session());
      await restart();
      await service.sync();
      server.offline = true;
    });

    tearDown(() async {
      await service.sync();
      service.dispose();
      await client.dispose();
      await ledger.close();
    });

    Future<void> save(int amount, {bool share = true}) async {
      final previous = (await ledger.standaloneExpenses()).firstOrNull;
      await service.saveEntry(
        operations: [operation],
        kind: 'expense',
        share: share,
        save: () => previous == null
            ? ledger.spend('Groceries', amount, date, operationId: operation)
            : ledger.updateExpense(
                previous,
                'Groceries',
                amount,
                date,
                tags: [],
              ),
      );
      await service.sync();
    }

    test(
      'unchanged polling skips refresh and membership changes rebuild',
      () async {
        server.offline = false;
        server.version = 1;
        await service.sync();
        var notifications = 0;
        service.addListener(() => notifications++);
        await service.sync();
        expect(server.unchanged, 1);
        expect(notifications, 0);
        server.version = 2;
        await service.sync();
        expect(notifications, 1);
      },
    );

    test(
      'cloud deletion clears only this account and keeps personal data',
      () async {
        await save(85000);
        await ledger.add('Power', 12000, date);
        await ledger.customStatement(
          "INSERT INTO family_local VALUES ('other', '{}')",
        );
        await expectLater(service.deleteAccount(_account), throwsA(anything));
        expect(service.pending, 1);
        expect(service.account, _account);
        server.offline = false;
        await service.deleteAccount(_account);
        expect(service.account, isNull);
        expect(service.pending, 0);
        expect(service.items, isEmpty);
        final cache = await ledger
            .customSelect("select account from family_local")
            .get();
        expect(cache.single.read<String>('account'), 'other');
        expect((await ledger.overview(date)).spent, 85000);
        expect((await ledger.bills()).single.paise, 12000);
        expect(server.writes, isEmpty);
      },
    );

    test(
      'admin payment stays in Family and preserves former authorship',
      () async {
        server.offline = false;
        final id = newOperationId();
        server.entries[id] = {
          'id': id,
          'owner': 'former',
          'author': 'Former',
          'revision': 1,
          'kind': 'bill',
          'data': {'date': null, 'label': 'Water', 'paise': 85000, 'tags': []},
        };
        await service.sync();
        final item = service.items.single;
        expect(service.canManage(item), isTrue);
        expect(service.canManage({...item, 'kind': 'comment'}), isFalse);
        server.offline = true;
        await service.changeRemoteEntry(item, {
          ...item['data'] as FamilyJson,
          'date': day(date),
        });
        await service.sync();
        expect(service.items.single['owner'], 'former');
        expect(service.items.single['author'], 'Former');
        expect(service.pending, 1);
        server.offline = false;
        await service.sync();
        expect(server.writes.single['original_owner'], 'former');
        expect(service.pending, 0);
        expect((await ledger.bills()), isEmpty);
        expect((await ledger.overview(date)).spent, 0);
      },
    );

    test('only the final amount is sent, before dependent comments', () async {
      await save(85000);
      await service.comment(
        service.items.single['id'] as String,
        'Check total',
      );
      await save(70000);
      expect(service.items.first['data']['paise'], 70000);
      expect((await ledger.overview(date)).spent, 70000);
      service.dispose();
      await restart();
      expect(service.items.first['data']['paise'], 70000);
      server.offline = false;
      await service.sync();
      expect(server.writes.map((row) => row['kind']), ['expense', 'comment']);
      expect(server.writes.first['data']['paise'], 70000);
      expect(service.pending, 0);
    });

    test('withdrawing a new expense and comment sends neither', () async {
      await save(85000);
      await service.comment(service.items.single['id'] as String, 'Private');
      await save(70000, share: false);
      expect(service.pending, 0);
      expect(service.items, isEmpty);
      service.dispose();
      await restart();
      server.offline = false;
      await service.sync();
      expect(server.writes, isEmpty);
      expect((await ledger.overview(date)).spent, 70000);
    });

    test('a paid then deleted offline bill never reaches Family', () async {
      await service.saveEntry(
        operations: [operation],
        kind: 'bill',
        share: true,
        save: () => ledger.add('Power', 12000, date, operationId: operation),
      );
      await service.sync();
      await ledger.pay((await ledger.bills()).single.id, date);
      await service.sync();
      expect(service.items.single['data']['date'], day(date));
      await ledger.deleteBill((await ledger.bills()).single);
      await service.sync();
      expect(service.items, isEmpty);
      server.offline = false;
      await service.sync();
      expect(server.writes, isEmpty);
    });

    test('withdrawing a published expense discards the offline edit', () async {
      server.offline = false;
      await save(85000);
      server.offline = true;
      await save(70000);
      await save(65000, share: false);
      server.offline = false;
      await service.sync();
      expect(server.writes, hasLength(2));
      expect(server.writes.last['data'], isNull);
      expect(server.writes.last['removed'], true);
      expect(service.items, isEmpty);
      expect((await ledger.overview(date)).spent, 65000);
    });

    test('a withdrawal supersedes a lost acknowledgement without resending the purchase', () async {
      server.offline = false;
      server.dropAcknowledgement = true;
      await save(85000);
      server.offline = true;
      await save(70000, share: false);
      service.dispose();
      await restart();
      server.offline = false;
      await service.sync();
      expect(server.writes, hasLength(2));
      expect(server.writes.last['previous'], [
        server.writes.first['operation'],
      ]);
      expect(server.writes.last['data'], isNull);
      expect(server.entries.values.single['removed'], true);
      expect(service.pending, 0);
    });

    test('an edit that races a write wins without an extra purchase', () async {
      await save(85000);
      server.offline = false;
      server.pause = Completer<void>();
      final upload = service.sync();
      await server.started.future.timeout(const Duration(seconds: 5));
      final original = (await ledger.standaloneExpenses()).single;
      await service.saveEntry(
        operations: [operation],
        kind: 'expense',
        share: true,
        save: () =>
            ledger.updateExpense(original, 'Groceries', 70000, date, tags: []),
      );
      expect(service.items.single['data']['paise'], 70000);
      server.pause!.complete();
      await upload;
      expect(server.entries.values.single['data']['paise'], 70000);
      expect(service.pending, 0);
    });
  });

  test(
    'offline sharing survives restart and retries a lost acknowledgement',
    () async {
      final ledger = Ledger(NativeDatabase.memory());
      addTearDown(ledger.close);
      final server = _FamilyServer();
      final client = SupabaseClient(
        'https://family-test.invalid',
        'test-publishable-key',
        httpClient: MockClient(server.respond),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(client.dispose);
      await client.auth.recoverSession(_session());
      final service = FamilyService(
        ledger,
        client,
        Uri.https('join.example.test'),
      );
      await service.loadCache();
      expect(service.account, _account);
      expect(await service.call('state'), containsPair('id', _family));
      await service.sync();
      expect(service.familyId, _family, reason: service.error);
      server.offline = true;
      final date = DateTime(2026, 12, 21);
      final expenseId = newOperationId();
      final billId = newOperationId();
      await ledger.spend('Private', 500, date);
      await service.saveEntry(
        operations: [expenseId],
        kind: 'expense',
        share: true,
        save: () =>
            ledger.spend('Groceries', 85000, date, operationId: expenseId),
      );
      await service.saveEntry(
        operations: [billId],
        kind: 'bill',
        share: true,
        save: () => ledger.add('Power', 12000, date, operationId: billId),
      );
      await service.sync();
      expect(service.pending, 2);
      expect(service.items.length, 2);
      expect((await ledger.overview(date)).spent, 85500);
      expect(server.entries, isEmpty);
      service.dispose();

      final restarted = FamilyService(
        ledger,
        client,
        Uri.https('join.example.test'),
      );
      addTearDown(restarted.dispose);
      await restarted.loadCache();
      expect(restarted.pending, 2);
      server.offline = false;
      server.dropAcknowledgement = true;
      await restarted.sync();
      expect(server.entries.length, 1);
      expect(restarted.pending, 2);
      await restarted.sync();
      expect(restarted.pending, 0);
      expect(server.entries.length, 2);
      expect(server.retries, 1);
      expect((await ledger.overview(date)).spent, 85500);

      final bill = (await ledger.bills()).single;
      await ledger.pay(bill.id, date);
      await restarted.sync();
      expect(server.bill['data']['date'], day(date));
      expect((await ledger.overview(date)).spent, 97500);
      await ledger.undoPayment((await ledger.bills()).single);
      await restarted.sync();
      expect(server.bill['data']['date'], isNull);
      expect((await ledger.overview(date)).spent, 85500);

      await restarted.saveEntry(
        operations: [expenseId],
        kind: 'expense',
        share: false,
        save: () async {},
      );
      await restarted.sync();
      expect(restarted.items.single['kind'], 'bill');
      expect((await ledger.overview(date)).spent, 85500);
      expect(
        server.entries.values.any((e) => e['data']?['label'] == 'Private'),
        isFalse,
      );
    },
  );
}

const _account = '10000000-0000-4000-8000-000000000001';
const _family = '20000000-0000-4000-8000-000000000001';

String _session() {
  final expires = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  final payload = base64Url.encode(utf8.encode(jsonEncode({'exp': expires})));
  return jsonEncode({
    'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.test',
    'refresh_token': 'test',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': {
      'id': _account,
      'app_metadata': {},
      'user_metadata': {},
      'created_at': '',
    },
  });
}

class _GooglePicker extends GoogleSignInPlatform {
  int initializations = 0, signOuts = 0;
  GoogleSignInExceptionCode? failure;
  String? idToken;

  @override
  Future<void> init(InitParameters params) async {
    initializations++;
    expect(params.serverClientId, FamilyService.googleWebClientId);
  }

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    if (failure case final code?) throw GoogleSignInException(code: code);
    return AuthenticationResults(
      user: const GoogleSignInUserData(email: 'user@example.test', id: 'test'),
      authenticationTokens: AuthenticationTokenData(idToken: idToken),
    );
  }

  @override
  Future<void> signOut(SignOutParams params) async {
    signOuts++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FamilyServer {
  int? version;
  int unchanged = 0;
  bool offline = false;
  bool dropAcknowledgement = false;
  int retries = 0;
  final entries = <String, FamilyJson>{};
  final receipts = <String, FamilyJson>{};
  final writes = <FamilyJson>[];
  Completer<void>? pause;
  final started = Completer<void>();
  FamilyJson get bill =>
      entries.values.singleWhere((row) => row['kind'] == 'bill');

  Future<http.Response> respond(http.Request request) async {
    if (offline) throw const SocketException('Offline');
    if (request.url.path == '/auth/v1/logout') return _json(request, {});
    final body = jsonDecode(request.body) as FamilyJson;
    if (body['action'] == 'delete_account') {
      expect(body['args']['confirm'], _account);
      return _json(request, {'deleted': true});
    }
    if (body['action'] == 'state') {
      if (version != null &&
          body['args']['version'] == version &&
          body['args']['family'] == _family) {
        unchanged++;
        return _json(request, {'unchanged': true});
      }
      return _json(request, {
        'id': _family,
        'name': 'Test Family',
        if (version != null) 'version': version,
        'admin': _account,
        'items': entries.values.where((row) => row['removed'] != true).toList(),
      });
    }
    expect(body['action'], 'write');
    final args = body['args'] as FamilyJson;
    writes.add(args);
    final operation = args['operation'] as String;
    final id = args['id'] as String;
    if (receipts[operation] case final FamilyJson receipt) {
      retries++;
      return _json(request, receipt);
    }
    final revision = entries[id]?['revision'] as int? ?? 0;
    if (args['base'] != revision) {
      final previous = (args['previous'] as List?) ?? [];
      expect(
        previous.any((id) => receipts[id]?['item']?['revision'] == revision),
        isTrue,
      );
    }
    final row = {
      ...args,
      'owner': entries[id]?['owner'] ?? _account,
      'author': entries[id]?['author'] ?? 'Test member',
      'revision': revision + 1,
      'updated': '2026-12-21T12:00:00Z',
    };
    entries[id] = row;
    final receipt = receipts[operation] = {'item': row};
    if (!started.isCompleted) started.complete();
    await pause?.future;
    if (dropAcknowledgement) {
      dropAcknowledgement = false;
      throw const SocketException(
        'The server applied the write before disconnecting',
      );
    }
    return _json(request, receipt);
  }
}

http.Response _json(http.Request request, FamilyJson value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
  request: request,
);
