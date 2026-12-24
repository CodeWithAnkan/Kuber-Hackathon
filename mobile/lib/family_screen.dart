import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, MethodChannel, PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'carbon.dart';
import 'dashboard.dart' show DashboardTotals, HomeFilterBar;
import 'family.dart';
import 'ledger.dart';
import 'planning.dart' show ExpenseCalendar;
import 'family_widgets.dart';

part 'family_dashboard.dart';
part 'family_history.dart';
part 'family_details.dart';
part 'family_invites.dart';

class FamilyUnavailable extends StatelessWidget {
  const FamilyUnavailable({
    super.key,
    required this.opening,
    required this.retry,
    this.topInset = 0,
  });
  final double topInset;
  final bool opening;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    if (opening) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: EdgeInsets.fromLTRB(20, topInset + 20, 20, 120),
      children: [
        Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.groups_outlined, size: 38),
              const SizedBox(height: 12),
              const Text('Family sharing', style: heading),
              const SizedBox(height: 6),
              if (FamilyService.configured) ...[
                const Text(
                  'Kuber couldn’t open Family. Try again.',
                  style: caption,
                ),
                OutlinedButton(
                  onPressed: retry,
                  child: const Text('Try again'),
                ).withPress(),
              ] else
                const Text(
                  'Family sharing needs a configured Kuber build. Your personal entries stay on this device.',
                  style: caption,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({
    super.key,
    required this.family,
    required this.openEntry,
    this.selectPage,
    this.topInset = 0,
  });

  final FamilyService family;
  final Future<void> Function(FamilyJson, FamilyEntryAction) openEntry;
  final double topInset;
  final ValueChanged<int>? selectPage;

  @override
  State<FamilyScreen> createState() => FamilyScreenState();
}

enum FamilyEntryAction { edit, delete, pay, undo }

class FamilyScreenState extends State<FamilyScreen> {
  FamilyService get family => widget.family;

  bool working = false;
  bool opening = false;
  String? _awaitingMembership;

  String? problem;
  String? loadedToken, loadedAccount;
  Future<FamilyJson>? invitation;

  Future<void> act(Future<void> Function() task) async {
    if (working) return;
    setState(() {
      working = true;
      problem = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) setState(() => problem = FamilyService.message(e));
    } finally {
      if (mounted) {
        setState(() {
          working = false;
          opening = false;
        });
      }
    }
  }

  Future<String?> input({required bool joining}) async {
    final route = _FamilyInputRoute(context, family, joining);
    final result = await Navigator.of(context).push(route);
    // Finish dismissing the keyboard and blur before opening the invitation.
    await route.completed;
    return mounted ? result : null;
  }

  Future<void> create() => act(() async {
    if (family.account == null) {
      await family.signIn();
      if (!mounted ||
          family.account == null ||
          family.familyId != null ||
          family.error != null ||
          family.inviteToken != null)
        return;
    }
    final name = await input(joining: false);
    if (name == null || name.isEmpty) return;
    await _openFamily(name: name);
  });

  Future<void> _openFamily({
    String? name,
    String? token,
    bool joined = false,
  }) async {
    final user = family.account;
    setState(() => opening = true);
    if (name != null) {
      await family.call('create', {'name': name});
    } else if (!joined) {
      await family.call('join', {'token': token});
    }
    // Keep the preview in place until the new dashboard can replace it.
    // A failed refresh should retry only the read, never create or join twice.
    _awaitingMembership = user;
    await _refreshMembership();
    if (token != null &&
        family.inviteToken == token &&
        family.account == user) {
      family.dismissInvite();
    }
  }

  Future<void> _refreshMembership() async {
    await family.refreshMembership();
    if (family.error == null || family.familyId != null) {
      _awaitingMembership = null;
    }
  }

  Future<void> paste() => act(() async {
    final link = await input(joining: true);
    if (link != null && !family.readInvite(link)) {
      throw StateError('Paste a valid Kuber Family invitation link');
    }
  });

  Future<void> share(String token) async {
    await Navigator.of(context).push(
      editorRoute<void>(
        context,
        _InviteMember(family: family, token: token, manage: manage),
      ),
    );
  }

  Future<void> invite() => act(() async {
    final response = await family.call('invite');
    if (mounted && family.admin) await share(response['token'] as String);
  });

  Future<void> manage() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FamilyMembers(family: family, share: share),
    );
  }

  Future<void> browse({void Function(DateTime, bool)? add}) async {
    await Navigator.of(context).push(
      editorRoute<void>(
        context,
        _FamilyHistory(
          family: family,
          add: add,
          detail: (item) => detail(item, fromHistory: true),
        ),
      ),
    );
  }

  Future<void> detail(FamilyJson item, {bool fromHistory = false}) async {
    final action = await Navigator.of(context).push(
      editorRoute<FamilyEntryAction>(
        context,
        _FamilyDetails(
          family: family,
          id: item['id'] as String,
          selectPage: fromHistory ? null : widget.selectPage,
        ),
      ),
    );
    if (action == null || !mounted) return;
    final current = family.items
        .where((e) => e['id'] == item['id'])
        .firstOrNull;
    if (current != null && family.canManage(current)) {
      await act(() => widget.openEntry(current, action));
    }
  }

  Widget invitationCard(String token) {
    if (invitation == null ||
        token != loadedToken ||
        family.account != loadedAccount) {
      loadedToken = token;
      loadedAccount = family.account;
      invitation = family.preview(token);
    }
    return FutureBuilder<FamilyJson>(
      key: ValueKey((token, loadedAccount)),
      future: invitation,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        final preview = snapshot.data;
        return _JoinPreview(
          family: family,
          preview: preview,
          opening: opening,
          problem: snapshot.hasError
              ? FamilyService.message(snapshot.error!)
              : problem,
          onConfirm: working
              ? null
              : () => act(() async {
                  if (preview == null) {
                    invitation = family.preview(token);
                    return;
                  }
                  if (family.account == null) {
                    await family.signIn();
                    return;
                  }
                  await _openFamily(
                    token: token,
                    joined: preview['joined'] == true,
                  );
                }),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: family,
    builder: (context, _) {
      final token = family.inviteToken;
      final id = family.familyId;
      final dashboard = token == null && id != null;
      return pageSwitcher(
        context,
        key: ValueKey(family.account),
        milliseconds: 340,
        // Never retain another household's details after leaving a family.
        keepPrevious: dashboard,
        child: KeyedSubtree(
          key: ValueKey((token != null, token == null ? id : null)),
          child: token == null ? _home() : invitationCard(token),
        ),
      );
    },
  );

  Widget _home() {
    final retryMembership =
        family.error != null &&
        _awaitingMembership != null &&
        _awaitingMembership == family.account;
    return RefreshIndicator(
      edgeOffset: widget.topInset,
      onRefresh: family.sync,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, widget.topInset + 16, 20, 160),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (problem != null || family.error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  problem ?? family.error!,
                                  style: caption,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Retry sync',
                                onPressed: working
                                    ? null
                                    : () => act(
                                        retryMembership
                                            ? _refreshMembership
                                            : family.sync,
                                      ),
                                icon: const Icon(Icons.sync),
                              ).withPress(),
                            ],
                          ),
                        ),
                      if (family.familyId == null && !retryMembership)
                        _EmptyFamily(
                          opening: opening,
                          create: working ? null : create,
                          paste: working ? null : paste,
                          signOut: family.account == null || working
                              ? null
                              : () => act(family.signOut),
                        ),
                    ],
                  ),
                ),
                if (family.familyId != null)
                  _FamilyDashboard(
                    key: ValueKey(family.familyId),
                    family: family,
                    manage: manage,
                    invite: working ? null : invite,
                    detail: detail,
                    resolve: (op, retry) =>
                        act(() => family.resolve(op, retry: retry)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FamilyMembers extends StatefulWidget {
  const _FamilyMembers({required this.family, required this.share});
  final FamilyService family;
  final Future<void> Function(String) share;
  @override
  State<_FamilyMembers> createState() => _FamilyMembersState();
}

class _FamilyMembersState extends State<_FamilyMembers> {
  Future<FamilyJson>? invites;
  String? error;
  bool busy = false;
  FamilyService get family => widget.family;

  @override
  void initState() {
    super.initState();
    if (family.admin) invites = family.call('invites');
  }

  Future<void> action(String action, String question, FamilyJson args) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final confirmed = await confirmChange(
        context,
        question,
        'This changes access to the family group.',
        'Confirm',
      );
      if (!confirmed) return;
      if (action == 'leave') {
        await family.sync();
        if (family.pending > 0)
          throw StateError('Sync pending changes before leaving');
      }
      await family.call(action, args);
      await family.refreshMembership();
      if (mounted) invites = family.admin ? family.call('invites') : null;
    } catch (e) {
      error = FamilyService.message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: family,
    builder: (context, _) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(family.familyName ?? 'Family', style: heading),
          if (error != null) Text(error!, style: caption),
          for (final member in family.members)
            ListTile(
              title: Text(member['name'] as String),
              subtitle: member['id'] == family.group['admin']
                  ? const Text('Administrator')
                  : null,
              trailing: family.admin && member['id'] != family.account
                  ? PopupMenuButton<String>(
                      enabled: !busy,
                      onSelected: (value) => action(
                        value,
                        value == 'remove'
                            ? 'Remove ${member['name']}?'
                            : 'Transfer administration to ${member['name']}?',
                        {'account': member['id']},
                      ),
                      itemBuilder: (_) => const [
                        PressMenuItem(
                          value: 'transfer',
                          child: Text('Make administrator'),
                        ),
                        PressMenuItem(
                          value: 'remove',
                          child: Text('Remove member'),
                        ),
                      ],
                    ).withPress()
                  : null,
            ),
          if (family.admin)
            FutureBuilder<FamilyJson>(
              future: invites,
              builder: (context, snapshot) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Unused invite links', style: heading),
                  if (snapshot.hasError)
                    Text(
                      FamilyService.message(snapshot.error!),
                      style: caption,
                    ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator(),
                  for (final link in familyRows(snapshot.data?['links']))
                    ListTile(
                      title: const Text('Single-use invite'),
                      subtitle: Text(
                        'Expires ${shortDate(DateTime.parse(link['expires'] as String).toLocal())}',
                      ),
                      trailing: Wrap(
                        children: [
                          IconButton(
                            tooltip: 'Share link',
                            onPressed: () async {
                              try {
                                await widget.share(link['token'] as String);
                              } catch (e) {
                                if (mounted)
                                  setState(
                                    () => error = FamilyService.message(e),
                                  );
                              }
                            },
                            icon: const Icon(Icons.share_outlined),
                          ).withPress(),
                          IconButton(
                            tooltip: 'Revoke link',
                            onPressed: busy
                                ? null
                                : () => action('revoke', 'Revoke invitation?', {
                                    'token': link['token'],
                                  }),
                            icon: const Icon(Icons.link_off_outlined),
                          ).withPress(),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (!family.admin && family.familyId != null)
            TextButton(
              onPressed: busy
                  ? null
                  : () => action('leave', 'Leave this family?', {}),
              child: const Text('Leave family'),
            ).withPress(),
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    try {
                      await family.sync();
                      await family.signOut();
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (mounted)
                        setState(() => error = FamilyService.message(e));
                    }
                  },
            child: const Text('Sign out'),
          ).withPress(),
        ],
      ),
    ),
  );
}
