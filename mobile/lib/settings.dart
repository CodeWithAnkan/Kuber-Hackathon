import 'package:shared_preferences/shared_preferences.dart';

import 'assistant/assistant_preferences.dart';
import 'assistant/assistant_strings.dart';
import 'assistant/personal_language.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'assistant/assistant_config.dart';
import 'assistant/assistant_screen.dart';
import 'app_update.dart';
import 'backup.dart';
import 'carbon.dart';
import 'ledger.dart';

import 'package:package_info_plus/package_info_plus.dart';

import 'receipt_store.dart';

// A route-local overlay keeps the notice independent of Scaffold's FAB,
// bottom navigation and snackbar positioning.
class UpdateNotices extends ValueNotifier<Widget?> {
  UpdateNotices() : super(null);
  Timer? _timer;

  void dismiss() {
    _timer?.cancel();
    value = null;
  }

  void show(
    String message,
    IconData icon, {
    Duration duration = const Duration(seconds: 4),
    String actionLabel = 'Retry',
    VoidCallback? onAction,
  }) {
    _timer?.cancel();
    final key = UniqueKey();
    value = Material(
      key: key,
      color: const Color(0xff232528),
      elevation: 10,
      shadowColor: Colors.black54,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: edge),
      ),
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 4, onAction == null ? 16 : 6, 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: silver),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Builder(
                    builder: (context) => Text(
                      context.label(message),
                      style: const TextStyle(color: ice),
                    ),
                  ),
                ),
              ),
              if (onAction != null)
                TextButton(
                  onPressed: () {
                    if (value?.key != key) return;
                    dismiss();
                    onAction();
                  },
                  child: Builder(
                    builder: (context) => Text(context.label(actionLabel)),
                  ),
                ).withPress(),
            ],
          ),
        ),
      ),
    );
    _timer = Timer(duration, dismiss);
  }

  Widget overlay(Widget screen) => Stack(
    fit: StackFit.expand,
    children: [
      screen,
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: ValueListenableBuilder<Widget?>(
                    valueListenable: this,
                    builder: (context, notice, _) => IgnorePointer(
                      ignoring: notice == null,
                      child: AnimatedSwitcher(
                        duration: motionDuration(context, 200),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: notice,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.ledger,
    this.onRestore,
    this.assistantConfig,
    this.receipts,
    this.updateChecker,
    this.updateStatus,
  });
  final Ledger ledger;
  final VoidCallback? onRestore;
  final AssistantConfig? assistantConfig;
  final ReceiptStore? receipts;
  final AppUpdateChecker? updateChecker;
  final ValueNotifier<UpdateCheckStatus?>? updateStatus;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _updates = UpdateNotices();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  ScaffoldMessengerState get _messenger => _messengerKey.currentState!;

  late final _status =
      widget.updateStatus ?? ValueNotifier<UpdateCheckStatus?>(null);
  bool _isChecking = false;
  bool _isDownloading = false;
  bool _installing = false;
  bool _backupBusy = false;

  DownloadProgress? _downloadProgress;
  String? _backupProgress;
  String _currentVersion = '';
  String _currentBuildNumber = '';
  AppRelease? _pendingRelease;
  String? _pendingApkPath;

  late final AppUpdateChecker _updateChecker =
      widget.updateChecker ??
      AppUpdateChecker(config: UpdateConfig.fromEnvironment());

  @override
  void initState() {
    super.initState();
    _loadVersionInfo();
  }

  @override
  void dispose() {
    _updates.dispose();
    if (widget.updateStatus == null) _status.dispose();
    _updateChecker.dispose();
    super.dispose();
  }

  Future<void> _loadVersionInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _currentVersion = packageInfo.version;
        _currentBuildNumber = packageInfo.buildNumber;
      });
    } on MissingPluginException {
      /* Desktop tests. */
    }
  }

  Future<void> _checkForUpdates() async {
    if (_isChecking) return;
    _updates.dismiss();
    setState(() {
      _isChecking = true;
    });

    final result = await _updateChecker.checkForUpdate();

    if (!mounted) return;

    setState(() {
      _isChecking = false;
      _status.value = result.status;
    });

    if (ModalRoute.isCurrentOf(context) != true) return;
    switch (result.status) {
      case UpdateCheckStatus.updateAvailable:
        final release = result.release;
        if (release != null) _showUpdateDialog(release);
      case UpdateCheckStatus.upToDate:
        _updates.show('Kuber is up to date.', Icons.check_circle_outline);
      case UpdateCheckStatus.failed:
        final failure = result.failure;
        if (failure != null) {
          _updates.show(failure.userMessage, Icons.info_outline);
        }
    }
  }

  void _showUpdateDialog(AppRelease release) {
    _pendingRelease = release;
    showDialog(
      context: context,
      builder: (ctx) => LedgerDialog(
        title: context.personal.index == 0
            ? 'Update Available: ${release.versionName}'
            : "${context.label('Update available')} · ${release.versionName}",
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.personal.index == 0
                  ? 'Build ${release.versionCode}'
                  : "${context.label('Version')} · ${context.personal.digits('${release.versionCode}')}",
              style: caption,
            ),
            const SizedBox(height: 12),
            Text(
              context.label('Release notes:'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(release.releaseNotes),
          ],
        ),
        actions: FormActions(
          cancelLabel: 'Later',
          label: 'Download update',
          onSave: () {
            Navigator.pop(ctx);
            _downloadAndInstall(release);
          },
        ),
      ),
    );
  }

  Future<void> _downloadAndInstall(AppRelease release) async {
    if (_isDownloading) return;
    _pendingRelease = release;
    setState(() {
      _isDownloading = true;
      _downloadProgress = null;
    });

    final result = await _updateChecker.downloadApk(
      release.apkUrl,
      release.sha256,
      onProgress: (progress) {
        if (mounted) {
          setState(() {
            _downloadProgress = progress;
          });
        }
      },
    );

    if (!mounted) return;

    setState(() {
      _isDownloading = false;
    });

    if (result.path != null) {
      _pendingApkPath = result.path;
      await _installPendingApk();
    } else {
      _showDownloadFailure(result.failure);
    }
  }

  void _showDownloadFailure(ApkDownloadFailure? failure) {
    final message = switch (failure) {
      ApkDownloadFailure.hashMismatch =>
        'The downloaded update failed verification and was removed.',
      ApkDownloadFailure.storage =>
        'Not enough storage space to download the update.',
      ApkDownloadFailure.interrupted =>
        'Download interrupted. Please try again.',
      _ => 'Download failed. Please try again.',
    };
    _updates.show(
      message,
      Icons.error_outline,
      duration: const Duration(seconds: 6),
      onAction: () {
        final release = _pendingRelease;
        if (release != null) _downloadAndInstall(release);
      },
    );
  }

  Future<void> _installPendingApk() async {
    final apkPath = _pendingApkPath;
    if (apkPath == null || _installing || !mounted) return;
    setState(() {
      _installing = true;
    });
    try {
      var permitted = await ApkInstaller.hasInstallPermission();
      if (!permitted) {
        permitted = await ApkInstaller.requestInstallPermission();
      }
      if (!mounted) return;
      if (!permitted) {
        _updates.show(
          'Kuber needs permission to install updates. Allow "Install unknown apps" for Kuber in Android Settings, then tap Retry.',
          Icons.lock_outline,
          duration: const Duration(seconds: 8),
          onAction: _installPendingApk,
        );
        return;
      }
      final success = await ApkInstaller.installApk(apkPath);
      if (!success && mounted) {
        _updates.show(
          'Failed to install update.',
          Icons.error_outline,
          onAction: _installPendingApk,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _installing = false;
        });
      }
    }
  }

  Future<void> _runBackup(bool restore) async {
    if (_backupBusy) return;
    setState(() {
      _backupBusy = true;
      _backupProgress = restore ? 'Choose a backup' : 'Preparing backup';
    });
    final report = await runBackupOperation(
      ledger: widget.ledger,
      receipts: widget.receipts,
      restore: restore,
      onProgress: (stage) {
        if (mounted) setState(() => _backupProgress = stage);
      },
      confirmRestore: (checked) {
        if (!mounted) return Future.value(false);
        return showDialog<bool>(
          context: context,
          builder: (ctx) => LedgerDialog(
            title: 'Replace this ledger?',
            content: Text(
              context.personal.index == 0
                  ? 'Backup from ${shortDate(checked.created.toLocal())} ${checked.created.toLocal().toString().substring(11, 16)}\n\n'
                        '${checked.bills} bills · ${checked.expenses} spending entries\n'
                        '${checked.schedules} active schedules · ${checked.receipts} receipts\n\n'
                        '${checked.loans} loans\n\nThis replaces all current bills, expenses, loans, budgets, schedules and receipts. '
                        'It does not merge records. Export a backup of your current data first if you want to keep it.'
                  : context.personal.digits(
                          '${shortDate(checked.created.toLocal())} · ${checked.bills} ${context.personal.tr('bill')} · ${checked.expenses} ${context.personal.tr('entries')} · ${checked.schedules} ${context.personal.tr('schedule')} · ${checked.receipts} ${context.personal.tr('receipt')} · ${checked.loans} ${context.personal.tr('loan')}\n\n',
                        ) +
                        context.personal.tr('replace'),
            ),
            actions: FormActions(
              cancelLabel: 'Keep current data',
              label: 'Replace ledger',
              onSave: () => Navigator.pop(ctx, true),
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() {
      _backupBusy = false;
      _backupProgress = null;
    });
    final messenger = _messenger;
    switch (report.outcome) {
      case BackupOutcome.restored:
        widget.onRestore?.call();
        messenger.showSnackBar(
          SnackBar(content: Text(context.label('Ledger restored.'))),
        );
      case BackupOutcome.saved:
        messenger.showSnackBar(
          SnackBar(content: Text(context.label('Backup saved.'))),
        );
      case BackupOutcome.failed:
        final error = report.error;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              context.personal.index != 0
                  ? (report.committed
                        ? context.words('restore ready')
                        : error is BackupFailure
                        ? context.label(error.message)
                        : restore
                        ? context.label(
                            'Could not restore this backup. Your current ledger was kept.',
                          )
                        : context.personal.tr('failed'))
                  : error is BackupFailure
                  ? error.message
                  : report.committed
                  ? 'Ledger restored. Reopen this screen to refresh.'
                  : restore
                  ? 'Could not restore this backup. Your current ledger was kept.'
                  : 'Could not create the backup. Try again.',
            ),
          ),
        );
      case BackupOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => _updates.overlay(_screen());

  Widget _screen() => ScaffoldMessenger(
    key: _messengerKey,
    child: Scaffold(
      appBar: AppBar(
        leading: appBackButton(context),
        title: Text(context.label('Settings')),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
              children: [
                _section(
                  context.label('BACKUP & RESTORE'),
                  hint: context.personal.index == 0
                      ? '.kuber · Max 100 MB'
                      : '.kuber · ${context.personal.tr('maximum')} ${context.personal.digits('100')} MB',
                  children: [
                    _backupAction(restore: false),
                    _divider,
                    _backupAction(restore: true),
                    if (_backupBusy)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          children: [
                            const LinearProgressIndicator(),
                            const SizedBox(height: 8),
                            Text(
                              context.personal.index == 0
                                  ? _backupProgress!
                                  : context.label(_backupProgress!),
                              style: caption,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                ListTile(
                  leading: const Icon(Icons.translate),
                  title: Text(context.personal.tr('display')),
                  trailing: DropdownButton<AssistantLanguage>(
                    value: context.personal,
                    items: [
                      for (final lang in AssistantLanguage.values)
                        DropdownMenuItem(value: lang, child: Text(lang.label)),
                    ],
                    onChanged: (lang) async {
                      if (lang == null) return;
                      try {
                        await AssistantPreferences(SharedPreferencesAsync())
                            .select(lang);
                      } catch (_) {
                        if (mounted)
                          _messengerKey.currentState?.showSnackBar(
                            SnackBar(
                              content: Text(context.personal.tr('error')),
                            ),
                          );
                      }
                    },
                  ),
                ),
                if (widget.assistantConfig case final config?)
                  _section(
                    context.label('PERSONAL'),
                    children: [
                      InkWell(
                        onTap: _isDownloading || _installing || _backupBusy
                            ? null
                            : () => openAssistant(
                                context,
                                config,
                                personalLedger: widget.ledger,
                                settings: true,
                              ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: _row(
                            Icons.auto_awesome_outlined,
                            'Kuber AI',
                            description: context.label(
                              'Activation, language and privacy',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                        ),
                      ),
                    ],
                  ),
                _section(
                  context.label('APP & UPDATES'),
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _status,
                      builder: (_, status, _) => _updateRow(status),
                    ),
                    if (_isDownloading)
                      LinearProgressIndicator(
                        value: _downloadProgress?.progress,
                      ),
                    _divider,
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: _row(
                        Icons.info_outline,
                        context.label('Version'),
                        trailing: Text(
                          _currentVersion.isEmpty
                              ? '—'
                              : context.personal.index == 0
                              ? '$_currentVersion (build $_currentBuildNumber)'
                              : '$_currentVersion ($_currentBuildNumber)',
                          textAlign: TextAlign.end,
                          style: caption.copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  static const _red = Color(0xffff8989);
  static const _divider = Divider(height: 1, color: Color(0x12ffffff));

  Widget _section(
    String title, {
    String? hint,
    bool danger = false,
    required List<Widget> children,
  }) {
    const label = TextStyle(
      color: Color(0xffb1ceef),
      fontSize: 11,
      fontWeight: FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(title, style: label.copyWith(letterSpacing: .65)),
                if (hint != null) Text(hint, style: label),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: danger
                    ? const Color(0x29ff7777)
                    : const Color(0x12ffffff),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: danger
                    ? const [Color(0xff21191a), Color(0xff1b1618)]
                    : const [Color(0xff1e1f21), Color(0xff17181a)],
              ),
              boxShadow: cardShadows,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _backupAction({required bool restore}) {
    void run() => _runBackup(restore);
    final enabled = !_backupBusy;
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      textStyle: WidgetStatePropertyAll(
        Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(
            restore ? Icons.history : Icons.cloud_upload_outlined,
            restore
                ? context.label('Restore backup')
                : context.label('Create backup'),
            description: context.personal.index != 0
                ? context.personal.tr(restore ? 'replace' : 'backupPrivate')
                : restore
                ? 'Select a .kuber file to verify before replacing your ledger. Reminder permissions stay on this device.'
                : 'Exports your full ledger and receipts. Unencrypted, so save to a private location.',
          ),
          const SizedBox(height: 9),
          if (restore)
            OutlinedButton.icon(
              onPressed: enabled ? run : null,
              style: style.copyWith(
                backgroundColor: const WidgetStatePropertyAll(
                  Color(0x0fffffff),
                ),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: Colors.white10),
                ),
              ),
              icon: const Icon(Icons.folder_open, size: 17),
              label: Text(context.label('Choose backup')),
            ).withPress()
          else
            FilledButton.icon(
              onPressed: enabled ? run : null,
              style: style,
              icon: const Icon(Icons.download_outlined, size: 17),
              label: Text(context.label('Save backup')),
            ).withPress(),
        ],
      ),
    );
  }

  Widget _updateRow(UpdateCheckStatus? status) {
    final busy = _isChecking || _isDownloading || _installing;
    final (description, action) = switch (status) {
      _ when _isChecking => ('Checking…', ''),
      _ when _isDownloading => (
        'Downloading update...',
        _downloadProgress == null
            ? ''
            : '${(_downloadProgress!.progress * 100).round()}%',
      ),
      _ when _installing => ('Opening installer…', ''),
      UpdateCheckStatus.upToDate => ('Latest version installed', 'Up to date'),
      UpdateCheckStatus.updateAvailable => ('Update available', 'View'),
      UpdateCheckStatus.failed => ('Check failed', 'Retry'),
      null => ('Check for updates', 'Check'),
    };
    return Semantics(
      button: true,
      hint: busy ? null : context.label('Check for updates'),
      child: InkWell(
        onTap: busy ? null : _checkForUpdates,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: _row(
            Icons.system_update,
            context.label('App Updates'),
            description: context.label(description),
            trailing: action.isEmpty
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : BadgeText(context.personal.digits(context.label(action))),
          ),
        ),
      ).withPress(),
    );
  }

  Widget _row(
    IconData icon,
    String title, {
    String? description,
    Widget? trailing,
    bool danger = false,
  }) {
    final backup = trailing == null;

    return Row(
      crossAxisAlignment: backup || danger
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Container(
          width: backup ? 38 : 34,
          height: backup ? 38 : 34,
          decoration: BoxDecoration(
            color: danger ? const Color(0x22ff5555) : const Color(0x14ffffff),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: danger ? const Color(0x25ff5555) : Colors.white10,
            ),
          ),
          child: Icon(icon, size: backup ? 20 : 18, color: danger ? _red : ice),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            spacing: 8,
            overflowSpacing: 6,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: heading.copyWith(
                      fontSize: backup ? 15 : 14,
                      color: danger ? _red : ice,
                    ),
                  ),
                  if (description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: caption.copyWith(fontSize: 12, height: 1.45),
                    ),
                  ],
                ],
              ),
              if (!danger && trailing != null) trailing,
            ],
          ),
        ),
        if (danger && trailing != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 16),
            child: trailing,
          ),
      ],
    );
  }
}
