import 'dart:io';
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

class SyncBackupSettingsScreen extends StatelessWidget {
  const SyncBackupSettingsScreen({super.key});

  Future<bool> _confirmLockedModuleAccess(
    BuildContext context,
    SettingsProvider settings,
    String reason,
  ) async {
    final hasLockedModule =
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances') ||
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'health');
    if (!hasLockedModule) return true;
    return confirmRecoveryKeyAuth(reason);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final l10n = AppLocalizations.of(context);
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.syncAndBackups ?? l10n?.backupRestore ?? 'Data, Sync & Backups',
                showBackButton: true,
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceXL,
                  vertical: AppLayout.spaceL,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    SettingsSection(
                      title: l10n?.peerToPeerSync ?? 'Peer-to-Peer Sync',
                      icon: Icons.devices_rounded,
                      accentColor: const Color(0xFF0EA5E9),
                      children: [
                        SettingsTile(
                          icon: Icons.devices_rounded,
                          iconColor: const Color(0xFF0EA5E9),
                          title: l10n?.p2pDeviceSync ?? 'P2P Device Sync',
                          subtitle: l10n?.p2pDeviceSyncSubtitle ?? 'Zero-cloud Wi-Fi sync for notes and financial records',
                          showArrow: true,
                          onTap: () => AppRouter.push(context, const P2pSyncScreen()),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceL),
                    SettingsSection(
                      title: l10n?.encryptedJsonBackups ?? 'Encrypted JSON Backups',
                      icon: Icons.shield_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsTile(
                          icon: Icons.download_outlined,
                          iconColor: colorScheme.primary,
                          title: l10n?.exportBackup ?? 'Export Backup',
                          subtitle: l10n?.exportBackupSubtitle ?? 'Save notes and ledgers to an encrypted file',
                          showArrow: true,
                          onTap: () async {
                            final ok = await _confirmLockedModuleAccess(
                              context,
                              settings,
                              l10n?.appLockAuthReason ?? 'Authenticate to export your backup',
                            );
                            if (ok && context.mounted) {
                              await BackupService.exportBackup(context);
                            }
                          },
                        ),
                        SettingsTile(
                          icon: Icons.upload_outlined,
                          iconColor: colorScheme.secondary,
                          title: l10n?.importBackup ?? 'Import Backup',
                          subtitle: l10n?.importBackupSubtitle ?? 'Restore from an encrypted JSON backup file',
                          showArrow: true,
                          onTap: () async {
                            final ok = await _confirmLockedModuleAccess(
                              context,
                              settings,
                              l10n?.appLockAuthReason ?? 'Authenticate to import a backup',
                            );
                            if (ok && context.mounted) {
                              await BackupService.importBackup(context);
                            }
                          },
                        ),
                        SettingsTile(
                          icon: Icons.restore_rounded,
                          iconColor: colorScheme.tertiary,
                          title: l10n?.snapshotsAndRecovery ?? 'Snapshots & Recovery',
                          subtitle: l10n?.snapshotsAndRecoverySubtitle ?? 'Inspect or restore rolling pre-migration & pre-sync snapshots',
                          showArrow: true,
                          onTap: () async {
                            final ok = await _confirmLockedModuleAccess(
                              context,
                              settings,
                              l10n?.appLockAuthReason ?? 'Authenticate to access database snapshots',
                            );
                            if (ok && context.mounted) {
                              SettingsDialogs.showDatabaseSnapshotsSheet(context);
                            }
                          },
                        ),
                        SettingsTile(
                          icon: Icons.folder_copy_outlined,
                          iconColor: colorScheme.primary,
                          title: 'Browse Auto-Backups',
                          subtitle: 'List, restore, or delete rolling internal encrypted backups',
                          showArrow: true,
                          onTap: () async {
                            final ok = await _confirmLockedModuleAccess(
                              context,
                              settings,
                              l10n?.appLockAuthReason ?? 'Authenticate to browse auto-backups',
                            );
                            if (ok && context.mounted) {
                              await _showAutoBackupBrowserSheet(context);
                            }
                          },
                        ),
                        if (!kIsWeb && Platform.isIOS)
                          SettingsTile(
                            icon: Icons.vpn_key_outlined,
                            iconColor: colorScheme.secondary,
                            title: l10n?.autoBackupRecoveryKey ?? 'Auto-Backup Recovery Key',
                            subtitle: l10n?.autoBackupRecoveryKeySubtitle ??
                                'Copy or import key to restore encrypted auto-backups',
                            showArrow: true,
                            onTap: () => _showRecoveryKeySheet(context),
                          ),
                      ],
                    ),
                    if (!kIsWeb && Platform.isAndroid) ...[
                      const SizedBox(height: AppLayout.spaceL),
                      SettingsSection(
                        title: l10n?.automatedBackgroundBackups ?? 'Automated Background Backups',
                        icon: Icons.cloud_sync_outlined,
                        accentColor: const Color(0xFF0EA5E9),
                        children: [
                          SettingsSwitchTile(
                            icon: Icons.cloud_sync_outlined,
                            iconColor: const Color(0xFF0EA5E9),
                            title: l10n?.automaticBackups ?? 'Automatic Backups',
                            subtitle: l10n?.automaticBackupsSubtitle ?? 'Schedule regular encrypted local backups',
                            value: settings.autoBackupEnabled,
                            onChanged: (value) async {
                              await settings.setAutoBackupEnabled(value);
                            },
                          ),
                          AnimatedSize(
                            duration: AppLayout.shouldReduceMotion(context)
                                ? Duration.zero
                                : AppLayout.animShort,
                            curve: AppLayout.curveStrongEaseOut,
                            child: settings.autoBackupEnabled
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SettingsTile(
                                        icon: Icons.schedule_outlined,
                                        iconColor: colorScheme.primary,
                                        title: l10n?.backupFrequency ?? 'Backup Frequency',
                                        subtitle: l10n?.backupFrequencySubtitle ?? 'Frequency of automated backup tasks',
                                        valueBadge: SettingsDialogs.getFrequencyLabel(settings.autoBackupFrequency),
                                        showArrow: true,
                                        onTap: () => SettingsDialogs.showFrequencyPicker(context, settings),
                                      ),
                                      SettingsTile(
                                        icon: Icons.folder_outlined,
                                        iconColor: colorScheme.secondary,
                                        title: l10n?.backupLocation ?? 'Backup Location',
                                        subtitle: settings.autoBackupPath ?? (l10n?.secureAppStorage ?? 'Secure App Storage (Resilient)'),
                                        showArrow: true,
                                        onTap: () => SettingsDialogs.showBackupLocationPicker(context, settings),
                                      ),
                                      if (settings.lastAutoBackupTime != null)
                                        SettingsTile(
                                          icon: Icons.history_outlined,
                                          iconColor: colorScheme.tertiary,
                                          title: l10n?.lastAutoBackup ?? 'Last Auto Backup',
                                          subtitle: l10n?.lastAutoBackupSubtitle ?? 'Most recent successful backup',
                                          valueBadge: SettingsDialogs.formatLastBackupTime(context, settings.lastAutoBackupTime!),
                                        ),
                                      SettingsTile(
                                        icon: Icons.play_arrow_rounded,
                                        iconColor: colorScheme.primary,
                                        title: l10n?.runAutoBackupNow ?? 'Run Auto-Backup Now',
                                        subtitle: l10n?.runAutoBackupNowSubtitle ?? 'Trigger and verify background auto-backup immediately',
                                        showArrow: true,
                                        onTap: () async {
                                          AppHaptics.selectionClick();
                                          if (context.mounted) {
                                            await BackupService.performAutoBackupNow(context);
                                          }
                                        },
                                      ),
                                      SettingsTile(
                                        icon: Icons.vpn_key_outlined,
                                        iconColor: colorScheme.secondary,
                                        title: l10n?.autoBackupRecoveryKey ?? 'Auto-Backup Recovery Key',
                                        subtitle: l10n?.autoBackupRecoveryKeySubtitle ?? 'Copy or import key to restore encrypted auto-backups',
                                        showArrow: true,
                                        onTap: () => _showRecoveryKeySheet(context),
                                      ),
                                    ],
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: AppLayout.bottomScrollClearance(context)),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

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

  Future<void> _showRecoveryKeySheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmRecoveryKeyAuth(
      l10n?.appLockAuthReason ??
          'Authenticate to access your Auto-Backup Recovery Key',
    );
    if (!ok) return;

    final currentKey = await BackupVaultKeyService.instance.getOrCreateVaultKey();
    if (!context.mounted) return;
    final importController = TextEditingController();

    await AppBottomSheet.show(
      context: context,
      title: l10n?.autoBackupRecoveryKey ?? 'Auto-Backup Recovery Key',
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
              'Save this key securely outside this phone to decrypt automated backups if you switch or wipe devices.',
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
                      'Importing a recovery key replaces your current vault key. Make sure you pasted the exact key.',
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
                    message: ok ? 'Recovery key imported' : 'Invalid recovery key (must be at least 16 characters)',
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

  Future<void> _showAutoBackupBrowserSheet(BuildContext context) async {
    var files = await BackupService.listInternalAutoBackups();
    if (!context.mounted) return;
    await AppBottomSheet.show<void>(
      context: context,
      title: 'Internal Auto-Backups',
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final cs = Theme.of(sheetCtx).colorScheme;
          if (files.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppLayout.spaceXL),
              child: Text(
                'No internal auto-backups found yet. Run "Auto-Backup Now" or enable scheduled backups.',
                textAlign: TextAlign.center,
                style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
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
              itemCount: files.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final f = files[i];
                final stat = f.statSync();
                final kb = (stat.size / 1024).toStringAsFixed(1);
                final name = f.path.split(Platform.pathSeparator).last;
                return ListTile(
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
                          await BackupService.importBackupFromFile(context, f);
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
                                'Permanently delete this internal encrypted auto-backup? This cannot be undone.',
                            confirmLabel: 'Delete',
                            isDestructive: true,
                          );
                          if (confirmed != true || !sheetCtx.mounted) return;
                          await BackupService.deleteInternalAutoBackup(f.path);
                          files = await BackupService.listInternalAutoBackups();
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
