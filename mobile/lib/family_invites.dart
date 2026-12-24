part of 'family_screen.dart';

class _FamilyInputRoute extends RawDialogRoute<String>
    with GlassBarrier<String> {
  _FamilyInputRoute(BuildContext context, FamilyService family, bool joining)
    : super(
        barrierLabel: MaterialLocalizations.of(context)
            .modalBarrierDismissLabel,
        barrierColor: const Color(0x78000000),
        transitionDuration: motionDuration(context, 245),
        pageBuilder: (_, _, _) => _FamilyInput(family, joining),
        transitionBuilder: (_, animation, _, child) {
          final eased = animation.drive(
            CurveTween(curve: Curves.easeInOutCubic),
          );
          return FadeTransition(
            opacity: eased,
            child: ScaleTransition(
              scale: Tween(begin: .965, end: 1.0).animate(eased),
              child: child,
            ),
          );
        },
      );
}

class _FamilyInput extends StatefulWidget {
  const _FamilyInput(this.family, this.joining);
  final FamilyService family;
  final bool joining;

  @override
  State<_FamilyInput> createState() => _FamilyInputState();
}

class _FamilyInputState extends State<_FamilyInput> {
  final controller = TextEditingController();
  EdgeInsets keyboard = EdgeInsets.zero;
  String? error;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> paste() async {
    try {
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text
          ?.trim();
      if (!mounted) return;
      if (text != null && text.isNotEmpty) {
        controller.text = text;
        setState(() => error = null);
        return;
      }
    } on PlatformException {
      if (!mounted) return;
    }
    setState(() => error = 'Copy a Kuber invitation link first.');
  }

  void submit() {
    if (ModalRoute.isCurrentOf(context) != true) return;
    final text = controller.text.trim();
    if (widget.joining && widget.family.inviteCode(text) == null) {
      setState(() => error = 'Enter a valid Kuber invitation link.');
    } else if (text.isEmpty) {
      setState(() => error = 'Enter your family name.');
    } else {
      Navigator.pop(context, text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final joining = widget.joining;
    // Avoid recentering the dialog mid-fade as the keyboard retracts.
    final media = MediaQuery.of(context);
    if (ModalRoute.isCurrentOf(context) == true) keyboard = media.viewInsets;
    return MediaQuery(
      data: media.copyWith(viewInsets: keyboard),
      child: LedgerDialog(
        title: joining ? 'Join with a link' : 'Create a family',
        glass: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              joining
                  ? 'Paste your invitation to preview the family before joining.'
                  : 'Choose a name everyone in your family will recognize.',
              style: caption,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: joining ? TextInputType.url : TextInputType.text,
              textInputAction: TextInputAction.done,
              autocorrect: !joining,
              enableSuggestions: !joining,
              maxLength: joining ? null : 50,
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                labelText: joining ? 'Invitation link' : 'Family name',
                prefixIcon: Icon(joining ? Icons.link : Icons.group_outlined),
                suffixIcon: joining
                    ? IconButton(
                        tooltip: 'Paste link',
                        icon: const Icon(Icons.content_paste_rounded),
                        onPressed: paste,
                      ).withPress()
                    : null,
                errorText: error,
                errorMaxLines: 2,
              ),
            ),
          ],
        ),
        actions: FormActions(
          onSave: submit,
          label: joining ? 'Preview' : 'Create',
        ),
      ),
    );
  }
}

AppBar _familyBar(String title, String role) => AppBar(
  automaticallyImplyLeading: false,
  centerTitle: true,
  titleSpacing: 0,
  leadingWidth: 68,
  leading: Padding(
    padding: const EdgeInsets.only(left: 20, right: 8, top: 8, bottom: 8),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: .05),
        border: Border.all(color: Colors.white10),
      ),
      child: BackButton().withPress(),
    ),
  ),
  shape: const Border(bottom: BorderSide(color: Colors.white10)),
  title: Text(title, style: familyTitle),
  actions: [
    Padding(padding: const EdgeInsets.only(right: 20), child: FamilyPill(role)),
  ],
);

class _JoinPreview extends StatelessWidget {
  const _JoinPreview({
    required this.family,
    required this.preview,
    required this.problem,
    required this.onConfirm,
    required this.opening,
  });
  final FamilyService family;
  final FamilyJson? preview;
  final String? problem;
  final bool opening;
  final VoidCallback? onConfirm;
  @override
  Widget build(BuildContext context) {
    final signedIn = family.account != null;
    final joined = preview?['joined'] == true;
    final name = preview?['name'] as String? ?? 'Family invitation';
    final count =
        preview?['member_count'] ?? (joined ? family.members.length : null);
    final identity =
        family.client.auth.currentUser?.email ?? family.accountName;
    Widget stat(String key, String value) => Expanded(
      child: FamilyCard(
        radius: 12,
        padding: 12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(key, style: familySmall),
            const SizedBox(height: 2),
            Text(value, style: familyTitle.copyWith(fontSize: 15)),
          ],
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  FamilyCard(
                    hero: true,
                    padding: 24,
                    child: Column(
                      children: [
                        const TileIcon(Icons.group_add_outlined, size: 64),
                        const SizedBox(height: 16),
                        if (preview?['inviter'] case final String inviter) ...[
                          FamilyPill('Invited by $inviter'),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -.48,
                          ),
                        ),
                        if (preview != null) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'View shared household expenses, outstanding bills, and add entries together.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: silver,
                              height: 1.6,
                            ),
                          ),
                          const Divider(height: 36, color: Colors.white10),
                          Row(
                            children: [
                              stat(
                                'Members',
                                count == null ? 'Invite only' : '$count active',
                              ),
                              const SizedBox(width: 12),
                              stat('Personal Data', 'Stays private'),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (problem != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        problem!,
                        style: caption,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (!signedIn && preview != null) ...[
                    FamilyCard(
                      padding: 14,
                      radius: 12,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_circle_outlined,
                            size: 20,
                            color: silver,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Sign in to confirm your spot in $name. You’ll return right here to join.',
                              style: familyHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FamilyButton(
                    opening
                        ? 'Opening family…'
                        : preview == null
                        ? 'Try again'
                        : joined
                        ? 'Open family'
                        : signedIn
                        ? 'Join family'
                        : 'Continue with Google',
                    preview == null
                        ? Icons.refresh
                        : signedIn
                        ? Icons.check_circle_outline
                        : null,
                    onConfirm,
                  ),
                  if (signedIn && identity != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Signed in as $identity',
                      style: familyHint,
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const Spacer(),
                  TextButton(
                    onPressed: opening ? null : family.dismissInvite,
                    child: const Text('Not now', style: caption),
                  ).withPress(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteMember extends StatelessWidget {
  const _InviteMember({
    required this.family,
    required this.token,
    required this.manage,
  });
  final FamilyService family;
  final String token;
  final VoidCallback manage;
  static const channel = MethodChannel('kuberai/family');
  String get link => family.inviteLink(token).toString();

  Future<void> copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: coal,
          behavior: SnackBarBehavior.floating,
          content: Text('Invite link copied', style: TextStyle(color: ice)),
        ),
      );
  }

  Future<void> share(BuildContext context, String target) async {
    final text = 'Join ${family.familyName} on Kuber\n$link';
    try {
      if (target != 'More apps' &&
          await channel.invokeMethod<bool>('shareInvite', {
                'target': target,
                'text': text,
              }) ==
              true)
        return;
      await SharePlus.instance.share(ShareParams(text: text));
    } on PlatformException {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not share. Copy the link instead.'),
          ),
        );
    }
  }

  Future<void> targets(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xff191a1c),
    builder: (ctx) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            FamilyCard(
              padding: 12,
              child: Row(
                children: [
                  const TileIcon(Icons.link),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Join ${family.familyName} on Kuber',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: familyTitle.copyWith(fontSize: 13),
                        ),
                        Text(
                          link.replaceFirst('https://', ''),
                          style: familySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  FamilyPill(
                    'Copy',
                    onTap: () {
                      Navigator.pop(ctx);
                      copy(context);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text('Share via', style: familyHint),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, icon) in const [
                  ('WhatsApp', Icons.chat_outlined),
                  ('Messages', Icons.sms_outlined),
                  ('Gmail', Icons.mail_outline),
                  ('More apps', Icons.more_horiz),
                ])
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        share(context, label);
                      },
                      child: Column(
                        children: [
                          TileIcon(icon, size: 52),
                          const SizedBox(height: 8),
                          Text(
                            label,
                            style: const TextStyle(fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ).withPress(),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: _familyBar('Invite Member', 'Admin'),
    body: Container(
      decoration: familyBackground,
      child: ListenableBuilder(
        listenable: family,
        builder: (context, _) {
          if (!family.admin)
            return const Center(child: Text('Administrator access required.'));
          final admin = family.members
              .where((m) => m['id'] == family.account)
              .firstOrNull;
          return ListView(
            padding: inset,
            children: [
              FamilyCard(
                onTap: manage,
                child: Row(
                  children: [
                    const TileIcon(Icons.group_outlined, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(family.familyName!, style: familyTitle),
                          Text(
                            '${_count(family.members.length, "member")} · Admin ${admin?["name"] ?? "You"}',
                            style: familyHint,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: silver),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FamilyCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Invite Link', style: familyHint),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => copy(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: coal,
                          border: Border.all(color: Colors.white10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                link,
                                style: const TextStyle(fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.content_copy,
                              size: 18,
                              color: silver,
                            ),
                          ],
                        ),
                      ),
                    ).withPress(),
                    const SizedBox(height: 12),
                    FamilyButton(
                      'Share invite link',
                      Icons.share_outlined,
                      () => targets(context),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
