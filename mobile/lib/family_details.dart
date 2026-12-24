part of 'family_screen.dart';

class _FamilyDetails extends StatefulWidget {
  const _FamilyDetails({
    required this.family,
    required this.id,
    required this.selectPage,
  });
  final FamilyService family;
  final String id;
  final ValueChanged<int>? selectPage;
  @override
  State<_FamilyDetails> createState() => _FamilyDetailsState();
}

class _FamilyDetailsState extends State<_FamilyDetails> {
  FamilyService get family => widget.family;
  bool? showComments;
  bool saving = false, top = false;
  final controller = TextEditingController();
  final focus = FocusNode();
  final votes = <String, int>{};
  FamilyJson? editing;
  String? error;

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  void reset() {
    editing = null;
    controller.clear();
    error = null;
  }

  Future<void> save({FamilyJson? delete}) async {
    if (saving || (delete == null && controller.text.trim().isEmpty)) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await family.comment(
        widget.id,
        delete == null ? controller.text : '',
        original: delete ?? editing,
      );
      if (mounted && (delete == null || editing?['id'] == delete['id']))
        reset();
    } catch (e) {
      if (mounted) error = FamilyService.message(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: family,
    builder: (context, _) {
      final items = family.items;
      final entry = items.where((i) => i['id'] == widget.id).firstOrNull;
      if (entry == null)
        return Scaffold(
          appBar: AppBar(leading: appBackButton(context)),
          body: const Center(child: Text('This item is no longer shared.')),
        );
      final creator = entry['owner'] == family.account;
      final own = family.canManage(entry);
      final bill = entry['kind'] == 'bill';
      final data = entry['data'] as FamilyJson;
      final comments = items.where((i) => i['parent'] == widget.id).toList()
        ..sort((a, b) {
          if (top) {
            final compare = (votes[b['id']] ?? 0).compareTo(
              votes[a['id']] ?? 0,
            );
            if (compare != 0) return compare;
          }
          return _time(b).compareTo(_time(a));
        });
      final open = showComments ?? !own;
      final date = _dateOf(entry);
      final recorded =
          'Recorded by ${entry['author']}${creator ? ' (You)' : ''}';
      final stamp = date.isEmpty
          ? ''
          : '${data['date'] == null ? 'Due ' : ''}${displayDate(date)}';
      final tags = (data['tags'] as List).cast<String>();
      return Scaffold(
        appBar: _familyBar(
          bill ? 'Bill Details' : 'Expense Details',
          creator
              ? 'Owner'
              : own
              ? 'Admin'
              : 'View only',
        ),
        extendBody: true,
        bottomNavigationBar: own && !open && widget.selectPage != null
            ? IceNav(0, (index) {
                Navigator.pop(context);
                widget.selectPage!(index);
              })
            : null,
        body: Container(
          decoration: familyBackground,
          child: SafeArea(
            bottom: false,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, open ? 20 : 128),
                    children: [
                      if (own)
                        FamilyCard(
                          hero: true,
                          padding: 24,
                          child: Column(
                            children: [
                              TileIcon(_icon(data), size: 48),
                              const SizedBox(height: 12),
                              Text(
                                data['label'] as String,
                                style: heading.copyWith(fontSize: 20),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              _Amount(data['paise'] as int, 40, center: true),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                alignment: WrapAlignment.center,
                                children: [
                                  if (stamp.isNotEmpty) FamilyPill(stamp),
                                  FamilyPill(recorded),
                                ],
                              ),
                            ],
                          ),
                        )
                      else
                        FamilyCard(
                          padding: 20,
                          child: Row(
                            children: [
                              TileIcon(_icon(data), size: 44),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data['label'] as String,
                                      style: familyTitle.copyWith(fontSize: 17),
                                    ),
                                    Text(
                                      [
                                        recorded,
                                        if (stamp.isNotEmpty) stamp,
                                      ].join(' · '),
                                      style: familyHint,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                flex: 2,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: _Amount(data['paise'] as int, 22),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      FamilyCard(
                        radius: 12,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            field(
                              'Shared with',
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.group_outlined,
                                    size: 16,
                                    color: silver,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      family.familyName!,
                                      textAlign: TextAlign.right,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (tags.isNotEmpty) ...[
                              const Divider(height: 26, color: Colors.white10),
                              field(
                                'Category',
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    for (final t in tags)
                                      FamilyPill(titleCase(t)),
                                  ],
                                ),
                              ),
                            ],
                            if (data['vendor'] case final String vendor) ...[
                              const Divider(height: 26, color: Colors.white10),
                              field(
                                'Vendor',
                                Text(vendor, textAlign: TextAlign.right),
                              ),
                            ],
                            if (bill) ...[
                              const Divider(height: 26, color: Colors.white10),
                              field(
                                'Payment',
                                Text(
                                  data['date'] == null ? 'Outstanding' : 'Paid',
                                ),
                              ),
                              if (data['due'] != null &&
                                  data['date'] != null) ...[
                                const Divider(
                                  height: 26,
                                  color: Colors.white10,
                                ),
                                field(
                                  'Due',
                                  Text(displayDate(data['due'] as String)),
                                ),
                              ],
                              if (data['invoice']
                                  case final String invoice) ...[
                                const Divider(
                                  height: 26,
                                  color: Colors.white10,
                                ),
                                field(
                                  'Invoice date',
                                  Text(displayDate(invoice)),
                                ),
                              ],
                            ],
                            if ((data['note'] as String? ?? '').isNotEmpty) ...[
                              const Divider(height: 26, color: Colors.white10),
                              const Text('NOTE', style: familySmall),
                              const SizedBox(height: 4),
                              insetBox(Text(data['note'] as String)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (own) ...[
                        Row(
                          children: [
                            Expanded(
                              child: FamilyButton(
                                'Edit',
                                Icons.edit_outlined,
                                () => Navigator.pop(
                                  context,
                                  FamilyEntryAction.edit,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FamilyButton(
                                'Delete',
                                Icons.delete_outline,
                                () => Navigator.pop(
                                  context,
                                  FamilyEntryAction.delete,
                                ),
                                secondary: true,
                                danger: true,
                              ),
                            ),
                          ],
                        ),
                        if (bill) ...[
                          const SizedBox(height: 12),
                          FamilyButton(
                            data['date'] == null
                                ? 'Mark as paid'
                                : 'Undo payment',
                            Icons.payments_outlined,
                            () => Navigator.pop(
                              context,
                              data['date'] == null
                                  ? FamilyEntryAction.pay
                                  : FamilyEntryAction.undo,
                            ),
                            secondary: true,
                          ),
                        ],
                        const SizedBox(height: 16),
                      ],
                      if (!open)
                        FamilyCard(
                          radius: 12,
                          onTap: () => setState(() => showComments = true),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Family Comments',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _count(comments.length, 'comment'),
                                    style: familySmall,
                                  ),
                                ],
                              ),
                              if (comments.isEmpty) ...[
                                const SizedBox(height: 12),
                                const Text('Add a comment', style: familyHint),
                              ],
                              for (final c in comments) ...[
                                const SizedBox(height: 8),
                                insetBox(
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c['author'] as String,
                                              style: familyTitle.copyWith(
                                                fontSize: 12,
                                              ),
                                            ),
                                            Text(
                                              c['data']['text'] as String,
                                              style: caption,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        c['pending'] == true
                                            ? 'Pending'
                                            : TimeOfDay.fromDateTime(_time(c))
                                                  .format(context),
                                        style: familySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (open)
                  Flexible(
                    flex: MediaQuery.viewInsetsOf(context).bottom > 0 ? 5 : 1,
                    fit: FlexFit.loose,
                    child: commentsSheet(comments),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget field(String name, Widget value) => Row(
    children: [
      Text(name, style: caption),
      const SizedBox(width: 12),
      Expanded(
        child: Align(alignment: Alignment.centerRight, child: value),
      ),
    ],
  );
  Widget insetBox(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0x08ffffff),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.white10),
    ),
    child: child,
  );
  DateTime _time(FamilyJson c) =>
      DateTime.parse(c['updated'] as String).toLocal();

  String age(FamilyJson c) {
    if (c['pending'] == true) return 'Pending sync';
    final time = _time(c), diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return shortDate(time);
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  Widget commentsSheet(List<FamilyJson> comments) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0xff191a1c),
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      border: Border.fromBorderSide(BorderSide(color: Colors.white10)),
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Text('Comments', style: familyTitle),
                const SizedBox(width: 8),
                Expanded(child: Text('${comments.length}', style: caption)),
                FamilyPill(
                  top ? 'Top' : 'Newest',
                  icon: Icons.sort,
                  onTap: () => setState(() => top = !top),
                ),
                IconButton(
                  tooltip: 'Close comments',
                  onPressed: () {
                    focus.unfocus();
                    setState(() => showComments = false);
                  },
                  icon: const Icon(Icons.close, size: 20, color: silver),
                ).withPress(),
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.white10),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              itemCount: comments.isEmpty ? 1 : comments.length,
              itemBuilder: (_, i) => comments.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text('No comments yet.', style: caption),
                    )
                  : commentRow(comments[i], i),
            ),
          ),
          const Divider(height: 1, color: Colors.white10),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Column(
              children: [
                if (error != null) Text(error!, style: familySmall),
                Row(
                  children: [
                    _Avatar(family.accountName ?? 'You', size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focus,
                        enabled: !saving,
                        maxLength: 30,
                        style: const TextStyle(fontSize: 13),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => save(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: editing == null
                              ? 'Add a comment'
                              : 'Edit comment',
                          counterText: '',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          fillColor: Colors.white.withValues(alpha: .07),
                          enabledBorder: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(30)),
                            borderSide: BorderSide(color: edge),
                          ),
                          focusedBorder: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(30)),
                            borderSide: BorderSide(color: Colors.white38),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      tooltip: editing == null
                          ? 'Post comment'
                          : 'Save comment',
                      onPressed: saving ? null : save,
                      icon: const Icon(Icons.send, size: 18),
                    ).withPress(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 42, top: 6),
                  child: Row(
                    children: [
                      if (editing != null)
                        InkWell(
                          onTap: () => setState(reset),
                          child: const Text('Cancel edit', style: familyHint),
                        ).withPress()
                      else
                        const Expanded(
                          child: Text('Max 30 characters', style: familySmall),
                        ),
                      if (editing != null) const Spacer(),
                      ValueListenableBuilder(
                        valueListenable: controller,
                        builder: (_, v, _) => Text(
                          '${v.text.characters.length}/30',
                          style: familySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget commentRow(FamilyJson c, int i) {
    final id = c['id'] as String;
    final name = _firstName(c['author'] as String);
    final mine = c['owner'] == family.account;
    Widget vote(int direction) {
      final active = votes[id] == direction;
      return InkWell(
        onTap: () => setState(() => votes[id] = active ? 0 : direction),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                direction == 1
                    ? (active ? Icons.thumb_up : Icons.thumb_up_outlined)
                    : (active ? Icons.thumb_down : Icons.thumb_down_outlined),
                size: 15,
                color: active ? ice : silver,
              ),
              if (direction == 1)
                Text(active ? ' 1' : ' 0', style: familySmall),
            ],
          ),
        ),
      ).withPress();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(name, index: 1 + i % 3, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('@${name.toLowerCase()} · ${age(c)}', style: familySmall),
                const SizedBox(height: 3),
                Text(
                  c['data']['text'] as String,
                  style: const TextStyle(fontSize: 13),
                ),
                Wrap(
                  spacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    vote(1),
                    vote(-1),
                    InkWell(
                      onTap: saving || editing != null
                          ? null
                          : () {
                              final mention =
                                  '@${name.toLowerCase().characters.take(14)} ';
                              final reply = mention + controller.text;
                              if (!controller.text.startsWith(mention) &&
                                  reply.runes.length <= 30) {
                                controller.value = TextEditingValue(
                                  text: reply,
                                  selection: TextSelection.collapsed(
                                    offset: reply.length,
                                  ),
                                );
                              }
                              focus.requestFocus();
                            },
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 15,
                            color: silver,
                          ),
                          Text(' Reply', style: familySmall),
                        ],
                      ),
                    ).withPress(),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 17, color: silver),
            enabled: !saving,
            onSelected: (choice) {
              if (choice == 'copy') {
                Clipboard.setData(
                  ClipboardData(text: c['data']['text'] as String),
                );
                return;
              }
              if (choice == 'delete') {
                save(delete: c);
                return;
              }
              setState(() {
                editing = c;
                controller.text = c['data']['text'] as String;
              });
              focus.requestFocus();
            },
            itemBuilder: (_) => [
              const PressMenuItem(value: 'copy', child: Text('Copy comment')),
              if (mine && c['pending'] != true) ...[
                const PressMenuItem(value: 'edit', child: Text('Edit comment')),
                const PressMenuItem(
                  value: 'delete',
                  child: Text('Delete comment'),
                ),
              ],
            ],
          ).withPress(),
        ],
      ),
    );
  }
}
