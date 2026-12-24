part of 'family_screen.dart';

class _FamilyHistory extends StatefulWidget {
  const _FamilyHistory({required this.family, required this.detail, this.add});
  final FamilyService family;
  final ValueChanged<FamilyJson> detail;
  final void Function(DateTime, bool)? add;

  @override
  State<_FamilyHistory> createState() => _FamilyHistoryState();
}

class _FamilyHistoryState extends State<_FamilyHistory> {
  late final familyId = widget.family.familyId;
  DateTime selected = DateUtils.dateOnly(DateTime.now());
  String query = '';

  bool matches(FamilyJson row) {
    final data = row['data'] as FamilyJson;
    if (widget.add != null) {
      return [
        data['date'],
        data['due'],
        data['invoice'],
      ].contains(day(selected));
    }
    final fields = [
      row['author'],
      row['kind'],
      data['label'],
      data['vendor'],
      data['note'],
      ...(data['tags'] as List),
      money(data['paise'] as int),
      for (final field in ['date', 'due', 'invoice'])
        if (data[field] case final String date) displayDate(date),
    ];
    return fields.whereType<String>().join(' ').toLowerCase().contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final add = widget.add;
    return Scaffold(
      appBar: AppBar(
        leading: appBackButton(context),
        title: Text(add == null ? 'Search Family' : 'Family calendar'),
      ),
      body: Container(
        decoration: familyBackground,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.family,
            builder: (context, _) {
              if (familyId == null || familyId != widget.family.familyId) {
                return const Center(
                  child: Text('Family access is unavailable.'),
                );
              }
              final shared = _SharedMonth(widget.family, selected);
              final rows = shared.rows.where(matches).toList()
                ..sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));
              Widget row(int index) {
                final item = rows[index];
                return Padding(
                  key: ValueKey(item['id']),
                  padding: const EdgeInsets.only(top: 12),
                  child: _EntryCard(
                    item,
                    shared.comments[item['id']] ?? 0,
                    () => widget.detail(item),
                  ),
                );
              }

              const empty = Padding(
                padding: EdgeInsets.only(top: 20),
                child: Text('No matching family entries.', style: caption),
              );
              if (add != null) {
                return ExpenseCalendar(
                  selected: selected,
                  requested: selected,
                  summary: shared.summary,
                  pay: null,
                  change: (date) {
                    setState(() => selected = date);
                  },
                  dayContent: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (!selected.isAfter(DateTime.now()))
                            FilledButton(
                              onPressed: () => add(selected, true),
                              child: const Text('Add expense'),
                            ).withPress(),
                          OutlinedButton(
                            onPressed: () => add(selected, false),
                            child: const Text('Add bill'),
                          ).withPress(),
                        ],
                      ),
                      if (rows.isEmpty) empty,
                      for (var i = 0; i < rows.length; i++) row(i),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Member, purchase, tag or date',
                      ),
                      onChanged: (v) =>
                          setState(() => query = v.trim().toLowerCase()),
                    ),
                  ),
                  if (rows.isEmpty) empty,
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: rows.length,
                      itemBuilder: (_, index) => row(index),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
