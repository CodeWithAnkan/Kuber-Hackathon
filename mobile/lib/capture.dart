import 'assistant/personal_language.dart';
import 'assistant/voice_entry.dart';
import 'assistant/dictation.dart' show VoiceProposal;
import 'assistant/assistant_tools.dart' show maxExpenseItems;
import 'assistant/assistant_strings.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import 'ledger.dart';
import 'carbon.dart';
import 'extraction.dart';
import 'receipt_import.dart';

class _EntryFields {
  _EntryFields({
    String? description,
    String? value,
    List<String>? labels,
    String? memo,
    String? seller,
    this.purchasedOn,
    String? operationId,
  }) : operation = operationId ?? newOperationId(),
       name = TextEditingController(text: description),
       vendor = TextEditingController(text: seller),
       amount = TextEditingController(text: value),
       tags = TextEditingController(text: labels?.join(', ')),
       note = TextEditingController(text: memo);

  final TextEditingController name, amount, tags, note, vendor;
  DateTime? purchasedOn;
  final String operation;

  void dispose() {
    name.dispose();
    vendor.dispose();
    amount.dispose();
    tags.dispose();
    note.dispose();
  }
}

class BillEditor extends StatefulWidget {
  const BillEditor({
    super.key,
    this.expense = false,
    this.original,
    this.originalExpense,
    this.includeFuture = false,
    this.spentOn,
    required this.ledger,
    this.receipt,
    this.fields = const Suggestions(),
    this.duplicate = false,
    this.startBulk = false,
    this.voiceEntry,
    this.initialVoiceDraft,
    this.documentOperation,
    this.documentMerchant,
  });
  final bool expense;
  final Bill? original;
  final Expense? originalExpense;
  final bool includeFuture;
  final DateTime? spentOn;
  final Ledger ledger;
  final Receipt? receipt;
  final Suggestions fields;
  final bool duplicate;
  final bool startBulk;
  final VoiceEntry? voiceEntry;
  final VoiceProposal? initialVoiceDraft;
  final String? documentOperation, documentMerchant;
  @override
  State<BillEditor> createState() => _BillEditorState();
}

class _BillEditorState extends State<BillEditor> with WidgetsBindingObserver {
  bool _pickingDate = false;
  Completer<void>? _keyboardClosed;

  @override
  void didChangeMetrics() {
    final closed = _keyboardClosed;
    if (closed != null &&
        !closed.isCompleted &&
        mounted &&
        View.of(context).viewInsets.bottom == 0) {
      closed.complete();
    }
  }

  Future<void> _pickDate(
    DateTime? value,
    ValueChanged<DateTime?> change, {
    bool pastOnly = false,
  }) async {
    if (_pickingDate || saving) return;
    _pickingDate = true;
    try {
      final view = View.of(context);
      FocusScope.of(context).unfocus();
      if (view.viewInsets.bottom > 0) {
        final closed = _keyboardClosed = Completer<void>();
        WidgetsBinding.instance.addObserver(this);
        try {
          // Some keyboards keep a nonzero inset. Never block the picker indefinitely.
          await closed.future.timeout(
            const Duration(milliseconds: 450),
            onTimeout: () {},
          );
        } finally {
          WidgetsBinding.instance.removeObserver(this);
          _keyboardClosed = null;
        }
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || saving || ModalRoute.isCurrentOf(context) != true) return;
      final selected = await showDatePicker(
        context: context,
        initialDate: pastOnly && value != null && value.isAfter(DateTime.now())
            ? DateTime.now()
            : value ?? DateTime.now(),
        firstDate: DateTime(1900),
        lastDate: pastOnly ? DateTime.now() : DateTime(2100, 12, 31),
      );
      if (mounted && selected != null) setState(() => change(selected));
    } finally {
      _pickingDate = false;
    }
  }

  final form = GlobalKey<FormState>();
  late final items = [
    _EntryFields(
      description: widget.fields.vendor,
      operationId: widget.documentOperation,
      value: widget.fields.amount,
      labels: widget.original?.tags ?? widget.originalExpense?.tags,
      memo: widget.original?.note ?? widget.originalExpense?.note,
    ),
    if (widget.startBulk && widget.expense && widget.originalExpense == null)
      _EntryFields(),
  ];
  late final merchant = TextEditingController(
    text: widget.originalExpense?.vendor ?? widget.documentMerchant,
  );
  TextEditingController? sharedTags;
  bool shared = false;
  bool get bulk => items.length > 1;

  List<String> _labels(String text) {
    final existing =
        widget.original?.tags ??
        widget.originalExpense?.tags ??
        const <String>[];
    return text
        .split(',')
        .map(
          (s) => existing.contains(s.trim().toLowerCase())
              ? s
              : context.personal.categoryId(s),
        )
        .toList();
  }

  ExpenseItem expenseItem(_EntryFields item) {
    return (
      description: item.name.text.trim(),
      paise: parsePaise(asciiDigits(item.amount.text))!,
      tags: _labels((shared ? sharedTags! : item.tags).text),
      note: item.note.text,
      operationId: item.operation,
    );
  }

  late DateTime? due = widget.expense
      ? widget.spentOn ??
            (widget.documentOperation == null ? DateTime.now() : null)
      : widget.fields.due;
  late DateTime? paymentDate = DateTime.tryParse(widget.original?.paidOn ?? "");
  late DateTime? invoice = widget.fields.invoice;
  late bool duplicate = widget.duplicate;
  bool confirmed = false, saving = false;
  String? error;
  int? repeatMonths;
  String? voiceReview;
  bool get voiceExpenses => voiceReview != null && widget.expense;
  bool get missingDate =>
      voiceExpenses ? items.any((e) => e.purchasedOn == null) : due == null;
  bool get blank =>
      merchant.text.isEmpty &&
      !shared &&
      voiceReview == null &&
      paymentDate == null &&
      invoice == null &&
      repeatMonths == null &&
      (widget.expense || due == null) &&
      items.every(
        (e) => [e.name, e.amount, e.tags, e.note].every((c) => c.text.isEmpty),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final initial = widget.initialVoiceDraft;
    if (initial != null && blank) applyVoiceDraft(initial);
  }

  Future<void> dictate() async {
    final l = context.personal;
    if (saving || !blank) return;
    FocusScope.of(context).unfocus();
    final proposal = await widget.voiceEntry!.open(context, l, widget.expense);
    if (!mounted || proposal == null || saving || !blank) return;
    setState(() => applyVoiceDraft(proposal));
  }

  void applyVoiceDraft(VoiceProposal proposal) {
    final l = context.personal;
    for (final item in items) {
      item.dispose();
    }
    items.clear();
    for (final item in proposal.items) {
      final n = item.paise;
      items.add(
        _EntryFields(
          description: widget.expense
              ? item.description ?? item.merchant
              : item.merchant,
          purchasedOn: item.date,
          seller: item.merchant,
          value: l.digits(money(n).substring(1)),
          labels: item.category == null
              ? null
              : [l.categoryName(item.category!)],
        ),
      );
    }
    if (!widget.expense) due = proposal.items.single.date;
    voiceReview = [
      proposal.transcript,
      if (proposal.text != proposal.transcript) proposal.text,
    ].join('\n');
  }

  Future<bool> confirmSimilar(List<Purchase> purchases) async {
    final seen = <(String, String, int), int>{};
    final similar = <int>{};
    for (final (i, p) in purchases.indexed) {
      final seller = p.vendor?.trim().toLowerCase() ?? '';
      final key = (
        day(p.date),
        seller.isEmpty ? p.item.description.trim().toLowerCase() : seller,
        p.item.paise,
      );
      final earlier = seen.putIfAbsent(key, () => i);
      if (earlier != i) similar.addAll([earlier, i]);
    }
    if (similar.isEmpty) return true;
    final l = context.personal;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(l.tr('reviewLabel')),
            content: Text(
              [
                l.tr('voiceDuplicate'),
                for (final index in similar)
                  l.digits((index + 1).toString()) +
                      ' · ' +
                      purchases[index].item.description +
                      ' · ' +
                      l.amount(purchases[index].item.paise),
              ].join('\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.tr('edit')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.tr('confirm')),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> save() async {
    if (saving ||
        (widget.expense && missingDate) ||
        (voiceExpenses && items.length > maxExpenseItems) ||
        !form.currentState!.validate())
      return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final item = items.first;
      final name = item.name.text.trim();
      final value = parsePaise(asciiDigits(item.amount.text))!;
      final labels = _labels(item.tags.text);
      final original = widget.original;
      final purchases = <Purchase>[
        if (voiceExpenses)
          for (final entry in items)
            (
              item: expenseItem(entry),
              date: entry.purchasedOn!,
              vendor: entry.vendor.text,
            ),
      ];
      if (voiceExpenses && !await confirmSimilar(purchases)) {
        if (mounted) setState(() => saving = false);
        return;
      }
      if (!mounted) return;
      Future<void> savePersonal() async {
        if (original != null) {
          await widget.ledger.updateBill(
            original,
            name,
            value,
            tags: labels,
            note: item.note.text,
            invoice: invoice,
            due: due,
            repeatMonths: repeatMonths,
            paidOn: paymentDate,
            includeFuture: widget.includeFuture,
          );
        } else if (widget.originalExpense != null) {
          await widget.ledger.updateExpense(
            widget.originalExpense!,
            name,
            value,
            due!,
            tags: labels,
            note: item.note.text,
            vendor: merchant.text,
          );
        } else if (voiceExpenses) {
          await widget.ledger.spendPurchases(purchases);
        } else if (widget.expense) {
          await widget.ledger.spendItems(
            items.map(expenseItem).toList(),
            due!,
            vendor: merchant.text,
          );
        } else {
          await widget.ledger.add(
            name,
            value,
            due,
            invoice: invoice,
            repeatMonths: repeatMonths,
            tags: labels,
            note: item.note.text,
            operationId: item.operation,
            attachment: widget.receipt?.attachment,
            allowDuplicate: confirmed,
            paidOn: paymentDate,
          );
        }
      }

      await savePersonal();
      if (mounted) {
        HapticFeedback.mediumImpact();
        final result = voiceExpenses
            ? purchases.first.date
            : widget.expense
            ? due!
            : DateTime.now();
        if (voiceReview != null || widget.documentOperation != null) {
          final total = items.fold<int>(
            0,
            (sum, e) => sum + parsePaise(asciiDigits(e.amount.text))!,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.personal.tr('saved', context.cash(total))),
            ),
          );
        }
        Navigator.pop(context, result);
      }
    } on StaleExpense {
      if (mounted)
        setState(() {
          saving = false;
          error = 'Expense changed. Close and reopen it to review the latest details.';
        });
    } on StaleBill {
      if (mounted)
        setState(() {
          saving = false;
          error = 'This bill changed. Close and reopen it to see the latest details.';
        });
    } on ExistingOccurrence {
      if (mounted)
        setState(() {
          saving = false;
          error = 'Choose an unused date before the next scheduled bill.';
        });
    } on DuplicateReceipt {
      if (mounted)
        setState(() {
          duplicate = true;
          saving = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          error = 'Could not save. Your changes are here. Try again.';
        });
    }
  }

  Widget dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> change, {
    bool requiredDate = false,
    bool pastOnly = false,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      context.personal.index != 0
          ? context.label(label) +
                (value != null
                    ? " · " + context.personal.date(day(value))
                    : requiredDate
                    ? " *"
                    : "")
          : value != null
          ? '$label ${shortDate(value)}'
          : requiredDate
          ? 'Add $label (required)'
          : 'Add $label (optional)',
    ),
    leading: const Icon(Icons.event_outlined),
    trailing: value == null || widget.expense || requiredDate
        ? null
        : IconButton(
            tooltip: context.personal.index == 0
                ? 'Clear $label'
                : '${MaterialLocalizations.of(context).clearButtonTooltip} · ${context.label(label)}',
            icon: const Icon(Icons.clear),
            onPressed: () => setState(() => change(null)),
          ).withPress(),
    onTap: () => _pickDate(value, change, pastOnly: pastOnly),
  ).withPress();

  @override
  void dispose() {
    for (final item in items) {
      item.dispose();
    }
    sharedTags?.dispose();
    merchant.dispose();
    super.dispose();
  }

  Widget tagFields(TextEditingController tags) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        controller: tags,
        decoration: InputDecoration(
          labelText: context.label('Tags (optional)'),
          hintText: context.personal.index == 0
              ? 'food, travel'
              : context.words('dining transport'),
        ),
      ),

      const SizedBox(height: 14),
      Text(context.label('Category'), style: caption),
      const SizedBox(height: 8),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: tags,
        builder: (_, value, _) {
          final active = context.personal.categoryId(
            value.text.split(',').first,
          );
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 7,
              children: [
                for (final tag in categories)
                  InkWell(
                    splashFactory: NoSplash.splashFactory,
                    highlightColor: Colors.transparent,
                    onTap: () {
                      final others = value.text
                          .split(',')
                          .map((t) => t.trim())
                          .skip(categories.contains(active) ? 1 : 0)
                          .where(
                            (t) =>
                                t.isNotEmpty &&
                                context.personal.categoryId(t) != tag,
                          );
                      tags.text = [
                        if (active != tag)
                          context.personal.index == 0
                              ? tag
                              : context.personal.categoryName(tag),
                        ...others,
                      ].join(', ');
                    },
                    child: BadgeText(
                      context.personal.index == 0
                          ? titleCase(tag)
                          : context.personal.categoryName(tag),
                      active: active == tag,
                    ),
                  ).withPress(),
              ],
            ),
          );
        },
      ),
    ],
  );

  Widget entryFields() {
    final total = items.fold<int>(
      0,
      (sum, item) => sum + (parsePaise(asciiDigits(item.amount.text)) ?? 0),
    );
    return AnimatedSize(
      alignment: Alignment.topCenter,
      duration: motionDuration(context),
      curve: Curves.easeOutCubic,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.expense && !voiceExpenses) ...[
            TextFormField(
              controller: merchant,
              decoration: InputDecoration(
                labelText: context.label('Vendor (optional)'),
              ),
            ),
            if (!bulk) const SizedBox(height: 16),
          ],
          if (bulk && !voiceExpenses) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: shared,
              title: Text(context.label('Use the same tags for all items')),
              onChanged: (value) => setState(() {
                if (!shared && sharedTags == null) {
                  sharedTags = TextEditingController(
                    text: items.first.tags.text,
                  );
                }
                shared = value ?? false;
              }),
            ).withPress(),
            if (shared) tagFields(sharedTags!),
          ],
          for (final (index, item) in items.indexed) itemFields(item, index),
          if (widget.expense &&
              widget.originalExpense == null &&
              widget.documentOperation == null &&
              (!voiceExpenses || items.length < maxExpenseItems))
            TextButton.icon(
              onPressed: () {
                setState(() => items.add(_EntryFields()));
              },
              icon: const Icon(Icons.add),
              label: Text(context.label('Add another item')),
            ).withPress(),
          if (bulk)
            Text(
              '${context.personal.tr('total')} ${context.cash(total)}',
              style: heading,
            ),
        ],
      ),
    );
  }

  Widget itemFields(_EntryFields item, int index) => Column(
    key: ObjectKey(item),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (bulk)
        Row(
          children: [
            Expanded(
              child: Text(
                context.personal.index == 0
                    ? 'Item ${index + 1}'
                    : '${context.personal.tr('entries')} · ${context.personal.digits('${index + 1}')}',
                style: heading,
              ),
            ),
            IconButton(
              tooltip: context.label('Remove item'),
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () {
                setState(() {
                  items.removeAt(index);
                  if (!bulk && shared) {
                    items.single.tags.text = sharedTags!.text;
                    shared = false;
                  }
                });
                item.dispose();
              },
            ).withPress(),
          ],
        ),
      if (voiceExpenses) ...[
        TextFormField(
          controller: item.vendor,
          decoration: InputDecoration(
            labelText: context.label('Vendor (optional)'),
          ),
        ),
        dateField(
          'Spent on',
          item.purchasedOn,
          (v) => item.purchasedOn = v,
          requiredDate: true,
          pastOnly: true,
        ),
      ],
      TextFormField(
        controller: item.name,
        decoration: InputDecoration(
          labelText: context.label(widget.expense ? 'Description' : 'Vendor'),
        ),
        validator: (s) => s == null || s.trim().isEmpty
            ? (widget.expense
                  ? context.label('Enter a description')
                  : context.label('Enter the vendor'))
            : null,
      ),
      const SizedBox(height: 16),
      RupeeField(
        controller: item.amount,
        onChanged: bulk ? (_) => setState(() {}) : null,
        validator: (s) => parsePaise(asciiDigits(s ?? '')) == null
            ? context.label(
                'Enter a positive amount with up to two decimal places',
              )
            : null,
      ),
      const SizedBox(height: 16),

      if (!shared) tagFields(item.tags),
      const SizedBox(height: 12),
      TextFormField(
        controller: item.note,
        maxLength: noteLimit,
        decoration: InputDecoration(
          labelText: context.label('Note (optional)'),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final receipt = widget.receipt;
    final needsDueDate =
        widget.original?.scheduleId != null ||
        repeatMonths != null ||
        (widget.expense &&
            (voiceReview != null || widget.documentOperation != null));
    final content = AbsorbPointer(
      absorbing: saving,
      child: Form(
        key: form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (receipt != null) ...[
                ScanFrame(
                  child: receipt.pdf
                      ? PdfPreview(receipt)
                      : InteractiveViewer(
                          child: Image.file(
                            receipt.file,
                            height: 248,
                            cacheWidth: 1000,
                            errorBuilder: (_, _, _) =>
                                Text(context.label('Preview unavailable')),
                          ),
                        ),
                ),
                const SizedBox(height: 14),
                Glass(
                  padding: 16,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          TileIcon(Icons.receipt_long_outlined, size: 34),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.label('Auto-Detected Fields'),
                              style: heading,
                            ),
                          ),
                          BadgeText(context.label('Review')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final row in [
                        [
                          ('Merchant', widget.fields.vendor),
                          (
                            'Amount',
                            widget.fields.amount.isEmpty
                                ? ''
                                : '₹${widget.fields.amount}',
                          ),
                        ],
                        [
                          (
                            'Invoice date',
                            widget.fields.invoice == null
                                ? ''
                                : context.personal.date(
                                    day(widget.fields.invoice!),
                                  ),
                          ),
                          (
                            'Due date',
                            widget.fields.due == null
                                ? ''
                                : context.personal.date(
                                    day(widget.fields.due!),
                                  ),
                          ),
                        ],
                      ])
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (label, value) in row)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Glass(
                                    padding: 10,
                                    radius: 10,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.label(label),
                                          style: caption,
                                        ),
                                        Text(
                                          value.isEmpty ? '—' : value,
                                          style: heading.copyWith(fontSize: 15),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Glass(
                padding: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.label('Quick Entry & Adjustments'),
                            style: heading,
                          ),
                        ),
                        Text('INR (₹)', style: caption),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (widget.voiceEntry != null &&
                        widget.original == null &&
                        widget.originalExpense == null &&
                        receipt == null &&
                        voiceReview == null)
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          merchant,
                          for (final e in items) ...[
                            e.name,
                            e.amount,
                            e.tags,
                            e.note,
                          ],
                        ]),
                        builder: (_, _) => blank
                            ? OutlinedButton.icon(
                                onPressed: dictate,
                                icon: const Icon(Icons.mic_none),
                                label: Text(context.personal.tr('voiceEntry')),
                              )
                            : const SizedBox.shrink(),
                      ),
                    if (voiceReview != null) ...[
                      Text(
                        context.personal.tr('reviewLabel') + ' · Sarvam Dictate',
                        style: heading,
                      ),
                      Text(voiceReview!),
                      if (widget.expense)
                        Text(context.personal.tr('check'), style: caption),
                      if (missingDate)
                        Text(
                          context.personal.tr(widget.expense ? 'when' : 'due') +
                              ' · ' +
                              context.personal.tr('missing'),
                        ),
                      const SizedBox(height: 12),
                    ],
                    entryFields(),
                    const SizedBox(height: 6),
                    if (!widget.expense)
                      dateField('invoice date', invoice, (v) => invoice = v),
                    if (!voiceExpenses)
                      dateField(
                        widget.expense ? 'Spent on' : 'due date',
                        due,
                        (v) => due = v,
                        requiredDate: needsDueDate,
                        pastOnly: widget.expense,
                      ),
                    if (widget.includeFuture)
                      Text(
                        context.personal.index == 0
                            ? 'Changes to vendor, amount, tags and due date also apply to later unpaid bills and the schedule. Other paid bills keep their details.'
                            : context.label(
                                    'Changes apply to future unpaid bills and the schedule.',
                                  ) +
                                  ' ' +
                                  context.personal.tr('kept'),
                        style: caption,
                      ),
                    if (!widget.expense &&
                        widget.original?.scheduleId == null) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(context.label('Recurring bill')),
                        value: repeatMonths != null,
                        onChanged: (enabled) =>
                            setState(() => repeatMonths = enabled ? 1 : null),
                      ).withPress(),
                      if (repeatMonths != null) ...[
                        Segments(
                          [context.label('Monthly'), context.label('Yearly')],
                          repeatMonths == 1 ? 0 : 1,
                          (i) => setState(() => repeatMonths = i == 0 ? 1 : 12),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          due == null
                              ? context.label(
                                  'Add a due date to schedule this bill.',
                                )
                              : context.personal.index == 0
                              ? 'Next due ${shortDate(firstRepeat(due!, repeatMonths!, DateTime.now()))}. Future bills start unpaid.'
                              : '${context.personal.tr('due')} · ${context.personal.date(day(firstRepeat(due!, repeatMonths!, DateTime.now())))} · ${context.personal.tr('unpaid')}',
                          style: caption,
                        ),
                      ],
                    ],
                    if (duplicate)
                      CheckboxListTile(
                        title: Text(
                          context.label(
                            'This exact file was already imported. Save another bill?',
                          ),
                        ),
                        value: confirmed,
                        onChanged: (v) =>
                            setState(() => confirmed = v ?? false),
                      ).withPress(),
                    if (error != null)
                      Text(
                        context.label(error!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),

                    if (!widget.expense && widget.original == null)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(context.label('Already paid')),
                        value: paymentDate != null,
                        onChanged: (enabled) => setState(
                          () => paymentDate = enabled ? DateTime.now() : null,
                        ),
                      ).withPress(),
                    if (!widget.expense)
                      AnimatedSize(
                        alignment: Alignment.topCenter,
                        duration: motionDuration(context, 200),
                        curve: Curves.easeOutCubic,
                        child: paymentDate == null
                            ? const SizedBox(width: double.infinity)
                            : dateField(
                                widget.original == null
                                    ? 'Spent on'
                                    : 'Paid on',
                                paymentDate,
                                (v) => paymentDate = v,
                                requiredDate: true,
                                pastOnly: true,
                              ),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(
          leading: appBackButton(context),
          centerTitle: true,
          title: Text(
            widget.expense
                ? (widget.originalExpense == null
                      ? context.label('Add expense')
                      : context.label('Edit expense'))
                : widget.original != null
                ? context.label('Edit bill')
                : receipt == null
                ? context.label('Add a bill')
                : context.label('Review scan'),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: content),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: FormActions(
                  saving: saving,
                  showCancel: !widget.expense,
                  onSave:
                      (needsDueDate && missingDate) || (duplicate && !confirmed)
                      ? null
                      : save,
                  label: widget.expense
                      ? (bulk ? 'Save expenses' : 'Save expense')
                      : widget.original != null
                      ? 'Save changes'
                      : 'Confirm bill',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScanFrame extends StatelessWidget {
  const ScanFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(15),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 275),
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff282a2d), Color(0xff52565b), Color(0xff202124)],
            ),
          ),
          child: child,
        ),
        for (final (x, y) in [(-1, -1), (1, -1), (-1, 1), (1, 1)])
          Positioned(
            left: x < 0 ? 18 : null,
            right: x > 0 ? 18 : null,
            top: y < 0 ? 18 : null,
            bottom: y > 0 ? 18 : null,
            child: IgnorePointer(
              child: RotatedBox(
                quarterTurns: y < 0 ? (x < 0 ? 0 : 1) : (x < 0 ? 3 : 2),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: ice, width: 2),
                      left: BorderSide(color: ice, width: 2),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _CaptureCard extends StatelessWidget {
  const _CaptureCard({required this.onCapture});

  final ValueChanged<ReceiptSource>? onCapture;

  VoidCallback? action(ReceiptSource source) =>
      onCapture == null ? null : () => onCapture!(source);

  @override
  Widget build(BuildContext context) => Glass(
    padding: 14,
    radius: 12,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final stacked =
            bounds.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(14) > 16;
        final openCamera = FilledButton(
          onPressed: action(ReceiptSource.camera),
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            textStyle: Theme.of(context).textTheme.labelLarge
                ?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          child: Text(context.label('Open Camera')),
        ).withPress();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    shape: BoxShape.circle,
                    border: Border.all(color: edge),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    size: 21,
                    color: ice,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.label('Scan Receipt with Camera'),
                        style: heading.copyWith(fontSize: 16, height: 1.2),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        onCapture == null
                            ? context.label('Reading receipt…')
                            : context.label(
                                'Take a photo or upload an invoice',
                              ),
                        style: caption.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (!stacked) ...[const SizedBox(width: 10), openCamera],
              ],
            ),
            if (stacked) ...[const SizedBox(height: 10), openCamera],
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (source, icon, label) in [
                  (
                    ReceiptSource.gallery,
                    Icons.photo_library_outlined,
                    'Gallery',
                  ),
                  (ReceiptSource.pdf, Icons.picture_as_pdf_outlined, 'PDF'),
                ]) ...[
                  if (source == ReceiptSource.pdf) const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: action(source),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      icon: Icon(icon, size: 18),
                      label: Text(context.label(label)),
                    ).withPress(),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    ),
  );
}

class ScanPage extends StatelessWidget {
  const ScanPage({super.key, required this.capture, required this.busy});

  final ValueChanged<ReceiptSource> capture;
  final bool busy;

  @override
  Widget build(BuildContext context) => ListView(
    padding: inset,
    children: [
      _CaptureCard(onCapture: busy ? null : capture),
      const SizedBox(height: 16),

      Glass(
        padding: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TileIcon(Icons.receipt_long_outlined, size: 36),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.label('Auto-Detected Fields'),
                    style: heading,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final labels in const [
              ['Merchant', 'Amount'],
              ['Invoice date', 'Due date'],
            ])
              Row(
                children: [
                  for (final label in labels)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Glass(
                          padding: 10,
                          radius: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.label(label), style: caption),
                              const Text('—', style: heading),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 10),
            Text(
              context.label('Choose a receipt to fill these fields.'),
              style: caption,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ],
  );
}

// Render on demand so a text PDF needs no bitmaps during extraction.
class PdfPreview extends StatefulWidget {
  const PdfPreview(this.receipt, {super.key});
  final Receipt receipt;
  @override
  State<PdfPreview> createState() => _PdfPreviewState();
}

class _PdfPreviewState extends State<PdfPreview> {
  int index = 0;
  late Future<Uint8List> image = loadPage();
  Future<Uint8List> loadPage() async {
    final path = await documents.invokeMethod<String>('render', {
      'path': widget.receipt.file.path,
      'page': index,
    });
    final file = File(path!);
    try {
      return await file.readAsBytes();
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  void move(int offset) => setState(() {
    index += offset;
    image = loadPage();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: image,
    builder: (context, snapshot) {
      final ready = snapshot.connectionState == ConnectionState.done;
      return Column(
        children: [
          SizedBox(
            height: 260,
            child: !ready
                ? const Center(child: CircularProgressIndicator())
                : snapshot.hasError
                ? Center(child: Text(context.label('Preview unavailable')))
                : InteractiveViewer(
                    key: ValueKey(index),
                    maxScale: 6,
                    child: Image.memory(snapshot.requireData),
                  ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: context.label('Previous page'),
                onPressed: ready && index > 0 ? () => move(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ).withPress(),
              Text(
                context.personal.index == 0
                    ? 'Page ${index + 1} of ${widget.receipt.pageCount}'
                    : context.personal.digits(
                        '${index + 1} / ${widget.receipt.pageCount}',
                      ),
              ),
              IconButton(
                tooltip: context.label('Next page'),
                onPressed: ready && index + 1 < widget.receipt.pageCount
                    ? () => move(1)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ).withPress(),
            ],
          ),
        ],
      );
    },
  );
}
