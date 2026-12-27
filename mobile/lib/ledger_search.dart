import 'assistant/assistant_strings.dart';
import 'assistant/personal_language.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'carbon.dart';
import 'ledger.dart';

part 'ledger_filters.dart';

class LedgerRow {
  const LedgerRow(
    this.name,
    this.paise,
    this.tags, {
    this.invoice,
    this.due,
    this.paid,
    this.expense = false,
    this.months,
    this.receipt,
  });
  final String name;
  final int paise;
  final List<String> tags;
  final String? invoice, due, paid;
  final bool expense;
  final int? months;
  final String? receipt;

  String get kind => expense
      ? 'Expense'
      : paid == null
      ? 'Unpaid bill'
      : 'Bill paid';
  String get date => paid ?? due ?? invoice ?? '';
}

// Use one read transaction so a concurrent payment cannot appear twice.
Future<List<LedgerRow>> readLedgerRows(Ledger db) => db.transaction(() async {
  final bills = await db.bills();
  final expenses = await db.standaloneExpenses();
  final schedules = {for (final s in await db.schedules()) s.id: s.months};
  final receipts = {
    for (final r
        in await db.customSelect('SELECT bill_id, name FROM attachments').get())
      r.read<int>('bill_id'): r.read<String>('name').endsWith('.pdf')
          ? 'PDF'
          : 'Photo',
  };
  return [
    for (final b in bills)
      LedgerRow(
        b.vendor,
        b.paise,
        b.tags,
        invoice: b.invoice,
        due: b.due,
        paid: b.paidOn,
        months: schedules[b.scheduleId],
        receipt: receipts[b.id],
      ),
    for (final e in expenses)
      LedgerRow(e.label, e.paise, e.tags, paid: e.date, expense: true),
  ]..sort((a, b) {
    final date = b.date.compareTo(a.date);
    return date != 0 ? date : a.name.compareTo(b.name);
  });
});

List<LedgerRow> filterLedger(
  List<LedgerRow> rows,
  String query, {
  LedgerFilters? filters,
  String Function(String)? displayTag,
  DateTime? now,
}) {
  final words = query.trim().toLowerCase().split(RegExp(r'\s+'));
  final today = now ?? DateTime.now();
  return rows.where((row) {
    if (filters != null && !filters.accepts(row, today)) return false;
    if (words.first.isEmpty) return true;
    final text = [
      row.name,
      ...row.tags,
      if (displayTag != null) ...row.tags.map(displayTag),
    ].join(' ').toLowerCase();
    return words.every(text.contains);
  }).toList();
}

String ledgerCsv(Iterable<LedgerRow> rows) {
  String quote(String value) {
    // Prevent imported merchant names and tags becoming spreadsheet formulas.
    final safe = RegExp(r'^\s*[=+@-]').hasMatch(value) ? "'$value" : value;
    return '"${safe.replaceAll('"', '""')}"';
  }

  final out = StringBuffer(
    'Type,Name,Amount (INR),Invoice date,Due date,Payment or expense date,Tags\r\n',
  );
  for (final row in rows) {
    out.write(
      [
        row.kind,
        quote(row.name),
        money(row.paise).substring(1),
        displayDate(row.invoice ?? ''),
        displayDate(row.due ?? ''),
        displayDate(row.paid ?? ''),
        quote(row.tags.join(', ')),
      ].join(','),
    );
    out.write('\r\n');
  }
  return out.toString();
}

class LedgerSearch extends StatefulWidget {
  const LedgerSearch(this.rows, {super.key});
  final List<LedgerRow> rows;
  @override
  State<LedgerSearch> createState() => _LedgerSearchState();
}

class _LedgerSearchState extends State<LedgerSearch> {
  final search = TextEditingController();
  final _searchFocus = FocusNode();
  LedgerFilters filters = LedgerFilters();
  bool saving = false;
  static const documents = MethodChannel('kuberai/documents');

  @override
  void dispose() {
    _searchFocus.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> editFilters() async {
    // Keep the navigator from restoring text input during the return animation.
    _searchFocus.canRequestFocus = false;
    final route = MaterialPageRoute<LedgerFilters>(
      allowSnapshotting: false,
      builder: (_) => _FiltersPage(widget.rows, search.text, filters),
    );
    try {
      final result = await Navigator.push(context, route);
      if (mounted && result != null) setState(() => filters = result);
      await route.completed;
    } finally {
      if (mounted) _searchFocus.canRequestFocus = true;
    }
  }

  Future<void> view(String uri) async {
    try {
      await documents.invokeMethod<void>('viewCsv', uri);
    } on PlatformException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.personal.index != 0
                  ? context.label('CSV saved.')
                  : e.code == 'no_viewer'
                  ? 'CSV saved. Install a CSV viewer to open it.'
                  : 'CSV saved. Open it from your file manager.',
            ),
          ),
        );
    }
  }

  Future<void> export(List<LedgerRow> matches, bool filtered) async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    final rows = filtered
        ? await showModalBottomSheet<List<LedgerRow>>(
            context: context,
            showDragHandle: true,
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.label('Export CSV'), style: heading),
                  ListTile(
                    leading: const Icon(Icons.filter_alt_outlined),
                    title: Text(context.label('Matching results')),
                    trailing: Text(
                      context.personal.digits('${matches.length}'),
                    ),
                    enabled: matches.isNotEmpty,
                    onTap: () => Navigator.pop(ctx, matches),
                  ).withPress(),
                  ListTile(
                    leading: const Icon(Icons.list_alt),
                    title: Text(context.label('Entire ledger')),
                    trailing: Text(
                      context.personal.digits('${widget.rows.length}'),
                    ),
                    onTap: () => Navigator.pop(ctx, widget.rows),
                  ).withPress(),
                ],
              ),
            ),
          )
        : widget.rows;
    if (rows == null || !mounted) return;
    setState(() => saving = true);
    try {
      final uri = await documents.invokeMethod<String>(
        'saveCsv',
        ledgerCsv(rows),
      );
      if (!mounted || uri == null) return;
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(context.label('CSV saved.')),
            action: SnackBarAction(
              label: context.label('View'),
              onPressed: () => view(uri),
            ),
          ),
        );
    } on PlatformException {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.personal.index == 0
                  ? 'Could not save the CSV. Try another location.'
                  : context.personal.tr('failed'),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text;
    final matches = filterLedger(
      widget.rows,
      query,
      filters: filters,
      displayTag: context.tag,
    );
    final labels = filters.displayLabels(context);
    final filtered = labels.isNotEmpty || query.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        leading: appBackButton(context),
        title: Text(context.label('Search ledger')),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            children: [
              TextField(
                controller: search,
                focusNode: _searchFocus,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: context.label('Filters'),
                    onPressed: editFilters,
                    icon: Badge(
                      isLabelVisible: labels.isNotEmpty,
                      child: const Icon(Icons.tune),
                    ),
                  ).withPress(),
                  hintText: context.label('Search names or tags'),
                ),
              ),
              if (filtered)
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Text(
                          labels.isEmpty
                              ? context.label('Search active')
                              : labels.join(context.label(' · ')),
                          style: caption,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        search.clear();
                        filters = LedgerFilters();
                      }),
                      child: Text(context.label('Clear all')),
                    ).withPress(),
                  ],
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.personal.index == 0
                          ? '${matches.length} ${matches.length == 1 ? "result" : "results"}'
                          : context.personal.tr('matches') +
                                ' · ' +
                                context.personal.digits('${matches.length}'),
                      style: caption,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: saving || widget.rows.isEmpty
                        ? null
                        : () => export(matches, filtered),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: Text(
                      saving
                          ? context.label('Saving…')
                          : context.label('Export CSV'),
                    ),
                  ).withPress(),
                ],
              ),
              const SizedBox(height: 12),
              if (matches.isEmpty)
                Text(
                  context.label('No matching bills or expenses.'),
                  style: caption,
                ),
              Expanded(
                child: ListView.separated(
                  key: ValueKey((query, filters)),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: matches.length,
                  separatorBuilder: (_, _) =>
                      const Divider(color: edge, height: 26),
                  itemBuilder: (context, i) {
                    final row = matches[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                row.name,
                                style: heading.copyWith(fontSize: 16),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FittedBox(
                                alignment: Alignment.centerRight,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  context.cash(row.paise),
                                  style: heading.copyWith(fontSize: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tagCaption(context, row.tags, row.kind),
                          style: caption,
                        ),
                        if (row.date.isNotEmpty)
                          Text(
                            context.personal.index > 0
                                ? '${context.personal.tr(row.paid != null
                                      ? (row.expense ? 'spent' : 'paid')
                                      : row.due != null
                                      ? 'due'
                                      : 'invoice')} ${context.personal.date(row.date)}'
                                : '${row.paid != null
                                      ? row.expense
                                            ? "Spent"
                                            : "Paid"
                                      : row.due != null
                                      ? "Due"
                                      : "Invoice"} ${displayDate(row.date)}',
                            style: caption,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
