import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../utils/app_constants.dart';
import '../../../../data/database_helper.dart';
import '../../../../data/transaction_category.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../../../../screens/app_lock_screen.dart';
import '../../../../services/backup_service.dart';
import '../../../../services/backup_vault_key_service.dart';
import '../../../finances/providers/financial_manager_provider.dart';
import '../../../finances/providers/savings_goal_provider.dart';
import '../../../finances/providers/split_bill_provider.dart';
import '../../../health/providers/period_tracker_provider.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../utils/widget_helper.dart';
import '../../../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';

/// Centralized modal sheets and picker dialogs for Settings.
class SettingsDialogs {
  SettingsDialogs._();

  static Future<PackageInfo>? _cachedPackageInfo;
  static bool _isPickingBackupLocation = false;

  /// Returns a process-cached [PackageInfo] future to avoid `'Loading...'` flickers.
  static Future<PackageInfo> getPackageInfo() {
    return _cachedPackageInfo ??= PackageInfo.fromPlatform();
  }

  static void showTrashPurgeDialog(BuildContext context, SettingsProvider settings) {
    final options = [
      (label: '7 Days', days: 7, desc: 'Auto-delete items 7 days old'),
      (label: '14 Days', days: 14, desc: 'Auto-delete items 14 days old'),
      (label: '30 Days (Default)', days: 30, desc: 'Auto-delete items 30 days old'),
      (label: 'Disabled', days: 0, desc: 'Never auto-delete deleted notes'),
    ];

    AppBottomSheet.show(
      context: context,
      title: 'Trash Auto-Delete Duration',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.map((opt) {
              final isSelected = settings.trashAutoPurgeDays == opt.days;
              final colorScheme = Theme.of(context).colorScheme;

              return Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Icon(
                    Icons.auto_delete_outlined,
                    color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    opt.label,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? colorScheme.primary : colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    opt.desc,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
                      : null,
                  onTap: () {
                    AppHaptics.selectionClick();
                    settings.setTrashAutoPurgeDays(opt.days);
                    Navigator.pop(context);
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  static void showLanguagePicker(BuildContext context, SettingsProvider settings) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final languages = [
      {
        'code': 'system',
        'name': l10n?.languageSystem ?? 'System Default',
        'native': 'Follow Device Language',
        'icon': Icons.brightness_auto_rounded,
      },
      {
        'code': 'en',
        'name': 'English',
        'native': 'English (United States)',
        'icon': Icons.language_rounded,
      },
      {
        'code': 'zh',
        'name': '中文',
        'native': 'Chinese (Simplified)',
        'icon': Icons.translate_rounded,
      },
      {
        'code': 'pt',
        'name': 'Português',
        'native': 'Portuguese (Portugal / Brazil)',
        'icon': Icons.public_rounded,
      },
      {
        'code': 'es',
        'name': 'Español',
        'native': 'Spanish (Latin America / Spain)',
        'icon': Icons.travel_explore_rounded,
      },
      {
        'code': 'fr',
        'name': 'Français',
        'native': 'French (France / Canada)',
        'icon': Icons.language_rounded,
      },
      {
        'code': 'de',
        'name': 'Deutsch',
        'native': 'German (Germany / Austria)',
        'icon': Icons.translate_rounded,
      },
      {
        'code': 'ta',
        'name': 'தமிழ்',
        'native': 'Tamil (Sri Lanka / India)',
        'icon': Icons.translate_rounded,
      },
      {
        'code': 'ru',
        'name': 'Русский',
        'native': 'Russian (Россия / СНГ)',
        'icon': Icons.language_rounded,
      },
    ];

    AppBottomSheet.show(
      context: context,
      title: l10n?.appLanguage ?? 'App Language',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: ListView(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.zero,
          children: languages.map((lang) {
            final isSelected = settings.selectedLanguageCode == lang['code'];

            return Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? colorScheme.primary.withValues(alpha: 0.15)
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  ),
                  child: Icon(
                    lang['icon'] as IconData,
                    size: 20,
                    color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
                  ),
                ),
                title: Text(
                  lang['name'] as String,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? colorScheme.primary : colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  lang['native'] as String,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: isSelected
                    ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
                    : null,
                onTap: () {
                  AppHaptics.selectionClick();
                  settings.setSelectedLanguage(lang['code'] as String);
                  Navigator.pop(context);
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  static void showCurrencyPicker(BuildContext context, SettingsProvider settings) {
    final l10n = AppLocalizations.of(context);
    const currencies = AppConstants.curatedCurrencies;

    AppBottomSheet.show(
      context: context,
      title: l10n?.selectCurrency ?? 'Select Currency',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: ListView(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.zero,
          children: currencies.map((c) {
            final isSelected = settings.currency == c.symbol ||
                settings.currency == c.code ||
                settings.currencySymbol == c.symbol;
            final colorScheme = Theme.of(context).colorScheme;

            return Material(
              color: Colors.transparent,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isSelected
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerHighest,
                  child: Text(
                    c.symbol,
                    style: TextStyle(
                      color: isSelected ? colorScheme.onPrimary : colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text('${c.code} - ${c.name}'),
                trailing: isSelected
                    ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
                    : null,
                onTap: () {
                  AppHaptics.selectionClick();
                  settings.setCurrency(c.code);
                  Navigator.pop(context);
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  static void showDefaultPaymentInfoDialog(BuildContext context, SettingsProvider settings) {
    final controller = TextEditingController(text: settings.defaultPaymentInfo);

    AppDialog.show(
      context: context,
      builder: (ctx) => AppDialog(
        title: 'Default Payment Details',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your bank account number, UPI ID, or mobile pay info. This will be automatically included in WhatsApp reminders to friends.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. Bank: Commercial Bank\nAcc: 1234567890\nName: John Doe',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        confirmLabel: 'Save',
        onConfirm: () {
          settings.setDefaultPaymentInfo(controller.text.trim());
          Navigator.of(ctx).pop();
        },
      ),
    ).whenComplete(controller.dispose);
  }

  static void showNotificationTextDialog(BuildContext context, SettingsProvider settings) {
    final controller = TextEditingController(text: settings.discreetNotificationText);
    String? errorText;

    AppDialog.show(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AppDialog(
          title: 'Discreet Notification Text',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Custom text shown on your lock screen when cycle alerts arrive. Keep it subtle for privacy.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                onChanged: (_) {
                  if (errorText != null) {
                    setDialogState(() => errorText = null);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'e.g. Personal Reminder, Self-care note',
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          confirmLabel: 'Save',
          onConfirm: () {
            final val = controller.text.trim();
            if (val.isEmpty) {
              setDialogState(() => errorText = 'Enter a short message');
              return;
            }
            settings.setDiscreetNotificationText(val);
            Navigator.of(ctx).pop();
          },
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  static void showTimeoutPicker(BuildContext context, SettingsProvider settings) {
    final timeouts = [0, 30, 60, 300, 900];

    AppBottomSheet.show(
      context: context,
      title: AppLocalizations.of(context)?.autoLockTimeoutTitle ?? 'Auto-Lock Timeout',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: timeouts.map((t) {
              final isSelected = settings.appLockTimeout == t;
              final colorScheme = Theme.of(context).colorScheme;

              return Material(
                color: Colors.transparent,
                child: ListTile(
                  title: Text(getTimeoutLabel(context, t)),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
                      : null,
                  onTap: () {
                    AppHaptics.selectionClick();
                    settings.setAppLockTimeout(t);
                    Navigator.pop(context);
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  static void showFrequencyPicker(BuildContext context, SettingsProvider settings) {
    final frequencies = [
      (label: 'Daily', value: 'daily'),
      (label: 'Weekly', value: 'weekly'),
      (label: 'Monthly', value: 'monthly'),
    ];

    AppBottomSheet.show(
      context: context,
      title: 'Backup Frequency',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: frequencies.map((f) {
              final isSelected = settings.autoBackupFrequency == f.value;
              final colorScheme = Theme.of(context).colorScheme;

              return Material(
                color: Colors.transparent,
                child: ListTile(
                  title: Text(f.label),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
                      : null,
                  onTap: () {
                    AppHaptics.selectionClick();
                    settings.setAutoBackupFrequency(f.value);
                    Navigator.pop(context);
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  static Future<void> showBackupLocationPicker(BuildContext context, SettingsProvider settings) async {
    if (_isPickingBackupLocation) return;
    final hasCustomPath = settings.autoBackupPath != null && settings.autoBackupPath!.isNotEmpty;

    if (!hasCustomPath) {
      await _pickAndInitializeBackupFolder(context, settings);
      return;
    }

    await AppBottomSheet.show<void>(
      context: context,
      title: 'Backup Location',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.55,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Current folder: ${settings.autoBackupPath}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: AppLayout.spaceM),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Icon(Icons.folder_open_rounded, color: Theme.of(context).colorScheme.primary),
                  title: const Text('Choose a Different Folder'),
                  subtitle: const Text('Pick another folder and save a fresh backup copy there'),
                  onTap: () async {
                    Navigator.pop(context);
                    await _pickAndInitializeBackupFolder(context, settings);
                  },
                ),
              ),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Icon(Icons.shield_outlined, color: Theme.of(context).colorScheme.secondary),
                  title: const Text('Reset to Secure App Storage'),
                  subtitle: const Text('Recommended — never loses folder permission after updates'),
                  onTap: () async {
                    AppHaptics.selectionClick();
                    await settings.setAutoBackupPath(null);
                    if (context.mounted) {
                      Navigator.pop(context);
                      AppSnackBar.showSuccess(
                        context,
                        message: 'Auto-backup reset to Secure App Storage.',
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _pickAndInitializeBackupFolder(BuildContext context, SettingsProvider settings) async {
    if (_isPickingBackupLocation) return;
    _isPickingBackupLocation = true;
    BuildContext? busyCtx;
    try {
      final selectedDirectory = await AppLockScreen.withLockIgnored(
        () => FilePicker.platform.getDirectoryPath(),
      );
      if (selectedDirectory != null && selectedDirectory.isNotEmpty) {
        if (context.mounted) {
          unawaited(
            showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (dCtx) {
                busyCtx = dCtx;
                return PopScope(
                  canPop: false,
                  child: AlertDialog(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
                    ),
                    content: const Row(
                      children: [
                        ExpressiveShapeMorphIndicator(size: 28),
                        SizedBox(width: AppLayout.spaceL),
                        Expanded(child: Text('Initializing backup folder...')),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        }

        final targetDir = Directory(selectedDirectory);
        if (!await targetDir.exists()) {
          await targetDir.create(recursive: true);
        }

        // Initialize a clean encrypted backup immediately into the target directory.
        final vaultKey = await BackupVaultKeyService.instance.getOrCreateVaultKey();
        if (vaultKey == null || vaultKey.isEmpty) {
          throw Exception('Backup vault key unavailable');
        }
        final jsonContent = await generateBackupJson(
          settingsOverride: settings.toBackupMap(),
        );
        final encryptedContent = await BackupService.encryptBackupJsonAsync(
          jsonContent,
          vaultKey,
          keySource: 'vault',
        );
        final dateStr = DateTime.now().toString().replaceAll(RegExp(r'[: ]'), '_').split('.')[0];
        final fileName = 'notebook_auto_backup_$dateStr.json';
        final initialFile = File('${targetDir.path}/$fileName');
        await initialFile.writeAsString(encryptedContent);

        AppHaptics.mediumImpact();
        await settings.setAutoBackupPath(selectedDirectory);
        await settings.setLastAutoBackupTime(DateTime.now().toIso8601String());

        if (busyCtx != null && busyCtx!.mounted) {
          Navigator.of(busyCtx!).pop();
          busyCtx = null;
        }
        if (context.mounted) {
          AppSnackBar.showSuccess(
            context,
            message: 'Backup folder ready: $selectedDirectory',
          );
        }
      }
    } catch (e) {
      if (busyCtx != null && busyCtx!.mounted) {
        Navigator.of(busyCtx!).pop();
        busyCtx = null;
      }
      debugPrint('Custom backup directory setup failed ($e), falling back to app storage');
      await settings.setAutoBackupPath(null); // Resilient fallback to protected app storage
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          message: 'Could not write to folder. Using Secure App Storage instead.',
        );
      }
    } finally {
      if (busyCtx != null && busyCtx!.mounted) {
        Navigator.of(busyCtx!).pop();
      }
      _isPickingBackupLocation = false;
    }
  }

  static void showDatabaseSnapshotsSheet(BuildContext context) {
    var snapshotsFuture = DatabaseHelper.instance.getAvailableSnapshots();
    var isCreatingSnapshot = false;
    var justCreatedSnapshot = false;
    String? restoringPath;
    String? justRestoredPath;

    AppBottomSheet.show(
      context: context,
      title: 'Safety Restore Points',
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          final theme = Theme.of(ctx);
          final colorScheme = theme.colorScheme;
          final reduceMotion = AppLayout.shouldReduceMotion(ctx);

          return FutureBuilder<List<DatabaseSnapshotInfo>>(
            future: snapshotsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppLayout.spaceXL),
                    child: ExpressiveShapeMorphIndicator(size: 36),
                  ),
                );
              }

              final snapshots = snapshot.data ?? [];

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Restore Points (${snapshots.length})',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppLayout.spaceS),
                      FilledButton.tonalIcon(
                        icon: isCreatingSnapshot
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: ExpressiveShapeMorphIndicator(
                                  size: 16,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              )
                            : Icon(
                                justCreatedSnapshot
                                    ? Icons.check_circle_rounded
                                    : Icons.add_circle_outline_rounded,
                                size: 18,
                              ),
                        label: Text(
                          isCreatingSnapshot
                              ? 'Saving...'
                              : justCreatedSnapshot
                                  ? 'Saved'
                                  : 'Save Point',
                        ),
                        onPressed: (isCreatingSnapshot || restoringPath != null)
                            ? null
                            : () async {
                                AppHaptics.selectionClick();
                                setSheetState(() => isCreatingSnapshot = true);
                                final created = await DatabaseHelper.instance.createManualSnapshot();
                                if (!ctx.mounted) return;
                                if (created != null) {
                                  AppHaptics.mediumImpact();
                                  setSheetState(() {
                                    isCreatingSnapshot = false;
                                    justCreatedSnapshot = true;
                                    snapshotsFuture = DatabaseHelper.instance.getAvailableSnapshots();
                                  });
                                  AppSnackBar.showSuccess(
                                    ctx,
                                    message: 'Safety restore point saved',
                                  );
                                  await Future.delayed(
                                    reduceMotion ? const Duration(milliseconds: 120) : AppLayout.animTrustBeat,
                                  );
                                  if (ctx.mounted) {
                                    setSheetState(() => justCreatedSnapshot = false);
                                  }
                                } else {
                                  setSheetState(() => isCreatingSnapshot = false);
                                  AppSnackBar.showError(
                                    ctx,
                                    message: 'Could not save restore point.',
                                  );
                                }
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppLayout.spaceM),
                  if (snapshots.isEmpty)
                    AppCard(
                      child: Padding(
                        padding: const EdgeInsets.all(AppLayout.spaceL),
                        child: Column(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              size: 40,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: AppLayout.spaceM),
                            Text(
                              'No Restore Points Yet',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: AppLayout.spaceS),
                            Text(
                              'Restore points are saved automatically before app updates and device syncs. You can also save one manually above.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...snapshots.map((snap) {
                      IconData snapIcon;
                      Color snapColor;
                      String typeTitle;

                      switch (snap.type) {
                        case 'pre-migration':
                          snapIcon = Icons.published_with_changes_rounded;
                          snapColor = colorScheme.primary;
                          typeTitle = 'Before App Update';
                          break;
                        case 'pre-sync':
                          snapIcon = Icons.sync_rounded;
                          snapColor = colorScheme.secondary;
                          typeTitle = 'Before Device Sync';
                          break;
                        default:
                          snapIcon = Icons.bookmark_added_rounded;
                          snapColor = colorScheme.tertiary;
                          typeTitle = 'Manual Save Point';
                          break;
                      }

                      final formattedTime = DateFormat('MMM d, y • h:mm a').format(snap.timestamp);
                      final sizeKb = (snap.sizeBytes / 1024).toStringAsFixed(1);
                      final isRestoringThis = restoringPath == snap.path;
                      final isRestoredThis = justRestoredPath == snap.path;

                      return AppCard(
                        margin: const EdgeInsets.only(bottom: AppLayout.spaceS),
                        child: Padding(
                          padding: const EdgeInsets.all(AppLayout.spaceM),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: snapColor.withValues(alpha: 0.15),
                                foregroundColor: snapColor,
                                child: Icon(snapIcon, size: 20),
                              ),
                              const SizedBox(width: AppLayout.spaceM),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      typeTitle,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$formattedTime • $sizeKb KB',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton(
                                onPressed: (restoringPath != null || isCreatingSnapshot)
                                    ? null
                                    : () async {
                                        AppHaptics.selectionClick();
                                        final confirmed = await AppDialog.show<bool>(
                                          context: ctx,
                                          builder: (dialogCtx) => AppDialog(
                                            title: 'Restore Save Point?',
                                            content: Text(
                                              'Restore your data to $formattedTime? A safety copy of your current data will be saved first.',
                                            ),
                                            confirmLabel: 'Restore',
                                            onConfirm: () => Navigator.of(dialogCtx).pop(true),
                                          ),
                                        );

                                        if (confirmed == true && ctx.mounted) {
                                          final noteProv = Provider.of<NoteProvider>(ctx, listen: false);
                                          final finProv = Provider.of<FinancialManagerProvider>(ctx, listen: false);
                                          final goalsProv = Provider.of<SavingsGoalProvider>(ctx, listen: false);
                                          final splitProv = Provider.of<SplitBillProvider>(ctx, listen: false);
                                          final periodProv = Provider.of<PeriodTrackerProvider>(ctx, listen: false);
                                          final navigator = Navigator.of(ctx);
                                          final messenger = ScaffoldMessenger.of(ctx);
                                          final successBar = AppSnackBar.build(
                                            ctx,
                                            message: 'Data restored from save point',
                                            type: SnackBarType.success,
                                          );
                                          final errorBar = AppSnackBar.build(
                                            ctx,
                                            message: 'Could not restore save point. Your current data is safe.',
                                            type: SnackBarType.error,
                                          );

                                          setSheetState(() => restoringPath = snap.path);
                                          final restored = await DatabaseHelper.instance.restoreSnapshot(snap.path);
                                          if (restored) {
                                            try {
                                              await noteProv.refreshNotes();
                                              await finProv.refresh();
                                              await goalsProv.loadGoals();
                                              await splitProv.loadSplitBills();
                                              await periodProv.loadData();
                                            } catch (_) {}
                                            if (ctx.mounted) {
                                              AppHaptics.mediumImpact();
                                              setSheetState(() {
                                                restoringPath = null;
                                                justRestoredPath = snap.path;
                                              });
                                              await Future.delayed(
                                                reduceMotion
                                                    ? const Duration(milliseconds: 120)
                                                    : AppLayout.animTrustBeat,
                                              );
                                            }
                                            if (navigator.canPop()) navigator.pop();
                                            messenger.showSnackBar(successBar);
                                          } else {
                                            if (ctx.mounted) {
                                              setSheetState(() => restoringPath = null);
                                            }
                                            messenger.showSnackBar(errorBar);
                                          }
                                        }
                                      },
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  minimumSize: const Size(72, 40),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                child: isRestoringThis
                                    ? ExpressiveShapeMorphIndicator(
                                        size: 16,
                                        color: colorScheme.primary,
                                      )
                                    : isRestoredThis
                                        ? Icon(Icons.check_circle_rounded, size: 18, color: colorScheme.primary)
                                        : const Text('Restore'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                      const SizedBox(height: AppLayout.spaceM),
                    ],
                  ),
                );
            },
          );
        },
      ),
    );
  }

  static void showAccountNamingAndRoutingSheet(BuildContext context, SettingsProvider settings) {
    final acc1Controller = TextEditingController(text: settings.account1Name);
    final acc2Controller = TextEditingController(text: settings.account2Name);
    final routingMap = Map<String, String>.from(settings.categoryAccountRouting);

    void saveAndClose(BuildContext ctx) async {
      AppHaptics.mediumImpact();
      await settings.setAccount1Name(acc1Controller.text.trim());
      await settings.setAccount2Name(acc2Controller.text.trim());
      for (final cat in TransactionCategory.allNames) {
        await settings.setCategoryAccountRouting(cat, routingMap[cat]);
      }
      if (context.mounted) {
        Navigator.pop(ctx);
        AppSnackBar.showSuccess(
          context,
          message: 'Account settings and category routing saved.',
        );
      }
    }

    AppBottomSheet.show(
      context: context,
      title: 'Account Names & Routing',
      child: StatefulBuilder(
        builder: (ctx, setModalState) {
          final cs = Theme.of(ctx).colorScheme;
          final tt = Theme.of(ctx).textTheme;

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(
              bottom: AppBottomSheet.keyboardInsetOf(ctx) + AppLayout.spaceM,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Customize presentation names for your dual accounts and assign default target accounts for categories.',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: AppLayout.spaceL),

                // Account 1 Name
                Text('Account 1 (Daily Operating)', style: tt.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(
                  controller: acc1Controller,
                  onChanged: (_) => setModalState(() {}),
                  decoration: InputDecoration(
                    hintText: 'e.g. Daily, Commercial Bank, Cash Wallet',
                    prefixIcon: const Icon(Icons.credit_card_outlined),
                    filled: true,
                    fillColor: cs.surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: AppLayout.spaceM),

                // Account 2 Name
                Text('Account 2 (Savings Vault)', style: tt.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(
                  controller: acc2Controller,
                  onChanged: (_) => setModalState(() {}),
                  decoration: InputDecoration(
                    hintText: 'e.g. Savings, HNB Vault, Emergency Fund',
                    prefixIcon: const Icon(Icons.account_balance_outlined),
                    filled: true,
                    fillColor: cs.surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: AppLayout.spaceL),

                // Category Default Routing
                Text('Category Default Routing', style: tt.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                  'Transactions with these categories will default to the selected account.',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: AppLayout.spaceS),
                ...TransactionCategory.allNames.map((cat) {
                  final currentAccount = routingMap[cat];
                  final catIcon = TransactionCategory.iconFor(cat);
                  final catColor = TransactionCategory.adaptiveColor(ctx, cat);

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 400 ||
                            MediaQuery.textScalerOf(context).scale(1.0) > 1.1;
                        final segmented = SegmentedButton<String?>(
                          showSelectedIcon: false,
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          segments: [
                            const ButtonSegment<String?>(
                              value: null,
                              label: Text('Auto', maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            ButtonSegment<String?>(
                              value: 'daily',
                              label: Text(
                                acc1Controller.text.trim().isNotEmpty ? acc1Controller.text.trim() : 'Daily',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ButtonSegment<String?>(
                              value: 'savings',
                              label: Text(
                                acc2Controller.text.trim().isNotEmpty ? acc2Controller.text.trim() : 'Savings',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          selected: {currentAccount},
                          onSelectionChanged: (selected) {
                            AppHaptics.selectionClick();
                            setModalState(() {
                              final sel = selected.first;
                              if (sel == null) {
                                routingMap.remove(cat);
                              } else {
                                routingMap[cat] = sel;
                              }
                            });
                          },
                        );

                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(catIcon, size: 18, color: catColor),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(cat, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              segmented,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Icon(catIcon, size: 18, color: catColor),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(cat, style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
                            ),
                            const SizedBox(width: 8),
                            segmented,
                          ],
                        );
                      },
                    ),
                  );
                }),
                const SizedBox(height: AppLayout.spaceXL),

                FilledButton(
                  onPressed: () => saveAndClose(ctx),
                  child: const Text('Save Settings'),
                ),
                const SizedBox(height: AppLayout.spaceM),
              ],
            ),
          );
        },
      ),
    ).whenComplete(() {
      acc1Controller.dispose();
      acc2Controller.dispose();
    });
  }

  static String getThemeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System Default';
    }
  }

  static String getLanguageDisplayName(String code) {
    switch (code) {
      case 'ru':
        return 'Русский (Russian)';
      case 'ta':
        return 'தமிழ் (Tamil)';
      case 'zh':
        return '中文 (Chinese)';
      case 'pt':
        return 'Português (Portuguese)';
      case 'es':
        return 'Español (Spanish)';
      case 'fr':
        return 'Français (French)';
      case 'de':
        return 'Deutsch (German)';
      case 'en':
        return 'English';
      case 'system':
      default:
        return 'System Default';
    }
  }

  static String getLanguageBadge(String code) {
    switch (code) {
      case 'ru':
        return 'RU';
      case 'ta':
        return 'தமிழ்';
      case 'zh':
        return '中文';
      case 'pt':
        return 'PT';
      case 'es':
        return 'ES';
      case 'fr':
        return 'FR';
      case 'de':
        return 'DE';
      case 'en':
        return 'EN';
      case 'system':
      default:
        return 'Auto';
    }
  }

  static String getTimeoutLabel(BuildContext context, int seconds) {
    final l10n = AppLocalizations.of(context);
    if (seconds == 0) return l10n?.timeoutImmediately ?? 'Immediately';
    if (seconds < 60) return l10n?.timeoutSeconds(seconds) ?? '$seconds Seconds';
    final minutes = seconds ~/ 60;
    return l10n?.timeoutMinutes(minutes) ?? '$minutes Minute${minutes > 1 ? 's' : ''}';
  }

  static String getFrequencyLabel(String freq) {
    if (freq == 'weekly') return 'Weekly';
    if (freq == 'monthly') return 'Monthly';
    return 'Daily';
  }

  static String formatLastBackupTime(BuildContext context, dynamic time) {
    final dt = time is DateTime ? time : (time is String ? DateTime.tryParse(time) : null);
    if (dt == null) return time?.toString() ?? '';
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return l10n?.timeJustNow ?? 'Just now';
    if (diff.inHours < 1) return l10n?.timeMinutesAgo(diff.inMinutes) ?? '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return l10n?.timeHoursAgo(diff.inHours) ?? '${diff.inHours}h ago';
    // Older than a day: absolute, locale-aware date instead of a hand-built d/m/y.
    return DateFormat.yMMMd(locale).format(dt);
  }

  static Future<void> launchExternalUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static void showPinWidgetSheet(BuildContext context, [String? initialWidgetType]) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    bool showFinances = true;
    try {
      showFinances =
          Provider.of<SettingsProvider>(context, listen: false).showFinancialManager;
    } catch (_) {
      // Fallback when rendered outside SettingsProvider in isolated tests
    }

    final widgets = [
      (
        type: 'todo',
        name: l10n?.pinWidgetTasksTitle ?? 'Tasks & Notes',
        desc: l10n?.pinWidgetTasksDesc ??
            'Interactive checklist with 1-tap completion, list picker, and quick task capture.',
        icon: Icons.checklist_rtl_rounded,
        color: colorScheme.primary,
        gridSize: '4x1 • 2x2 • 4x3',
      ),
      if (showFinances)
        (
          type: 'finance',
          name: l10n?.pinWidgetFinancesTitle ?? 'Finances',
          desc: l10n?.pinWidgetFinancesDesc ??
              'Daily and monthly cash flow, dual account balances, and spending pace sparkline.',
          icon: Icons.account_balance_wallet_outlined,
          color: colorScheme.secondary,
          gridSize: '4x1 • 2x2 • 4x2',
        ),
    ];

    AppBottomSheet.show(
      context: context,
      title: l10n?.pinToHomeScreen ?? 'Pin to Home Screen',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n?.pinToHomeScreenSubtitle ??
                  'Add adaptive home screen widgets directly to your launcher with 1-tap pinning.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppLayout.spaceM),
            ...widgets.map((w) {
              final isHighlight = initialWidgetType == w.type;
              return AppCard(
                margin: const EdgeInsets.only(bottom: AppLayout.spaceS),
                backgroundColor: isHighlight ? w.color.withValues(alpha: 0.08) : null,
                child: Padding(
                  padding: const EdgeInsets.all(AppLayout.spaceM),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: w.color.withValues(alpha: 0.15),
                        foregroundColor: w.color,
                        child: Icon(w.icon, size: 22),
                      ),
                      const SizedBox(width: AppLayout.spaceM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    w.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(AppLayout.radiusS),
                                  ),
                                  child: Text(
                                    w.gridSize,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              w.desc,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppLayout.spaceS),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.standard,
                          minimumSize: const Size(64, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        onPressed: () async {
                          AppHaptics.mediumImpact();
                          final pinned = await WidgetHelper.requestPinWidget(w.type);
                          if (context.mounted) {
                            final messenger = ScaffoldMessenger.of(context);
                            final bar = AppSnackBar.build(
                              context,
                              message: pinned
                                  ? (l10n?.pinWidgetSent ??
                                      'Pin request sent to your launcher')
                                  : (l10n?.pinWidgetUnsupported ??
                                      'Launcher pinning not supported. Add from your home screen widget menu.'),
                              type: pinned ? SnackBarType.success : SnackBarType.info,
                            );
                            Navigator.pop(context);
                            messenger.showSnackBar(bar);
                          }
                        },
                        child: Text(l10n?.pinAction ?? 'Pin'),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: AppLayout.spaceM),
          ],
        ),
      ),
    );
  }
}
