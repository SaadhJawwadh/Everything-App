import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import '../../../../../core/services/app_haptics.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/ui/app_bottom_sheet.dart';
import '../../../../../core/ui/app_dialog.dart';
import '../../../../../core/ui/app_snack_bar.dart';
import '../../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../core/ui/module_lock_gate.dart';
import '../../../../../services/backup_service.dart';
import '../../../../../services/backup_vault_key_service.dart';
import '../../../../../core/routes/app_router.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../sync/presentation/screens/p2p_sync_screen.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../../../screens/app_lock_screen.dart';
import '../../../providers/settings_provider.dart';
import '../settings_dialogs.dart';

class SyncBackupSettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const SyncBackupSettingsScreen({super.key, this.highlightSettingId});

  @visibleForTesting
  static Future<bool> confirmRecoveryKeyAuth(String reason) async {
    final auth = LocalAuthentication();
    try {
      final canCheck =
          await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!canCheck) return true;
      final didAuth = await AppLockScreen.withLockIgnored(
        () => auth.authenticate(
          localizedReason: reason,
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        ),
      );
      if (didAuth) {
        await AppLockScreen.resetNativeLockFlag();
      }
      return didAuth;
    } on PlatformException catch (e) {
      if (e.code == 'NotAvailable' ||
          e.code == 'PasscodeNotSet' ||
          e.code == 'NotEnrolled') {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  State<SyncBackupSettingsScreen> createState() => _SyncBackupSettingsScreenState();
}

class _SyncBackupSettingsScreenState extends State<SyncBackupSettingsScreen> {
  String? _activeHighlightId;
  Timer? _highlightTimer;
  String? _busyAction;
  bool _autoBackupDone = false;

  @override
  void initState() {
    super.initState();
    _activeHighlightId = widget.highlightSettingId;
    if (_activeHighlightId != null) {
      _highlightTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) {
          setState(() => _activeHighlightId = null);
        }
      });
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  Future<bool> _confirmLockedModuleAccess(
    BuildContext context,
    SettingsProvider settings,
    String reason,
  ) async {
    final hasLockedModule =
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances') ||
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'health');
    if (!hasLockedModule) return true;
    return SyncBackupSettingsScreen.confirmRecoveryKeyAuth(reason);
  }

  Future<void> _runGuarded(String actionKey, Future<void> Function() action) async {
    if (_busyAction != null) return;
    setState(() => _busyAction = actionKey);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busyAction = null);
      }
    }
  }

  Widget _busyTrailing(Color color, {bool showDone = false}) {
    if (showDone) {
      return Icon(Icons.check_circle_rounded, color: color, size: 22);
    }
    return SizedBox(
      width: 22,
      height: 22,
      child: ExpressiveShapeMorphIndicator(size: 18, color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final l10n = AppLocalizations.of(context);
          final reduceMotion = AppLayout.shouldReduceMotion(context);

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.syncAndBackups ?? l10n?.backupRestore ?? 'Sync, Backups & Recovery',
                showBackButton: true,
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  AppLayout.spaceL,
                  horizontalPad,
                  AppLayout.bottomScrollClearance(context, hasFab: false),
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    SettingsSection(
                      title: l10n?.peerToPeerSync ?? 'Device Sync',
                      icon: Icons.devices_rounded,
                      accentColor: colorScheme.secondary,
                      children: [
                        SettingsTile(
                          icon: Icons.devices_rounded,
                          iconColor: colorScheme.secondary,
                          title: l10n?.p2pDeviceSync ?? 'Device Sync (Wi-Fi)',
                          subtitle: l10n?.p2pDeviceSyncSubtitle ??
                              'Sync directly between your devices with zero cloud accounts',
                          isHighlighted: _activeHighlightId == 'p2p_sync',
                          showArrow: true,
                          onTap: () => AppRouter.push(context, const P2pSyncScreen()),
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: l10n?.encryptedJsonBackups ?? 'Encrypted Backups',
                      icon: Icons.shield_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsTile(
                          icon: Icons.download_outlined,
                          iconColor: colorScheme.primary,
                          title: l10n?.exportBackup ?? 'Export Backup',
                          subtitle: l10n?.exportBackupSubtitle ??
                              'Save all notes, finances, and cycle logs to a protected file',
                          isHighlighted: _activeHighlightId == 'encrypted_backups',
                          trailing: _busyAction == 'export'
                              ? _busyTrailing(colorScheme.primary)
                              : null,
                          showArrow: _busyAction != 'export',
                          onTap: _busyAction != null
                              ? null
                              : () => _runGuarded('export', () async {
                                    final ok = await _confirmLockedModuleAccess(
                                      context,
                                      settings,
                                      l10n?.appLockAuthReason ?? 'Authenticate to export your backup',
                                    );
                                    if (ok && context.mounted) {
                                      await BackupService.exportBackup(context);
                                    }
                                  }),
                        ),
                        SettingsTile(
                          icon: Icons.upload_outlined,
                          iconColor: colorScheme.secondary,
                          title: l10n?.importBackup ?? 'Import Backup',
                          subtitle: l10n?.importBackupSubtitle ??
                              'Merge or restore from a saved backup file',
                          isHighlighted: _activeHighlightId == 'encrypted_backups',
                          trailing: _busyAction == 'import'
                              ? _busyTrailing(colorScheme.secondary)
                              : null,
                          showArrow: _busyAction != 'import',
                          onTap: _busyAction != null
                              ? null
                              : () => _runGuarded('import', () async {
                                    final ok = await _confirmLockedModuleAccess(
                                      context,
                                      settings,
                                      l10n?.appLockAuthReason ?? 'Authenticate to import a backup',
                                    );
                                    if (ok && context.mounted) {
                                      await BackupService.importBackup(context);
                                    }
                                  }),
                        ),
                        SettingsTile(
                          icon: Icons.restore_rounded,
                          iconColor: colorScheme.tertiary,
                          title: l10n?.snapshotsAndRecovery ?? 'Safety Restore Points',
                          subtitle: 'Restore automatic safety copies saved before updates or syncs',
                          isHighlighted: _activeHighlightId == 'database_snapshots',
                          showArrow: true,
                          onTap: _busyAction != null
                              ? null
                              : () => _runGuarded('snapshots', () async {
                                    final ok = await _confirmLockedModuleAccess(
                                      context,
                                      settings,
                                      l10n?.appLockAuthReason ??
                                          'Authenticate to access restore points',
                                    );
                                    if (ok && context.mounted) {
                                      SettingsDialogs.showDatabaseSnapshotsSheet(context);
                                    }
                                  }),
                        ),
                        SettingsTile(
                          icon: Icons.folder_copy_outlined,
                          iconColor: colorScheme.primary,
                          title: 'Saved Auto-Backups',
                          subtitle: 'View, restore, or remove saved local backup copies',
                          isHighlighted: _activeHighlightId == 'browse_auto_backups',
                          showArrow: true,
                          onTap: _busyAction != null
                              ? null
                              : () => _runGuarded('browse', () async {
                                    final ok = await _confirmLockedModuleAccess(
                                      context,
                                      settings,
                                      l10n?.appLockAuthReason ??
                                          'Authenticate to browse saved backups',
                                    );
                                    if (ok && context.mounted) {
                                      await _showAutoBackupBrowserSheet(context);
                                    }
                                  }),
                        ),
                        // Always visible on both Android & iOS so users can import a key on a fresh device
                        SettingsTile(
                          icon: Icons.vpn_key_outlined,
                          iconColor: colorScheme.secondary,
                          title: l10n?.autoBackupRecoveryKey ?? 'Backup Recovery Key',
                          subtitle: l10n?.autoBackupRecoveryKeySubtitle ??
                              'Copy or import the key to unlock auto-backups on a new phone',
                          isHighlighted: _activeHighlightId == 'recovery_key',
                          showArrow: true,
                          onTap: _busyAction != null
                              ? null
                              : () => _showRecoveryKeySheet(context),
                        ),
                      ],
                    ),
                    if (!kIsWeb && Platform.isAndroid)
                      SettingsSection(
                        title: l10n?.automatedBackgroundBackups ?? 'Automatic Backups',
                        icon: Icons.cloud_sync_outlined,
                        accentColor: colorScheme.secondary,
                        children: [
                          SettingsSwitchTile(
                            icon: Icons.cloud_sync_outlined,
                            iconColor: colorScheme.secondary,
                            title: l10n?.automaticBackups ?? 'Automatic Backups',
                            subtitle: l10n?.automaticBackupsSubtitle ??
                                'Keep regular encrypted backup copies on this device',
                            isHighlighted: _activeHighlightId == 'auto_backup',
                            value: settings.autoBackupEnabled,
                            onChanged: (value) async {
                              await settings.setAutoBackupEnabled(value);
                            },
                          ),
                          if (settings.autoBackupEnabled) ...[
                            SettingsTile(
                              icon: Icons.schedule_outlined,
                              iconColor: colorScheme.primary,
                              title: l10n?.backupFrequency ?? 'Backup Frequency',
                              subtitle: l10n?.backupFrequencySubtitle ??
                                  'How often automatic backups are saved',
                              valueBadge: SettingsDialogs.getFrequencyLabel(settings.autoBackupFrequency),
                              showArrow: true,
                              onTap: () => SettingsDialogs.showFrequencyPicker(context, settings),
                            ),
                            SettingsTile(
                              icon: Icons.folder_outlined,
                              iconColor: colorScheme.secondary,
                              title: l10n?.backupLocation ?? 'Backup Location',
                              subtitle: settings.autoBackupPath ??
                                  (l10n?.secureAppStorage ?? 'Secure App Storage (Recommended)'),
                              showArrow: true,
                              onTap: () => SettingsDialogs.showBackupLocationPicker(context, settings),
                            ),
                            if (settings.lastAutoBackupTime != null)
                              SettingsTile(
                                icon: Icons.history_outlined,
                                iconColor: colorScheme.tertiary,
                                title: l10n?.lastAutoBackup ?? 'Last Backup',
                                subtitle: l10n?.lastAutoBackupSubtitle ??
                                    'Most recent completed backup',
                                valueBadge: SettingsDialogs.formatLastBackupTime(
                                  context,
                                  settings.lastAutoBackupTime!,
                                ),
                              ),
                            SettingsTile(
                              icon: Icons.play_arrow_rounded,
                              iconColor: colorScheme.primary,
                              title: l10n?.runAutoBackupNow ?? 'Back Up Now',
                              subtitle: l10n?.runAutoBackupNowSubtitle ??
                                  'Save and verify a backup copy right now',
                              trailing: (_busyAction == 'auto_backup' || _autoBackupDone)
                                  ? _busyTrailing(
                                      colorScheme.primary,
                                      showDone: _autoBackupDone,
                                    )
                                  : null,
                              showArrow: _busyAction != 'auto_backup' && !_autoBackupDone,
                              onTap: _busyAction != null
                                  ? null
                                  : () => _runGuarded('auto_backup', () async {
                                        AppHaptics.selectionClick();
                                        final ok = await _confirmLockedModuleAccess(
                                          context,
                                          settings,
                                          l10n?.appLockAuthReason ??
                                              'Authenticate to run an encrypted backup',
                                        );
                                        if (!ok || !context.mounted) return;
                                        final success = await BackupService.performAutoBackupNow(context);
                                        if (success && mounted) {
                                          AppHaptics.mediumImpact();
                                          setState(() => _autoBackupDone = true);
                                          await Future.delayed(
                                            reduceMotion
                                                ? const Duration(milliseconds: 120)
                                                : AppLayout.animTrustBeat,
                                          );
                                          if (mounted) {
                                            setState(() => _autoBackupDone = false);
                                          }
                                        }
                                      }),
                            ),
                          ],
                        ],
                      ),
                    SettingsSection(
                      title: 'Spreadsheets (CSV)',
                      icon: Icons.table_chart_outlined,
                      accentColor: colorScheme.tertiary,
                      children: [
                        SettingsTile(
                          icon: Icons.file_download_outlined,
                          iconColor: colorScheme.tertiary,
                          title: 'Export Transactions (CSV)',
                          subtitle: 'Share your financial ledger for Excel or Google Sheets',
                          isHighlighted: _activeHighlightId == 'csv_import_export',
                          trailing: _busyAction == 'csv_export'
                              ? _busyTrailing(colorScheme.tertiary)
                              : null,
                          showArrow: _busyAction != 'csv_export',
                          onTap: _busyAction != null
                              ? null
                              : () => _runGuarded('csv_export', () async {
                                    final ok = await _confirmLockedModuleAccess(
                                      context,
                                      settings,
                                      l10n?.appLockAuthReason ?? 'Authenticate to export transactions',
                                    );
                                    if (ok && context.mounted) {
                                      await BackupService.exportTransactionsToCsv(context);
                                    }
                                  }),
                        ),
                        SettingsTile(
                          icon: Icons.file_upload_outlined,
                          iconColor: colorScheme.tertiary,
                          title: 'Import Transactions (CSV)',
                          subtitle: 'Bulk import transaction rows from a CSV file',
                          isHighlighted: _activeHighlightId == 'csv_import_export',
                          trailing: _busyAction == 'csv_import'
                              ? _busyTrailing(colorScheme.tertiary)
                              : null,
                          showArrow: _busyAction != 'csv_import',
                          onTap: _busyAction != null
                              ? null
                              : () => _runGuarded('csv_import', () async {
                                    final ok = await _confirmLockedModuleAccess(
                                      context,
                                      settings,
                                      l10n?.appLockAuthReason ?? 'Authenticate to import transactions',
                                    );
                                    if (ok && context.mounted) {
                                      await BackupService.importTransactionsFromCsv(context);
                                    }
                                  }),
                        ),
                      ],
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRecoveryKeySheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await SyncBackupSettingsScreen.confirmRecoveryKeyAuth(
      l10n?.appLockAuthReason ??
          'Authenticate to access your Backup Recovery Key',
    );
    if (!ok) return;

    final currentKey = await BackupVaultKeyService.instance.getOrCreateVaultKey();
    if (!context.mounted) return;
    final importController = TextEditingController();

    await AppBottomSheet.show(
      context: context,
      title: l10n?.autoBackupRecoveryKey ?? 'Backup Recovery Key',
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: AppBottomSheet.keyboardInsetOf(context) + AppLayout.spaceM,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Save this key somewhere safe outside this phone so you can unlock automated backups if you switch or reset devices.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppLayout.spaceM),
            if (currentKey != null) ...[
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: currentKey));
                  AppHaptics.mediumImpact();
                  if (context.mounted) {
                    final messenger = ScaffoldMessenger.of(context);
                    final bar = AppSnackBar.build(
                      context,
                      message: 'Recovery key copied to clipboard',
                      type: SnackBarType.info,
                    );
                    Navigator.pop(context);
                    messenger.showSnackBar(bar);
                  }
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy Recovery Key'),
              ),
              const SizedBox(height: AppLayout.spaceL),
            ],
            TextField(
              controller: importController,
              decoration: InputDecoration(
                labelText: 'Import Recovery Key (New Device)',
                hintText: 'Paste saved key...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                ),
              ),
            ),
            const SizedBox(height: AppLayout.spaceM),
            OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await AppDialog.show<bool>(
                  context: context,
                  builder: (dialogCtx) => AppDialog(
                    title: 'Replace Active Recovery Key?',
                    content: const Text(
                      'Importing a recovery key replaces your current key. Double-check that you pasted the exact key.',
                    ),
                    confirmLabel: 'Import Key',
                    isDestructive: true,
                    onConfirm: () => Navigator.of(dialogCtx).pop(true),
                  ),
                );
                if (confirmed != true || !context.mounted) return;
                final ok = await BackupVaultKeyService.instance.importVaultKey(importController.text);
                if (context.mounted) {
                  Navigator.pop(context);
                  AppSnackBar.show(
                    context,
                    message: ok
                        ? 'Recovery key imported'
                        : 'Invalid recovery key (must be at least 16 characters)',
                    type: ok ? SnackBarType.success : SnackBarType.error,
                  );
                }
              },
              icon: const Icon(Icons.key_rounded),
              label: const Text('Import Key'),
            ),
          ],
        ),
      ),
    );
    importController.dispose();
  }

  Future<List<({File file, FileStat stat})>> _loadAutoBackupEntries() async {
    final files = await BackupService.listInternalAutoBackups();
    final entries = <({File file, FileStat stat})>[];
    for (final f in files) {
      try {
        final stat = await f.stat();
        entries.add((file: f, stat: stat));
      } catch (_) {}
    }
    return entries;
  }

  Future<void> _showAutoBackupBrowserSheet(BuildContext context) async {
    var entriesFuture = _loadAutoBackupEntries();
    await AppBottomSheet.show<void>(
      context: context,
      title: 'Saved Auto-Backups',
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final cs = Theme.of(sheetCtx).colorScheme;
          return FutureBuilder<List<({File file, FileStat stat})>>(
            future: entriesFuture,
            builder: (ctx, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppLayout.spaceXL),
                    child: ExpressiveShapeMorphIndicator(size: 32),
                  ),
                );
              }
              final entries = snapshot.data ?? [];
              if (entries.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppLayout.spaceXL),
                  child: Text(
                    'No saved auto-backups yet. Tap "Back Up Now" or enable Automatic Backups.',
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                );
              }
              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (itemCtx, i) {
                    final entry = entries[i];
                    final f = entry.file;
                    final stat = entry.stat;
                    final kb = (stat.size / 1024).toStringAsFixed(1);
                    final name = f.path.split(Platform.pathSeparator).last;
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        leading: Icon(Icons.inventory_2_outlined, color: cs.primary),
                        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('$kb KB · ${stat.modified.toLocal().toString().split('.').first}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.restore_rounded, color: cs.primary),
                              tooltip: 'Restore or Merge',
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              onPressed: () async {
                                Navigator.pop(sheetCtx);
                                if (context.mounted) {
                                  await BackupService.importBackupFromFile(context, f);
                                }
                              },
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                              tooltip: 'Delete Backup',
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              onPressed: () async {
                                final l10n = AppLocalizations.of(sheetCtx);
                                final confirmed = await AppDialog.showConfirm(
                                  context: sheetCtx,
                                  title: 'Delete Auto-Backup?',
                                  message: l10n?.autoBackupDeleteConfirm ??
                                      'Permanently delete this saved backup copy? This cannot be undone.',
                                  confirmLabel: 'Delete',
                                  isDestructive: true,
                                );
                                if (confirmed != true || !sheetCtx.mounted) return;
                                await BackupService.deleteInternalAutoBackup(f.path);
                                setSheetState(() {
                                  entriesFuture = _loadAutoBackupEntries();
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
