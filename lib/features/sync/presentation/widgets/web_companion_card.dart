import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_chip.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../services/backup_service.dart';
import '../../../../services/p2p_sync_service.dart';
import '../../providers/p2p_sync_provider.dart';

/// Control card for the LAN Wi-Fi Browser Companion, transport capabilities, and security hygiene.
class WebCompanionCard extends StatelessWidget {
  final P2pSyncProvider syncProvider;

  const WebCompanionCard({super.key, required this.syncProvider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final ip = syncProvider.localIpAddress;
    final lanUrl = (ip != null && ip.isNotEmpty)
        ? 'http://$ip:${P2pSyncService.httpSyncPort}/'
        : null;
    final sessions = syncProvider.activeCompanionSessionCount;
    final isEnabled = syncProvider.isWebCompanionEnabled;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.web_rounded, color: colorScheme.primary, size: 20),
              const SizedBox(width: AppLayout.spaceS),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Web Companion 2.0',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      isEnabled
                          ? '$sessions active ${sessions == 1 ? 'session' : 'sessions'} · Read/Write Notes over LAN'
                          : 'Disabled for browser access',
                      style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: isEnabled,
                onChanged: (val) {
                  AppHaptics.selectionClick();
                  syncProvider.setWebCompanionEnabled(val);
                },
              ),
            ],
          ),
          if (isEnabled && lanUrl != null) ...[
            const SizedBox(height: AppLayout.spaceS),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      lanUrl,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    tooltip: 'Copy LAN URL',
                    onPressed: () {
                      AppHaptics.selectionClick();
                      Clipboard.setData(ClipboardData(text: lanUrl));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Companion URL copied to clipboard'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppLayout.spaceS),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              const AppChip(label: 'LAN Wi-Fi', isSelected: true),
              const AppChip(label: 'UDP Discovery', isSelected: true),
              AppChip(
                label: syncProvider.connectedRelayCount > 0 ? 'E2EE Relay Active' : 'E2EE Relay',
                isSelected: syncProvider.connectedRelayCount > 0,
              ),
            ],
          ),
          const SizedBox(height: AppLayout.spaceS),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: sessions > 0
                      ? () {
                          AppHaptics.mediumImpact();
                          syncProvider.revokeCompanionSessions();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('All browser companion sessions revoked'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text('Revoke ($sessions)'),
                ),
              ),
              const SizedBox(width: AppLayout.spaceS),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirmed = await AppDialog.showConfirm(
                      context: context,
                      title: 'Rotate Pair Code?',
                      message:
                          'Existing paired devices retain trusted history, while new devices or browser sessions will need the new 6-digit code.',
                      confirmLabel: 'Rotate Code',
                    );
                    if (confirmed == true) {
                      AppHaptics.mediumImpact();
                      final newCode = syncProvider.generateNewPairCode();
                      syncProvider.revokeCompanionSessions();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('New pair code active: $newCode'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Rotate Code'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Offline manual JSON export/import card extracted from P2pSyncScreen.
class OfflineBackupFallbackCard extends StatelessWidget {
  final Future<bool> Function() onEnsureUnlocked;

  const OfflineBackupFallbackCard({
    super.key,
    required this.onEnsureUnlocked,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.folder_zip_rounded, color: colorScheme.secondary, size: 20),
              const SizedBox(width: AppLayout.spaceS),
              Text(
                'Offline Backup File Fallback',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Share offline backup files via Bluetooth, Nearby Share, or Google Drive as a manual fallback.',
            style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppLayout.spaceM),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      if (!await onEnsureUnlocked()) return;
                      if (context.mounted) {
                        await BackupService.exportBackup(context);
                      }
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text(
                      'Export & Share',
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppLayout.spaceS),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      if (!await onEnsureUnlocked()) return;
                      if (context.mounted) {
                        await BackupService.importBackup(context);
                      }
                    },
                    icon: const Icon(Icons.file_open_rounded, size: 18),
                    label: const Text(
                      'Import File',
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
