part of 'family_screen.dart';

String _firstName(String name) => name.trim().split(RegExp(r'\s+')).first;
String _count(int n, String label) => '$n $label${n == 1 ? '' : 's'}';
String _amount(int paise) {
  final parts = money(paise).split('.');
  final number = parts.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return parts.last == '00' ? number : '$number.${parts.last}';
}

String _dateOf(FamilyJson row) =>
    row['data']['date'] as String? ?? row['data']['due'] as String? ?? '';
IconData _icon(FamilyJson data) {
  final icon = iconForTags([
    ...(data['tags'] as List).cast<String>(),
    data['label'] as String,
  ]);
  if (icon == Icons.shopping_cart_outlined)
    return Icons.shopping_basket_outlined;
  if (icon == Icons.local_pharmacy_outlined) return Icons.medication_outlined;
  return icon;
}

class _Amount extends StatelessWidget {
  const _Amount(this.paise, this.size, {this.center = false});
  final int paise;
  final double size;
  final bool center;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: center ? Alignment.center : Alignment.centerLeft,
    child: Text(
      _amount(paise),
      style: TextStyle(
        fontSize: size,
        height: 1.2,
        fontWeight: size >= 40 ? FontWeight.bold : FontWeight.w600,
        letterSpacing: size >= 32 ? -1 : 0,
      ),
    ),
  );
}

class _EmptyFamily extends StatelessWidget {
  const _EmptyFamily({
    required this.create,
    required this.opening,
    required this.paste,
    required this.signOut,
  });
  final bool opening;
  final VoidCallback? create, paste, signOut;
  Widget info(IconData icon, String title, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: silver),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 2),
            Text(text, style: familyHint),
          ],
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      FamilyCard(
        hero: true,
        padding: 24,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: TileIcon(Icons.group_outlined, size: 64)),
            const SizedBox(height: 16),
            const Text(
              'Track household spending together',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                letterSpacing: -.44,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Share groceries, bills, and monthly totals in one place while keeping your personal expenses separate.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: silver, height: 1.6),
            ),
            const SizedBox(height: 24),
            FamilyButton(
              opening ? 'Creating family…' : 'Create a family',
              Icons.add_circle_outline,
              create,
            ),
            const SizedBox(height: 12),
            FamilyButton(
              'Join with a link',
              Icons.link,
              paste,
              secondary: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      FamilyCard(
        radius: 12,
        child: Column(
          children: [
            info(
              Icons.visibility_off_outlined,
              'Personal stays private',
              'Only entries where you check “Share with family” appear here.',
            ),
            const Divider(height: 25, color: Colors.white10),
            info(
              Icons.sync,
              'Works offline too',
              'Changes save locally and sync automatically when you’re online.',
            ),
          ],
        ),
      ),
      if (signOut != null)
        TextButton(
          onPressed: signOut,
          child: const Text('Sign out'),
        ).withPress(),
    ],
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.name, {this.index = 0, this.size = 28});
  final String name;
  final int index;
  final double size;
  static const colors = [
    ice,
    Color(0xff36383b),
    Color(0xff26282a),
    Color(0xff1b1c1e),
  ];
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: colors[index % 4],
      border: Border.all(color: const Color(0xff151618), width: 2),
    ),
    child: Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: size * .4,
        color: index % 4 == 0 ? coal : ice,
      ),
    ),
  );
}

class _SharedMonth {
  final expenses = <Expense>[], bills = <Bill>[], rows = <FamilyJson>[];
  final shares = <String, int>{}, comments = <String, int>{};
  final dates = <String>[];
  final names = <String, String>{};
  int added = 0, due = 0;
  LedgerMonth get summary => LedgerMonth(bills, expenses, null);

  _SharedMonth(FamilyService family, DateTime selected) {
    for (final m in family.members) {
      names[m['id'] as String] = m['name'] as String;
    }
    final today = day(selected), month = monthKey(selected);
    for (final item in family.items) {
      if (item['kind'] == 'comment') {
        comments.update(
          item['parent'] as String,
          (n) => n + 1,
          ifAbsent: () => 1,
        );
        continue;
      }
      rows.add(item);
      final owner = item['owner'] as String;
      names.putIfAbsent(owner, () => item['author'] as String);
      final data = item['data'] as FamilyJson;
      final amount = data['paise'] as int,
          label = data['label'] as String,
          date = data['date'] as String?;
      if (item['kind'] == 'bill') {
        final when = data['due'] as String?;
        bills.add(Bill(0, label, amount, when, date));
        if (date == null) {
          due++;
          if (when != null) dates.add(when);
        }
      }
      if (date != null && date.startsWith(month)) {
        expenses.add(
          Expense(
            null,
            label,
            amount,
            date,
            (data['tags'] as List).cast<String>(),
          ),
        );
        if (date == today) {
          added++;
          shares.update(owner, (n) => n + amount, ifAbsent: () => amount);
        }
      }
    }
    dates.sort();
  }
}

class _FamilyDashboard extends StatefulWidget {
  const _FamilyDashboard({
    super.key,
    required this.family,
    required this.manage,
    required this.invite,
    required this.detail,
    required this.resolve,
  });
  final FamilyService family;
  final VoidCallback manage;
  final VoidCallback? invite;
  final ValueChanged<FamilyJson> detail;
  final void Function(FamilyJson, bool) resolve;
  @override
  State<_FamilyDashboard> createState() => _FamilyDashboardState();
}

class _FamilyDashboardState extends State<_FamilyDashboard> {
  String? member;
  bool expanded = false;
  FamilyService get family => widget.family;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final shared = _SharedMonth(family, now);
    final members = family.members, expenses = shared.expenses;
    final names = shared.names,
        shares = shared.shares,
        rows = shared.rows,
        comments = shared.comments;
    final dates = shared.dates, added = shared.added, due = shared.due;
    final totals = DashboardTotals.from(shared.summary, now: now);
    final selected = names.containsKey(member) ? member : null;
    final filtered =
        rows
            .where((row) => selected == null || row['owner'] == selected)
            .toList()
          ..sort((a, b) {
            final aDue = a['data']['date'] == null,
                bDue = b['data']['date'] == null;
            if (aDue != bDue) return aDue ? 1 : -1;
            return aDue
                ? _dateOf(a).compareTo(_dateOf(b))
                : _dateOf(b).compareTo(_dateOf(a));
          });
    final ranking = shares.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FamilyCard(
                hero: true,
                padding: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Tooltip(
                            message: 'Manage family',
                            child: InkWell(
                              onTap: widget.manage,
                              child: Text(
                                family.familyName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: heading,
                              ),
                            ).withPress(),
                          ),
                        ),
                        const SizedBox(width: 6),
                        FamilyPill(
                          '${members.length}',
                          icon: Icons.group_outlined,
                          onTap: () => setState(() => expanded = !expanded),
                        ),
                        if (family.admin) ...[
                          const SizedBox(width: 10),
                          FamilyPill(
                            'Invite',
                            icon: Icons.person_add_outlined,
                            onTap: widget.invite,
                          ),
                        ],
                      ],
                    ),
                    AnimatedSize(
                      duration: motionDuration(context, 220),
                      alignment: Alignment.topLeft,
                      child: expanded
                          ? Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                members.map((m) => m['name']).join(', '),
                                style: familyHint,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      button: true,
                      label: 'Manage family members',
                      child: InkWell(
                        onTap: widget.manage,
                        child: SizedBox(
                          height: 28,
                          width: double.infinity,
                          child: Stack(
                            children: [
                              for (int i = 0; i < members.length && i < 7; i++)
                                Positioned(
                                  left: i * 20.0,
                                  child: _Avatar(
                                    members[i]['name'] as String,
                                    index: i,
                                  ),
                                ),
                              if (members.length > 7)
                                Positioned(
                                  left: 150,
                                  top: 5,
                                  child: Text(
                                    '+${members.length - 7}',
                                    style: familyHint,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ).withPress(),
                    ),
                    const SizedBox(height: 20),
                    const Text('Combined Spending Today', style: familyHint),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: _Amount(totals.today, 36)),
                        const SizedBox(width: 8),
                        FamilyPill('$added added'),
                      ],
                    ),
                    if (ranking.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Row(
                          children: [
                            for (int i = 0; i < ranking.length; i++)
                              Expanded(
                                flex: ranking[i].value,
                                child: Container(
                                  height: 6,
                                  margin: EdgeInsets.only(
                                    right: i == ranking.length - 1 ? 0 : 1,
                                  ),
                                  color: ice.withValues(
                                    alpha: i == 0
                                        ? 1
                                        : i == 1
                                        ? 0.6
                                        : 0.3,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final part in ranking)
                              Text(
                                '${_firstName(names[part.key]!)} ${(100 * part.value / totals.today).round()}%',
                                style: familySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: metric(
                        'This Month',
                        totals.spent,
                        'Combined total',
                        const Icon(Icons.trending_up, size: 16, color: silver),
                        onTap: expenses.isEmpty
                            ? null
                            : () => categoriesSheet(expenses, totals.spent),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: metric(
                        'Outstanding Bills',
                        totals.outstanding,
                        dates.isEmpty
                            ? (due == 0 ? 'All paid' : 'No due date')
                            : 'Next: ${displayDate(dates.first)}',
                        FamilyPill('$due due', small: true),
                      ),
                    ),
                  ],
                ),
              ),
              for (final op in family.conflicts)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: FamilyCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'A pending change needs attention',
                          style: familyTitle,
                        ),
                        Text(
                          op['reason'] as String? ?? 'Family has a newer version, or the original was removed. Your personal entry stays on this device.',
                          style: caption,
                        ),
                        if (op['current'] case {'removed': false})
                          TextButton(
                            onPressed: () => widget.resolve(op, true),
                            child: const Text('Apply my change'),
                          ).withPress(),
                        TextButton(
                          onPressed: () => widget.resolve(op, false),
                          child: const Text('Keep Family version'),
                        ).withPress(),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              HomeFilterBar(
                {'all', ...names.keys},
                selected ?? 'all',
                (id) {
                  if (id == (selected ?? 'all')) return;
                  setState(() => member = id == 'all' ? null : id);
                },
                titles: {
                  'all': 'All members',
                  for (final e in names.entries) e.key: _firstName(e.value),
                },
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Expanded(
                    child: Text('Recent Shared Expenses', style: familyTitle),
                  ),
                  Text(_count(filtered.length, 'item'), style: familySmall),
                ],
              ),
              const SizedBox(height: 10),
              if (filtered.isEmpty)
                FamilyCard(
                  child: Text(
                    selected == null
                        ? 'Nothing shared yet. Use + to add an expense or bill.'
                        : 'No shared entries for this member.',
                    style: caption,
                  ),
                ),
            ],
          ),
        ),
        SliverList.builder(
          itemCount: filtered.length,
          itemBuilder: (_, index) {
            final row = filtered[index];
            return Padding(
              key: ValueKey(row['id']),
              padding: const EdgeInsets.only(bottom: 12),
              child: _EntryCard(
                row,
                comments[row['id']] ?? 0,
                () => widget.detail(row),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget metric(
    String title,
    int total,
    String hint,
    Widget badge, {
    VoidCallback? onTap,
  }) => FamilyCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 4,
          runSpacing: 4,
          children: [
            Text(title, style: familySmall),
            badge,
          ],
        ),
        const Spacer(),
        const SizedBox(height: 12),
        _Amount(total, 20),
        const SizedBox(height: 2),
        Text(hint, style: familySmall),
      ],
    ),
  );

  void categoriesSheet(List<Expense> expenses, int total) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            const Text('This month by category', style: heading),
            for (final category in rankedCategories(expenses)) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text(titleCase(category.key))),
                  Text(money(category.value)),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: category.value / total),
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.row, this.comments, this.tap);
  final FamilyJson row;
  final int comments;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) {
    final data = row['data'] as FamilyJson;
    final date = _dateOf(row);
    return FamilyCard(
      radius: 12,
      onTap: tap,
      child: Row(
        children: [
          TileIcon(_icon(data)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['label'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 3,
                  children: [
                    Text(
                      _firstName(row['author'] as String),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (date.isNotEmpty)
                      Text(
                        '· ${data['date'] == null ? 'Due ' : ''}${displayDate(date)}',
                        style: familySmall,
                      ),
                    if (comments > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline,
                            size: 12,
                            color: silver,
                          ),
                          Text(' $comments', style: familySmall),
                        ],
                      ),
                    if (row['pending'] == true)
                      const FamilyPill('Pending sync', small: true),
                    if (row['kind'] == 'bill')
                      FamilyPill(
                        data['date'] == null ? 'Bill' : 'Paid bill',
                        small: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .25,
            ),
            child: _Amount(data['paise'] as int, 15),
          ),
        ],
      ),
    );
  }
}
