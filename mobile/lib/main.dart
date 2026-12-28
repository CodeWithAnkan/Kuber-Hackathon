import 'assistant/ai_launcher.dart';
import 'assistant/ai_theme.dart';
import 'assistant/assistant_strings.dart';
import 'assistant/personal_language.dart';
import 'assistant/assistant_preferences.dart';

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart'
    show HapticFeedback, MethodChannel, MissingPluginException, rootBundle;

import 'reminders.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'extraction.dart';
import 'receipt_import.dart';

import 'settings.dart';
import 'assistant/voice_entry.dart';
import 'assistant/assistant_config.dart';
import 'assistant/assistant_onboarding.dart';
import 'assistant/assistant_screen.dart';
import 'app_update.dart';

import 'carbon.dart';
import 'dashboard.dart';
import 'planning.dart';
import 'recurring.dart';
import 'analytics.dart';

import 'capture.dart';
import 'quick_add.dart';
import 'ledger.dart';
import 'ledger_search.dart';
import 'loans.dart';
import 'local_database.dart';
import 'home_widgets.dart';
import 'spending.dart';

@pragma('vm:entry-point')
Future<void> widgetJob() => _runLedgerJob('widgetJob', (ledger) async {
  const channel = MethodChannel('kuberai/widgetJob');
  final targets = await channel.invokeListMethod<Map>('targets');
  return renderWidgets(ledger, targets!);
});

@pragma('vm:entry-point')
Future<void> reminderJob() => _runLedgerJob(
  'reminderJob',
  (ledger) async => reminderPayload(await ledger.overview(DateTime.now())),
);

Future<void> _runLedgerJob(
  String name,
  Future<Object> Function(Ledger) read,
) async {
  WidgetsFlutterBinding.ensureInitialized();
  await AssistantPreferences.restoreLanguage();
  final channel = MethodChannel('kuberai/$name');
  try {
    final ledger = openLedger();
    final Object snapshot;
    try {
      snapshot = await read(ledger);
    } finally {
      await ledger.close();
    }
    await channel.invokeMethod<void>('apply', snapshot);
  } catch (_) {
    await channel.invokeMethod<void>('retry');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/geist/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Geist'], license);
  });
  final ledger = openLedger();
  await recoverReceipts(ledger);
  await AssistantPreferences.restoreLanguage();
  runApp(
    ProviderScope(
      child: ValueListenableBuilder(
        valueListenable: AssistantPreferences.current,
        builder: (context, lang, _) => PersonalLanguage(
          lang,
          child: MaterialApp(
            locale: lang.locale,
            supportedLocales: AssistantLanguage.values.map((l) => l.locale),
            debugShowCheckedModeBanner: false,
            title: 'Kuber',
            localizationsDelegates: const [
              KuberDateDelegate(),
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: carbonTheme(),
            home: LedgerScreen(ledger: ledger),
          ),
        ),
      ),
    ),
  );
}

final overviewProvider = FutureProvider.autoDispose
    .family<LedgerMonth, (Ledger, DateTime)>((ref, key) async {
      await key.$1.generateBills(DateTime.now());
      final snapshot = await key.$1.overview(key.$2);
      if (ref.mounted) syncReminders(snapshot);
      return snapshot;
    });

class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({
    super.key,
    required this.ledger,
    this.captureReceipt = capture,
    this.voiceEntry,
  });
  final Ledger ledger;
  final VoiceEntry? voiceEntry;
  final Future<Receipt?> Function(ReceiptSource) captureReceipt;
  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  final _assistant = AssistantConfig.resolve();
  late final _voiceEntry =
      widget.voiceEntry ?? (_assistant == null ? null : VoiceEntry(_assistant));
  late final AppLifecycleListener _lifecycle;
  final _updates = UpdateNotices();
  final _updateStatus = ValueNotifier<UpdateCheckStatus?>(null);
  String? _pendingAction;
  String? _activeAction;
  Key? _dashboardKey;
  Key? _pageSwitcherKey;

  @override
  void initState() {
    super.initState();
    widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'action') _queueAction(call.arguments as String);
    });
    AssistantPreferences.current.addListener(_refreshWidgetLanguage);
    _initialAction();
    syncHomeWidgets(widget.ledger);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (mounted) setState(refresh);
      },
    );
    // Non-blocking update check at app launch
    _checkForUpdatesInBackground();
  }

  void _refreshWidgetLanguage() => syncHomeWidgets(widget.ledger);

  Future<void> _initialAction() async {
    try {
      final action = await widgetChannel.invokeMethod<String>('initialAction');
      if (mounted && action != null) _queueAction(action);
    } on MissingPluginException {
      // Desktop and test hosts.
    }
  }

  void _queueAction(String action) {
    if (action != _activeAction) setState(() => _pendingAction = action);
  }

  Future<void> _openWidgetTarget(Duration _) async {
    if (!mounted || busy || ModalRoute.of(context)?.isCurrent != true) return;
    final action = _pendingAction;
    if (action == null) return;
    _pendingAction = null;
    _activeAction = action;
    try {
      switch (action) {
        case 'today':
          _dashboardKey = UniqueKey();
          selectPage(0);
        case 'analytics':
          if (page == 4) _analyticsKey = GlobalKey<AnalyticsState>();
          selectPage(4);
        case 'loans':
          await openLoans();
        case 'bill':
        case 'expense':
          await perform(
            () => enterManually(expense: action == 'expense', fromSheet: false),
          );
      }
    } finally {
      _activeAction = null;
    }
  }

  void _checkForUpdatesInBackground() {
    final config = UpdateConfig.fromEnvironment();
    if (config.updateCheckUrl == null || config.updateCheckUrl!.isEmpty) {
      return;
    }

    final checker = AppUpdateChecker(config: config);
    checker
        .checkForUpdate()
        .then((result) {
          if (mounted && result.status != UpdateCheckStatus.failed) {
            _updateStatus.value ??= result.status;
          }
          final release = result.release;
          if (result.status == UpdateCheckStatus.updateAvailable &&
              release != null &&
              mounted) {
            _updates.show(
              context.personal.index == 0
                  ? 'Update ${release.versionName} available'
                  : "${context.label('Update available')} · ${release.versionName}",
              Icons.system_update_outlined,
              actionLabel: context.label('View'),
              onAction: settings,
              duration: const Duration(seconds: 5),
            );
          }
          checker.dispose();
        })
        .catchError((e) {
          // Silently ignore errors - don't interrupt the user
          debugPrint('Background update check failed: $e');
          checker.dispose();
        });
  }

  @override
  void dispose() {
    AssistantPreferences.current.removeListener(_refreshWidgetLanguage);
    widgetChannel.setMethodCallHandler(null);
    _updates.dispose();
    _updateStatus.dispose();
    _lifecycle.dispose();
    super.dispose();
  }

  int page = 0;
  GlobalKey<AnalyticsState>? _analyticsKey;
  DashboardTotals? _lastDashboardTotals;
  final _loanStorage = PageStorageBucket();
  DateTime selected = DateTime.now();
  ({DateTime date, LedgerMonth summary})? _calendar;
  DateTime? historyMonth;
  bool busy = false;
  DateTime get month {
    final date = page == 1 ? selected : historyMonth ?? DateTime.now();
    return DateTime(date.year, date.month);
  }

  void refresh() {
    ref.invalidate(overviewProvider((widget.ledger, month)));
    syncHomeWidgets(widget.ledger);
  }

  Future<void> perform(
    Future<void> Function() task, {
    Future<void> Function()? afterRefresh,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
      if (mounted) {
        refresh();
        if (afterRefresh != null) await afterRefresh();
      }
    } on StaleExpense {
      if (mounted) {
        refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.label('Expense changed. Review it and try again.'),
            ),
          ),
        );
      }
    } on StaleBill {
      if (mounted) {
        refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.label('Bill changed. Review it and try again.'),
            ),
          ),
        );
      }
    } on StaleSchedule {
      if (mounted) {
        refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.label('Schedule changed. Review it and try again.'),
            ),
          ),
        );
      }
    } on StaleBudget {
      if (mounted) {
        refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.label(
                'Budget changed. Review the updated amount and try again.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.label('Couldn’t complete this action. Please try again.'),
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          _payment = null;
        });
      }
    }
  }

  Future<void> edit({
    ReceiptSource? source,
    bool expense = false,
    bool startBulk = false,
  }) async {
    final receipt = source == null ? null : await widget.captureReceipt(source);
    if (source != null && receipt == null) return;
    var saved = false;
    try {
      final duplicate =
          receipt != null &&
          await widget.ledger.imported(receipt.attachment.digest);
      if (!mounted) return;
      final form = BillEditor(
        voiceEntry: _voiceEntry,
        ledger: widget.ledger,
        expense: expense,
        spentOn: page == 1 ? selected : null,
        startBulk: startBulk,
        receipt: receipt,
        duplicate: duplicate,
        fields: extractReceipt(receipt?.text ?? ''),
      );
      final editor = receipt != null
          ? editorRoute<DateTime>(context, form)
          : MaterialPageRoute<DateTime>(
              allowSnapshotting: false,
              builder: (_) => form,
            );
      final result = await Navigator.of(context).push(editor);
      saved = result != null;
      if (!mounted) return;
      if (saved && page == 2) {
        // Reveal Home directly beneath the sliding editor, without a second
        // Scan-to-Home transition competing with the route animation.
        _pageSwitcherKey = UniqueKey();
        selectPage(0);
      }
      // Refresh the ledger and launcher widgets after the route has left.
      if (saved && page == 0) await editor.completed;
      if (expense && saved) {
        if (page == 1) {
          selected = result;
        } else if (page == 5) {
          historyMonth = result;
        }
      }
    } finally {
      if (!saved && receipt != null) {
        // Never delete a file after an uncertain commit without checking SQLite.
        final names = await widget.ledger.attachmentNames();
        if (!names.contains(receipt.attachment.name))
          await receipt.file.delete();
      }
    }
  }

  Future<void> enterManually({
    required bool expense,
    bool fromSheet = true,
    bool recordFirst = false,
  }) async {
    final proposal = recordFirst
        ? await _voiceEntry!.open(context, context.personal, expense)
        : null;
    if (!mounted || (recordFirst && proposal == null)) return;
    final editor = editorRoute<DateTime>(
      context,
      BillEditor(
        ledger: widget.ledger,
        expense: expense,
        voiceEntry: _voiceEntry,
        initialVoiceDraft: proposal,
      ),
    );
    if (fromSheet) {
      await Navigator.of(context)
          .pushReplacement<DateTime, QuickAction>(editor);
    } else {
      await Navigator.of(context).push(editor);
    }
    // Refresh only once the full dashboard is visible again.
    await editor.completed;
  }

  Future<void> chooseEntry() async {
    final sheet = QuickAddRoute(
      context,
      manual: (expense) => perform(() => enterManually(expense: expense)),
    );
    final choice = await Navigator.of(context).push(sheet);
    if (choice == null) return;
    // A pop returns the selection before the sheet and scrim leave the overlay.
    await sheet.completed;
    if (!mounted) return;
    if (choice == QuickAction.loans) {
      await openLoans();
      return;
    }
    await perform(
      () => edit(
        source: switch (choice) {
          QuickAction.camera => ReceiptSource.camera,
          QuickAction.gallery => ReceiptSource.gallery,
          QuickAction.pdf => ReceiptSource.pdf,
          _ => null,
        },
      ),
    );
  }

  Future<void> openLoans() => perform(() async {
    await Navigator.of(context).push(
      editorRoute<void>(
        context,
        PageStorage(bucket: _loanStorage, child: LoansPage(widget.ledger)),
      ),
    );
  });

  // Remember the last totals shown on Personal across all navigation paths.
  DashboardTotals _initialDashboardTotals(LedgerMonth summary) {
    final previous = _lastDashboardTotals;
    final current = DashboardTotals.from(summary);
    _lastDashboardTotals = current;
    return previous ?? current;
  }

  void selectPage(int i) {
    setState(() {
      historyMonth = null;
      if (i != 1) _calendar = null;
      // A previous Analytics page may still be animating out during rapid taps.
      if (i == 4 && page != 4) _analyticsKey = GlobalKey<AnalyticsState>();
      page = i;
    });
  }

  void budget(LedgerMonth data) => perform(() async {
    final target = month;
    final amount = await askBudget(context, data.budget);
    if (amount != null) {
      await widget.ledger.setBudget(
        target,
        amount,
        expectedRevision: data.budgetRevision,
      );
      if (mounted) HapticFeedback.mediumImpact();
    }
  });
  void limit(LedgerMonth data, String? name) => perform(() async {
    final target = month;
    final result = await askLimit(context, data, category: name);
    if (result != null) {
      await widget.ledger.setLimit(
        target,
        result.category,
        result.paise,
        revision: data.limits[result.category]?.revision ?? 0,
      );
      if (mounted) HapticFeedback.mediumImpact();
    }
  });
  // Keep the tapped card mounted while live totals start counting immediately.
  ({int page, DateTime month, LedgerMonth data})? _payment;

  void pay(int id, Future<void> Function() showPaid) {
    if (busy) return;
    final before = ref
        .read(overviewProvider((widget.ledger, month)))
        .asData
        ?.value;
    if (before != null && !MediaQuery.disableAnimationsOf(context)) {
      _payment = (page: page, month: month, data: before);
    }
    perform(() async {
      await widget.ledger.pay(id, DateTime.now());
      if (mounted) HapticFeedback.mediumImpact();
    }, afterRefresh: showPaid);
  }

  void expense() => perform(() => edit(expense: true));

  void manageSchedule(BillSchedule schedule, ScheduleAction action) =>
      perform(() async {
        if (action == ScheduleAction.edit) {
          await showScheduleEditor(context, widget.ledger, schedule);
        } else if (await confirmScheduleDeletion(context, schedule)) {
          await widget.ledger.cancelSchedule(schedule);
        }
      });

  Future<bool?> chooseScope(bool deleting) => showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            deleting
                ? context.label('Which bills should be deleted?')
                : context.label('Apply changes to'),
            style: heading,
          ),
          const SizedBox(height: 12),
          for (final future in [false, true]) ...[
            if (future) const Divider(height: 1, color: edge),
            ListTile(
              title: Text(
                future
                    ? context.label('This and future bills')
                    : context.label('This bill only'),
              ),
              subtitle: future
                  ? Text(context.label('Other paid bills are preserved.'))
                  : null,
              onTap: () {
                if (ModalRoute.isCurrentOf(ctx) != true) return;
                Navigator.pop(ctx, future);
              },
            ).withPress(),
          ],
        ],
      ),
    ),
  );

  Future<void> openEditor(BillEditor form) async {
    final editor = editorRoute<DateTime>(context, form);
    await Navigator.push(context, editor);
    await editor.completed;
  }

  Future<void> _editExpense(Expense entry) => openEditor(
    BillEditor(
      ledger: widget.ledger,
      expense: true,
      originalExpense: entry,
      spentOn: DateTime.parse(entry.date),
      fields: Suggestions(
        vendor: entry.description,
        amount: money(entry.paise).substring(1),
      ),
    ),
  );

  Future<void> expenseAction(
    LedgerMonth summary,
    Expense entry,
    TransactionAction action,
  ) async {
    if (entry.billId != null) {
      await billAction(
        summary.bills.singleWhere((b) => b.id == entry.billId),
        action,
      );
      return;
    }
    await perform(() async {
      if (action == TransactionAction.edit) {
        await _editExpense(entry);
      } else if (action == TransactionAction.delete &&
          await confirmChange(
            context,
            'Delete expense?',
            context.personal.index == 0
                ? 'Remove ${entry.label} (${money(entry.paise)}) from spending on ${displayDate(entry.date)}? This cannot be undone.'
                : '${entry.label} · ${context.cash(entry.paise)} · ${context.personal.date(entry.date)}. ${context.personal.tr('irreversible')}',
            'Delete expense',
          )) {
        await widget.ledger.deleteExpense(entry);
        if (mounted) HapticFeedback.mediumImpact();
      }
    });
  }

  Future<void> billAction(
    Bill bill,
    TransactionAction action,
  ) => perform(() async {
    final label = '${bill.vendor} (${context.cash(bill.paise)})';
    if (action == TransactionAction.undoPayment) {
      if (!await confirmChange(
        context,
        'Undo payment?',
        context.personal.index == 0
            ? 'Remove the payment for $label from spending and return the bill to outstanding bills?'
            : '$label · ${context.personal.tr('paid')} → ${context.personal.tr('unpaid')}',
        'Undo payment',
      ))
        return;
      await widget.ledger.undoPayment(bill);
      if (mounted) HapticFeedback.mediumImpact();
      return;
    }
    final future = bill.scheduleId == null
        ? false
        : await chooseScope(action == TransactionAction.delete);
    if (!mounted || future == null) return;
    if (action == TransactionAction.edit) {
      await openEditor(
        BillEditor(
          ledger: widget.ledger,
          original: bill,
          includeFuture: future,
          fields: Suggestions(
            vendor: bill.vendor,
            amount: money(bill.paise).substring(1),
            invoice: bill.invoice == null
                ? null
                : DateTime.parse(bill.invoice!),
            due: bill.due == null ? null : DateTime.parse(bill.due!),
          ),
        ),
      );
      return;
    }
    if (!await confirmChange(
      context,
      'Delete bill?',
      context.personal.index == 0
          ? 'Remove $label and any attached receipt.'
                '${bill.paidOn == null ? "" : " The payment will also be removed from spending."}'
                '${future ? " This also deletes later unpaid bills and their receipts, and stops the schedule. Other paid bills are kept." : ""}'
                ' This cannot be undone.'
          : [
              '$label · ${context.words('bill receipt')}',
              if (bill.paidOn != null) context.personal.tr('undo'),
              if (future)
                context.label('Future bills removed') +
                    ' ' +
                    context.personal.tr('kept'),
              context.personal.tr('irreversible'),
            ].join('. '),
      'Delete bill',
    ))
      return;
    final names = await widget.ledger.deleteBills(bill, includeFuture: future);
    if (mounted) HapticFeedback.mediumImpact();
    for (final name in names) {
      try {
        await (await receiptStore()).remove(name);
      } catch (_) {
        // Startup reconciliation retries cleanup after a committed deletion.
      }
    }
  });

  void searchLedger() => perform(() async {
    final rows = await readLedgerRows(widget.ledger);
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        allowSnapshotting: false,
        builder: (_) => LedgerSearch(rows),
      ),
    );
  });

  void reminders(LedgerMonth data) {
    final bills = data.bills.where((b) => b.paidOn == null).toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(context.label('Upcoming bills'), style: heading),
            ReminderSwitch(refresh: refresh),
            const SizedBox(height: 12),
            if (bills.isEmpty)
              Text(context.label('No outstanding bills.'), style: caption),
            for (final b in bills)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BillLine(
                  b,
                  schedule: data.activeSchedules[b.scheduleId],
                  onPay: (id, showPaid) {
                    pay(id, () async {
                      await showPaid();
                      if (ctx.mounted &&
                          ModalRoute.of(ctx)?.isCurrent == true) {
                        Navigator.pop(ctx);
                      }
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAssistant(
    AssistantConfig config,
    BuildContext anchor,
  ) async {
    if (busy || page != 0) return;
    setState(() => busy = true);
    try {
      final service = await showAiLauncher(anchor, context.personal);
      if (!mounted || service == null) return;
      if (service == AiService.voice) {
        await enterManually(expense: true, fromSheet: false, recordFirst: true);
      } else {
        await openAssistant(
          context,
          config,
          personalLedger: widget.ledger,
          service: service,
        );
      }
      if (mounted) refresh();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void settings() => perform(() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        allowSnapshotting: false,
        builder: (_) => SettingsScreen(
          assistantConfig: _assistant,
          updateStatus: _updateStatus,
          ledger: widget.ledger,
          onRestore: () {
            _lastDashboardTotals = null;
            syncHomeWidgets(widget.ledger);
            ref.invalidate(overviewProvider);
          },
        ),
      ),
    );
  });

  @override
  Widget build(BuildContext context) => _updates.overlay(_screen());

  Widget _screen() {
    // Wait for any editor or modal to finish before handling a launcher tap.
    if (_pendingAction != null &&
        !busy &&
        ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback(_openWidgetTarget);
    }
    const topInset = 0.0;
    final query = ref.watch(overviewProvider((widget.ledger, month)));
    // Keep the dates and ledger rows together until the requested month arrives.
    if (page == 1 && query.hasValue) {
      _calendar = (date: selected, summary: query.requireValue);
    }
    final calendar = page == 1 ? _calendar : null;
    final data = calendar != null && !query.hasValue
        ? AsyncData(calendar.summary)
        : query;
    final summary = data.asData?.value;
    final previous = _payment?.page == page && _payment?.month == month
        ? _payment?.data
        : null;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final header = AppBar(
      toolbarHeight: 60,
      titleSpacing: 20,
      automaticallyImplyLeading: false,
      shape: const Border(bottom: BorderSide(color: edge)),
      leading: page == 5
          ? BackButton(onPressed: () => selectPage(3)).withPress()
          : null,
      centerTitle: false,
      title: switch (page) {
        0 => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: 'Kuber',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // The cream K occupies 150 units of the 288-unit canvas.
                    Transform.scale(
                      scale: 288 / 150,
                      child: Image.asset(
                        'assets/splash-mark.png',
                        width: 26,
                        height: 26,
                        cacheWidth: 192,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Text(
                      'uber',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 24,
                        height: 1,
                        letterSpacing: -0.7,
                        fontWeight: FontWeight.w600,
                        color: Color(0xfff5f1e7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                context.label(greeting),
                style: caption.copyWith(fontWeight: FontWeight.normal),
              ),
            ],
          ),
        ),
        1 => Text(context.label('Calendar View')),
        2 => Text(context.label('Scan your bills')),
        3 => Text(context.label('Budgets')),
        4 => Text(context.label('Analytics')),
        _ => Text(context.label('Spending')),
      },
      actions: [
        if (page == 0)
          IconButton(
            tooltip: context.label('Settings'),
            onPressed: busy ? null : settings,
            icon: const Icon(Icons.settings, color: silver),
          ).withPress(),
        if (page == 0)
          IconButton(
            tooltip: context.label('Search ledger'),
            onPressed: busy ? null : searchLedger,
            icon: const Icon(Icons.search, color: silver),
          ).withPress(),
        if (page == 0 || page == 1)
          IconButton(
            tooltip: context.label('Upcoming bills'),
            onPressed: summary == null ? null : () => reminders(summary),
            icon: Badge(
              isLabelVisible:
                  summary?.bills.any((b) => b.paidOn == null) ?? false,
              backgroundColor: ice,
              child: const Icon(Icons.notifications_none, color: silver),
            ),
          ).withPress(),
        if (page == 3)
          FilledButton(
            onPressed: summary == null || busy
                ? null
                : () => limit(summary, null),
            style: FilledButton.styleFrom(
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: Text(context.label('Set new category limit')),
          ).withPress(),
        if (page == 4)
          IconButton(
            tooltip: context.personal.index == 0
                ? 'Share spending summary'
                : context.words('spent total'),
            onPressed: () => _analyticsKey?.currentState?.shareSummary(),
            icon: const Icon(Icons.ios_share_outlined, color: silver),
          ).withPress(),
        if (page == 5) AddExpenseButton(onPressed: busy ? null : expense),
        if (page != 2) const SizedBox(width: 12),
      ],
    );
    return PopScope(
      canPop: page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) {
          selectPage(page == 5 ? 3 : 0);
        }
      },
      child: Scaffold(
        extendBody: true,
        appBar: header,
        resizeToAvoidBottomInset: page != 0,
        bottomNavigationBar: IceNav(page, selectPage),
        floatingActionButton: page != 0
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_assistant != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 36),
                        child: Builder(
                          builder: (anchor) => AssistantEntryButton(
                            onPressed: busy
                                ? null
                                : () => _openAssistant(_assistant, anchor),
                          ),
                        ),
                      ),
                      const Spacer(),
                    ],
                    DecoratedBox(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: glow,
                      ),
                      child: FloatingActionButton(
                        tooltip: context.label('Add bill'),
                        shape: const CircleBorder(),
                        backgroundColor: ice,
                        foregroundColor: coal,
                        onPressed: busy ? null : chooseEntry,
                        child: const Icon(Icons.add, size: 26),
                      ).withPress(),
                    ),
                  ],
                ),
              ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff111214), Color(0xff0b0c0e), Color(0xff111214)],
            ),
          ),
          child: SafeArea(
            bottom: false,
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: pageSwitcher(
                        context,
                        key: _pageSwitcherKey,
                        child: KeyedSubtree(
                          key: ValueKey(page),
                          child: data.when(
                            skipLoadingOnRefresh: true,
                            skipLoadingOnReload: true,
                            loading: () => const Center(
                              child: CircularProgressIndicator(),
                            ),
                            error: (_, _) => Center(
                              child: TextButton(
                                onPressed: refresh,
                                child: Text(
                                  context.label('Retry loading bills'),
                                ),
                              ).withPress(),
                            ),
                            data: (s) => switch (page) {
                              0 => Dashboard(
                                topInset: topInset,
                                key: _dashboardKey,
                                summary: previous ?? s,
                                liveTotals: previous == null
                                    ? null
                                    : DashboardTotals.from(s),
                                initial: _initialDashboardTotals(s),
                                pay: busy ? null : pay,
                                billAction: billAction,
                                expenseAction: (entry, action) =>
                                    expenseAction(previous ?? s, entry, action),
                                manageSchedule: busy ? null : manageSchedule,
                                history: () => selectPage(5),
                                addExpense: expense,
                                recordExpenses: _voiceEntry == null
                                    ? null
                                    : () => perform(
                                        () => enterManually(
                                          expense: true,
                                          fromSheet: false,
                                          recordFirst: true,
                                        ),
                                      ),
                              ),
                              1 => ExpenseCalendar(
                                selected: calendar?.date ?? selected,
                                requested: selected,
                                retry: query.hasError ? refresh : null,
                                summary: previous ?? s,
                                change: (v) {
                                  setState(() => selected = v);
                                },
                                log: expense,
                                pay: busy ? null : pay,
                              ),
                              2 => ScanPage(
                                busy: busy,
                                capture: (source) =>
                                    perform(() => edit(source: source)),
                              ),
                              3 => Budgets(
                                summary: s,
                                budget: () => budget(s),
                                limit: (name) => limit(s, name),
                                history: () => selectPage(5),
                              ),
                              4 => Analytics(
                                key: _analyticsKey,
                                ledger: widget.ledger,
                                summary: s,
                              ),
                              _ => Spending(
                                month: month,
                                summary: s,
                                onAction: (entry, action) =>
                                    expenseAction(s, entry, action),
                                onMonth: (value) =>
                                    setState(() => historyMonth = value),
                              ),
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
