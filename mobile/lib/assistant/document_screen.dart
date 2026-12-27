import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../capture.dart';
import '../carbon.dart';
import '../extraction.dart';
import '../ledger.dart';
import '../receipt_import.dart';
import 'assistant_config.dart';
import 'assistant_models.dart';
import 'assistant_strings.dart';
import 'assistant_transport.dart';
import 'document_capture.dart';
import 'member_words.dart';

class DocumentScreen extends StatefulWidget {
  const DocumentScreen({
    super.key,
    required this.language,
    required this.ledger,
    required this.transport,
    this.pick = pickDocument,
  });
  final AssistantLanguage language;
  final Ledger ledger;
  final AssistantTransport transport;
  final Future<DocumentImage?> Function(ReceiptSource) pick;
  @override
  State<DocumentScreen> createState() => _DocumentState();
}

class _DocumentState extends State<DocumentScreen> with WidgetsBindingObserver {
  static const storage = FlutterSecureStorage();
  AssistantLanguage get l => widget.language;
  String get key => widget.transport.documentKey;
  DocumentImage? image;
  DocumentDraft? draft;
  DocumentJob? job;
  String? error;
  bool busy = false, verified = false, picking = false, duplicate = false;
  int generation = 0;
  bool active(int token) => mounted && generation == token;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    run((token) async {
      final saved = await storage.read(key: key);
      if (saved == null || !active(token)) return;
      try {
        final data = jsonDecode(saved);
        final pending = DocumentJob(
          data['id'],
          data['operation'],
          DateTime.parse(data['until']),
        );
        if (DateTime.now().isBefore(pending.until) &&
            !await documentImported(widget.ledger, pending.operation)) {
          if (active(token)) job = pending;
          return;
        }
      } catch (_) {
        /* An invalid local reference cannot authorize a read. */
      }
      await storage.delete(key: key);
    });
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    if (busy) widget.transport.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !picking) {
      generation++;
      if (busy) widget.transport.cancel();
      setState(() {
        busy = false;
        image = null;
        draft = null;
        verified = false;
      });
    }
  }

  Future<void> run(Future<void> Function(int) task) async {
    if (busy) return;
    final token = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task(token);
    } on AssistantFailure catch (e) {
      if (active(token))
        error = e.code == FailureCode.tooLarge
            ? l.member('size')
            : l.tr(switch (e.code) {
                FailureCode.quotaExhausted => 'quota',
                FailureCode.rateLimited => 'busy',
                FailureCode.offline => 'offline',
                FailureCode.timeout => 'timeout',
                FailureCode.forbidden => 'stale',
                _ => 'error',
              });
    } catch (_) {
      if (active(token)) error = l.tr('error');
    } finally {
      if (active(token)) setState(() => busy = false);
    }
  }

  Future<void> clear() async {
    generation++;
    if (busy) widget.transport.cancel();
    setState(() {
      busy = true;
      image = null;
      job = null;
      draft = null;
      verified = false;
      duplicate = false;
      error = null;
    });
    try {
      await storage.delete(key: key);
    } catch (_) {
      error = l.tr('error');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose(int token, ReceiptSource source) async {
    picking = true;
    try {
      final selected = await widget.pick(source);
      if (selected == null || !active(token)) return;
      final exists = await documentImported(widget.ledger, selected.operation);
      if (active(token)) {
        image = selected;
        duplicate = exists;
      }
    } finally {
      picking = false;
    }
  }

  Future<void> process(int token) async {
    if (job == null) {
      final selected = image!;
      final data = await widget.transport.uploadDocument(
        selected.bytes,
        selected.mime,
      );
      if (!active(token)) return;
      final ttl = data['expiresIn'];
      if (ttl is! int || ttl < 1 || ttl > 600) throw const FormatException();
      final until = DateTime.now().toUtc().add(Duration(seconds: ttl));
      final pending = DocumentJob(data['jobId'], selected.operation, until);
      job = pending;
      image = null;
      await storage.write(
        key: key,
        value: jsonEncode({
          'id': pending.id,
          'operation': pending.operation,
          'until': until.toIso8601String(),
        }),
      );
      if (!active(token)) return;
    }
    if (active(token)) setState(() {});
    final result = await job!.poll(widget.transport, () => active(token));
    if (active(token)) draft = result;
  }

  bool openingEditor = false;
  Future<void> edit(bool expense) async {
    if (openingEditor) return;
    openingEditor = true;
    try {
      await openEditor(expense);
    } catch (_) {
      if (mounted) setState(() => error = l.tr('error'));
    } finally {
      openingEditor = false;
    }
  }

  Future<void> openEditor(bool expense) async {
    final data = draft!;
    final operation = job!.operation;
    if (!verified || busy || data.blocked) return;
    final exists = await documentImported(widget.ledger, operation);
    if (!mounted || draft != data) return;
    if (exists) {
      setState(() => duplicate = true);
      return;
    }
    final merchant = data.values['merchant'];
    final date = data.date('documentDate');
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<DateTime>(
        builder: (_) => BillEditor(
          ledger: widget.ledger,
          expense: expense,
          documentOperation: operation,
          documentMerchant: expense ? merchant : null,
          spentOn: expense && date != null && !date.isAfter(DateTime.now())
              ? date
              : null,
          fields: Suggestions(
            vendor:
                (expense ? data.values['description'] ?? merchant : merchant) ??
                '',
            amount: data.amount,
            due:
                expense ||
                    (date != null &&
                        data.date('dueDate')?.isBefore(date) == true)
                ? null
                : data.date('dueDate'),
            invoice: expense ? null : date,
          ),
        ),
      ),
    );
    if (saved != null && mounted) {
      await clear();
      if (mounted) Navigator.pop(context);
    }
  }

  Widget results(DocumentDraft d) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(l.tr('reviewLabel'), style: heading),
      if (d.partial) Text('⚠  ' + l.tr('missing')),
      for (final entry in d.values.entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            entry.key == 'kind' || entry.key == 'currency'
                ? l.member(entry.key)
                : l.tr(DocumentDraft.labels[entry.key]!),
          ),
          subtitle: Text(entry.value ?? l.tr('missing'), style: heading),
          trailing: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              if (d.uncertain(entry.key))
                Icon(
                  Icons.warning_amber_rounded,
                  semanticLabel: l.tr('reviewLabel'),
                  size: 18,
                ),
              if (d.confidenceByField[entry.key] case final c?)
                Text(l.digits('${(c * 100).round()}%')),
              if (d.page[entry.key] case final p?)
                Text(l.digits('· $p'), style: caption),
            ],
          ),
        ),
      if (d.items.isNotEmpty)
        ExpansionTile(
          title: Text(
            l.tr('item') + ' · ' + l.digits(d.items.length.toString()),
          ),
          children: [
            for (final line in d.items)
              ListTile(title: Text(line.$1), subtitle: Text(line.$2)),
          ],
        ),
      if (d.blocked)
        Text(l.member('blocked'))
      else if (!duplicate) ...[
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: verified,
          onChanged: (v) => setState(() => verified = v == true),
          title: Text(l.member('verify')),
        ),
        FilledButton(
          onPressed: verified ? () => edit(true) : null,
          child: Text(l.tr('add')),
        ),
        OutlinedButton(
          onPressed: verified ? () => edit(false) : null,
          child: Text(l.tr('addBill')),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(l.member('capture'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Glass(
                padding: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Sarvam · Document AI', style: caption),
                    const SizedBox(height: 14),
                    if (busy) ...[
                      Text(
                        job != null
                            ? l.member('processing')
                            : image != null
                            ? l.member('sending')
                            : l.tr('working'),
                        style: heading,
                      ),
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ] else if (draft case final d?)
                      results(d)
                    else if (job != null) ...[
                      Text(
                        l.tr('receipt') + ' · ' + l.tr('reviewLabel'),
                        style: heading,
                      ),
                      FilledButton(
                        onPressed: () => run(process),
                        child: Text(l.tr('reviewLabel')),
                      ),
                    ] else if (image case final selected?) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          selected.bytes,
                          height: 260,
                          fit: BoxFit.contain,
                          cacheWidth: 800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!duplicate) ...[
                        Text(l.digits(l.member('upload'))),
                        Text(l.tr('retained'), style: caption),
                        FilledButton(
                          onPressed: () => run(process),
                          child: Text(l.tr('allow') + ' · Document AI'),
                        ),
                      ],
                    ] else ...[
                      Text(
                        l.tr('receipt') + ' · ' + l.tr('bill'),
                        style: heading,
                      ),
                      const SizedBox(height: 16),
                      for (final source in ReceiptSource.values)
                        OutlinedButton.icon(
                          onPressed: () => run((t) => choose(t, source)),
                          icon: Icon(switch (source) {
                            ReceiptSource.camera => Icons.camera_alt_outlined,
                            ReceiptSource.gallery => Icons.photo_outlined,
                            ReceiptSource.pdf => Icons.picture_as_pdf_outlined,
                          }),
                          label: Text(
                            source == ReceiptSource.pdf
                                ? 'PDF · ' + l.member('page')
                                : l.tr(source.name),
                          ),
                        ),
                      Text(l.digits('JPEG · PNG · 5 MiB'), style: caption),
                    ],
                    if (duplicate) Text(l.member('imported')),
                    if (error != null)
                      Semantics(liveRegion: true, child: Text(error!)),
                  ],
                ),
              ),
              if (busy || job != null || image != null)
                TextButton(onPressed: clear, child: Text(l.tr('cancel'))),
            ],
          ),
        ),
      ),
    ),
  );
}
