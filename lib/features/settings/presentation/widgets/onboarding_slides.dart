import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';

import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/edge_fade_mask.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../utils/app_constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../widgets/bouncing_widget.dart';
import '../../../notes/presentation/widgets/note_migration_sheet.dart';
import '../../../finances/presentation/screens/sms_rules_screen.dart';
import '../../../finances/providers/financial_manager_provider.dart';
import '../../../finances/providers/savings_goal_provider.dart';
import '../../../finances/providers/split_bill_provider.dart';
import '../../../health/providers/period_tracker_provider.dart';
import '../../../sync/presentation/widgets/qr_scanner_dialog.dart';
import '../../../sync/providers/p2p_sync_provider.dart';
import '../../providers/settings_provider.dart';
import '../../../../core/routes/app_router.dart';
import 'onboarding_feature_slides.dart';
export 'onboarding_feature_slides.dart' show OnboardingAiSlide, OnboardingTipsSlide;

/// Page 1: Welcome & Vision slide for [OnboardingScreen].
class OnboardingWelcomeSlide extends StatelessWidget {
  final ThemeData theme;
  final VoidCallback onNextPage;
  final VoidCallback onFinishOnboarding;

  const OnboardingWelcomeSlide({
    super.key,
    required this.theme,
    required this.onNextPage,
    required this.onFinishOnboarding,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceXL),
      child: Column(
        children: [
          const SizedBox(height: AppLayout.spaceL),
          // App Brand Mark
          ClipRRect(
            borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
            child: Image.asset(
              'assets/app_icon.png',
              width: 96,
              height: 96,
              cacheWidth: 256,
              semanticLabel: 'Everything App icon',
            ),
          ),
          const SizedBox(height: AppLayout.spaceXXL),
          Text(
            l10n?.onboardingWelcomeHeadline ?? 'Your private workspace, always offline.',
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: -0.6,
              height: 1.08,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppLayout.spaceM),
          Text(
            'Notes, finances, and health tracking stored on your device with zero cloud accounts.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppLayout.spaceM),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              Chip(
                avatar: Icon(Icons.cloud_off_rounded, size: 16, color: theme.colorScheme.primary),
                label: Text(l10n?.onboardingTrustOffline ?? 'Zero Cloud'),
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                avatar: Icon(Icons.enhanced_encryption_outlined, size: 16, color: theme.colorScheme.primary),
                label: Text(l10n?.onboardingTrustEncrypted ?? 'AES-256 Encrypted'),
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
              Chip(
                avatar: Icon(Icons.wifi_tethering_rounded, size: 16, color: theme.colorScheme.primary),
                label: Text(l10n?.onboardingTrustP2p ?? 'Local Wi-Fi P2P'),
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: AppLayout.spaceXL),
          // Device Setup Mode Selection
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'How would you like to set up this device?',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: AppLayout.spaceS),
          BouncingWidget(
            onTap: onNextPage,
            child: AppCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppLayout.spaceS),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.phone_android_rounded, color: theme.colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(width: AppLayout.spaceM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n?.onboardingSetupFresh ?? 'Primary Device (New Notebook)',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text('Set up as main device. Create notes here to sync to other devices.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 16, color: theme.colorScheme.primary),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppLayout.spaceS),
          BouncingWidget(
            onTap: () async {
              final scanned = await AppRouter.push<String>(context, const QrScannerScreen());
              if (scanned != null && scanned.isNotEmpty && context.mounted) {
                BuildContext? progressCtx;
                var pairingCancelled = false;
                try {
                  final map = json.decode(scanned) as Map<String, dynamic>;
                  final pairCode = map['code']?.toString() ?? scanned;
                  final ip = map['ip']?.toString();
                  if (ip == null || ip.isEmpty) {
                    throw const FormatException('Missing device IP address in QR code');
                  }
                  final syncProvider = Provider.of<P2pSyncProvider>(context, listen: false);
                  final noteProvider = Provider.of<NoteProvider>(context, listen: false);
                  final finProvider = Provider.of<FinancialManagerProvider>(context, listen: false);
                  final splitProvider = Provider.of<SplitBillProvider>(context, listen: false);
                  final goalsProvider = Provider.of<SavingsGoalProvider>(context, listen: false);
                  final periodProvider = Provider.of<PeriodTrackerProvider>(context, listen: false);

                  unawaited(
                    AppDialog.show<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (dCtx) {
                        progressCtx = dCtx;
                        return AppDialog(
                          title: 'Pairing Device',
                          content: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ExpressiveShapeMorphIndicator(size: 40),
                              SizedBox(height: AppLayout.spaceM),
                              Text('Connecting & syncing with your primary device...'),
                            ],
                          ),
                          confirmLabel: 'Cancel',
                          onConfirm: () {
                            pairingCancelled = true;
                            Navigator.of(dCtx).pop();
                          },
                        );
                      },
                    ),
                  );

                  await syncProvider
                      .pairNewDevice(
                        deviceName: map['name']?.toString() ?? 'Primary Phone',
                        pairCode: pairCode,
                        targetIp: ip,
                        targetPort: map['port'] is int
                            ? map['port'] as int
                            : int.tryParse('${map['port']}') ?? 8765,
                        remoteDeviceId: map['deviceId']?.toString(),
                        role: 'SECONDARY',
                      )
                      .timeout(const Duration(seconds: 25));
                  if (pairingCancelled) return;
                  await syncProvider
                      .syncBiDirectional(
                        onCompleted: () {
                          noteProvider.refreshNotes();
                          finProvider.refresh();
                          splitProvider.loadSplitBills();
                          goalsProvider.loadGoals();
                          periodProvider.loadData();
                        },
                      )
                      .timeout(const Duration(seconds: 25));
                  if (pairingCancelled) return;
                  if (progressCtx != null && progressCtx!.mounted) {
                    Navigator.of(progressCtx!).pop();
                  }
                  if (context.mounted) {
                    onFinishOnboarding();
                  }
                } on TimeoutException {
                  if (progressCtx != null && progressCtx!.mounted) {
                    Navigator.of(progressCtx!).pop();
                  }
                  if (!pairingCancelled && context.mounted) {
                    unawaited(
                      AppDialog.show(
                        context: context,
                        builder: (dCtx) => AppDialog(
                          title: 'Connection Timed Out',
                          content: const Text(
                            'Your primary device did not respond in time. Check that both devices are on the same Wi-Fi network and try scanning again.',
                          ),
                          confirmLabel: 'OK',
                          onConfirm: () => Navigator.of(dCtx).pop(),
                        ),
                      ),
                    );
                  }
                } catch (e) {
                  if (progressCtx != null && progressCtx!.mounted) {
                    Navigator.of(progressCtx!).pop();
                  }
                  if (!pairingCancelled && context.mounted) {
                    unawaited(
                      AppDialog.show(
                        context: context,
                        builder: (dCtx) => AppDialog(
                          title: 'Pairing Failed',
                          content: Text(
                            'Could not pair with the primary device. Make sure both devices are on the same Wi-Fi and try again.\n\nDetails: $e',
                          ),
                          confirmLabel: 'OK',
                          onConfirm: () => Navigator.of(dCtx).pop(),
                        ),
                      ),
                    );
                  }
                }
              }
            },
            child: AppCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppLayout.spaceS),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.qr_code_scanner_rounded, color: theme.colorScheme.onSecondaryContainer),
                  ),
                  const SizedBox(width: AppLayout.spaceM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n?.onboardingSetupPair ?? 'Pair & Import from Primary Device',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text('Scan Primary device QR code to pull notes, ledgers, and settings instantly.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  Icon(Icons.qr_code_scanner_rounded, size: 20, color: theme.colorScheme.primary),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppLayout.spaceS),
          BouncingWidget(
            onTap: () => NoteMigrationSheet.show(context),
            child: AppCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppLayout.spaceS),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.import_contacts_rounded, color: theme.colorScheme.onTertiaryContainer),
                  ),
                  const SizedBox(width: AppLayout.spaceM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n?.onboardingSetupMigrate ?? 'Migrate from Google Keep or Markdown',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text('Import Takeout ZIPs directly with pre-selected link, clean headings & undo.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 16, color: theme.colorScheme.primary),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppLayout.spaceXL),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.shield_outlined,
            title: '100% Private & Offline',
            desc: 'Your data is encrypted locally using SQLCipher. Zero cloud lock-in.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.edit_note_rounded,
            title: 'Rich WYSIWYG Notes & Story Studio',
            desc: 'Format text with bold, italic, code blocks, checklists, and export high-res social Story Cards.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.grid_view_rounded,
            title: 'Modular Ecosystem',
            desc: 'Enable or disable finance tracking and health features according to your workflow.',
          ),
        ],
      ),
    );
  }
}

/// Page 2: Personalization & Theme slide for [OnboardingScreen].
class OnboardingPersonalizationSlide extends StatelessWidget {
  final ThemeData theme;

  const OnboardingPersonalizationSlide({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceXL),
          child: Column(
            children: [
              const SizedBox(height: AppLayout.spaceM),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.palette_outlined,
                  color: theme.colorScheme.onPrimaryContainer,
                  size: 30,
                ),
              ),
              const SizedBox(height: AppLayout.spaceL),
              Text(
                l10n?.onboardingPersonalizeTitle ?? 'Personalize Your Look',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppLayout.spaceXS),
              Text(
                'Select your preferred appearance mode. Changes apply immediately in real-time.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppLayout.spaceM),

              // Compact Live Preview Card
              AppCard.tonal(
                color: theme.colorScheme.primaryContainer.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.24 : 0.48,
                ),
                borderColor: theme.colorScheme.primary.withValues(alpha: 0.30),
                padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary, size: 18),
                    const SizedBox(width: AppLayout.spaceS),
                    Expanded(
                      child: Text(
                        l10n?.onboardingLivePreviewTitle ?? 'Live Workspace Preview',
                        style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      '${settings.currencySymbol} · ${settings.useDynamicColor ? 'Dynamic' : 'Classic'}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppLayout.spaceM),

              // Theme Mode Options
              AppCard(
                padding: AppLayout.paddingAllM,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'App Theme Mode',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppLayout.spaceM),
                    Row(
                      children: [
                        buildThemeOptionTile(
                          theme,
                          title: 'System',
                          icon: Icons.brightness_auto_rounded,
                          isSelected: settings.themeMode == ThemeMode.system,
                          onTap: () => settings.setThemeMode(ThemeMode.system),
                        ),
                        const SizedBox(width: AppLayout.spaceS),
                        buildThemeOptionTile(
                          theme,
                          title: 'Light',
                          icon: Icons.light_mode_rounded,
                          isSelected: settings.themeMode == ThemeMode.light,
                          onTap: () => settings.setThemeMode(ThemeMode.light),
                        ),
                        const SizedBox(width: AppLayout.spaceS),
                        buildThemeOptionTile(
                          theme,
                          title: 'Dark',
                          icon: Icons.dark_mode_rounded,
                          isSelected: settings.themeMode == ThemeMode.dark,
                          onTap: () => settings.setThemeMode(ThemeMode.dark),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppLayout.spaceS),

              // Dynamic Color & Haptics Grouped Card
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceL,
                  vertical: AppLayout.spaceXS,
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.color_lens_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      title: Text(
                        'Material You Dynamic Colors',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Extract colors dynamically from your device wallpaper (Android 12+).',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.useDynamicColor,
                      onChanged: (val) {
                        AppHaptics.selectionClick();
                        settings.setUseDynamicColor(val);
                      },
                    ),
                    Divider(
                      height: 1,
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.vibration_rounded,
                        color: theme.colorScheme.secondary,
                      ),
                      title: Text(
                        'Tactile Haptics',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Restrained physical micro-feedback for sliders, toggles, and actions.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.enableHaptics,
                      onChanged: (val) {
                        settings.setEnableHaptics(val);
                        if (val) {
                          AppHaptics.mediumImpact();
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppLayout.spaceS),

              // App Language Choice Card
              AppCard(
                padding: AppLayout.paddingAllL,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.language_rounded, color: theme.colorScheme.primary, size: 20),
                        const SizedBox(width: AppLayout.spaceM),
                        Expanded(
                          child: Text(
                            'App Language',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceXS),
                    Text(
                      'Choose your language. Updates immediately across all tabs and tools.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppLayout.spaceM),
                    EdgeFadeMask(
                      axis: EdgeFadeAxis.horizontalRight,
                      fadeStop: 0.90,
                      fadeColor: theme.colorScheme.surfaceContainerHigh,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsetsDirectional.only(end: AppLayout.spaceM),
                        child: Row(
                          children: [
                            buildLanguageChip(theme, 'System', 'system', settings),
                            buildLanguageChip(theme, 'English', 'en', settings),
                            buildLanguageChip(theme, 'தமிழ்', 'ta', settings),
                            buildLanguageChip(theme, 'Español', 'es', settings),
                            buildLanguageChip(theme, 'Português', 'pt', settings),
                            buildLanguageChip(theme, 'Deutsch', 'de', settings),
                            buildLanguageChip(theme, 'Français', 'fr', settings),
                            buildLanguageChip(theme, '中文', 'zh', settings),
                            buildLanguageChip(theme, 'Русский', 'ru', settings),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppLayout.spaceM),
                    Divider(
                      height: 1,
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
                    ),
                    const SizedBox(height: AppLayout.spaceM),
                    Row(
                      children: [
                        Icon(Icons.currency_exchange_rounded, color: theme.colorScheme.primary, size: 20),
                        const SizedBox(width: AppLayout.spaceM),
                        Expanded(
                          child: Text(
                            'Primary Currency (${settings.currencySymbol})',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceXS),
                    Text(
                      'Select your authentic currency symbol for ledgers, budgets, and split bills.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppLayout.spaceM),
                    EdgeFadeMask(
                      axis: EdgeFadeAxis.horizontalRight,
                      fadeStop: 0.90,
                      fadeColor: theme.colorScheme.surfaceContainerHigh,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsetsDirectional.only(end: AppLayout.spaceM),
                        child: Row(
                          children: AppConstants.curatedCurrencies
                              .map((c) => buildCurrencyChip(theme, c, settings))
                              .toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Page 3: Modular Powerups slide for [OnboardingScreen].
class OnboardingModulesSlide extends StatelessWidget {
  final ThemeData theme;

  const OnboardingModulesSlide({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceXL),
          child: Column(
            children: [
              const SizedBox(height: AppLayout.spaceL),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.extension_outlined,
                  color: theme.colorScheme.onSecondaryContainer,
                  size: 32,
                ),
              ),
              const SizedBox(height: AppLayout.spaceXL),
              Text(
                AppLocalizations.of(context)?.onboardingModulesTitle ?? 'Modular Powerups',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppLayout.spaceS),
              Text(
                'Activate specialized modules now or toggle them anytime in Settings.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppLayout.spaceXL),

              // Notes & Writing Experience Modular Options
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceL,
                  vertical: AppLayout.spaceS,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.edit_note_rounded,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: AppLayout.spaceM),
                        Expanded(
                          child: Text(
                            'Notes & Writing Experience',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceXS),
                    Text(
                      'Tailor your writing space. Keep it feature-packed or streamline for pure focus.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppLayout.spaceM),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.tag_rounded,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      title: Text(
                        'Tag Filter Bar',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Show quick tag filter carousel at the top of notes list.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.showTagFilterBar,
                      onChanged: (val) {
                        AppHaptics.selectionClick();
                        settings.setShowTagFilterBar(val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.edit_outlined,
                        color: theme.colorScheme.secondary,
                        size: 20,
                      ),
                      title: Text(
                        'Minimal Editor Mode',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Streamlined writing dock; secondary tools tucked in top menu.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.minimalEditorMode,
                      onChanged: (val) {
                        AppHaptics.selectionClick();
                        settings.setMinimalEditorMode(val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.calendar_view_week_rounded,
                        color: theme.colorScheme.tertiary,
                        size: 20,
                      ),
                      title: Text(
                        'Days of Clarity Strip',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Visualize 14-day mindfulness progression without stressful streak countdowns.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.showClarityMosaic,
                      onChanged: (val) {
                        AppHaptics.selectionClick();
                        settings.setShowClarityMosaic(val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.checklist_rtl_rounded,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      title: Text(
                        'Collapse Completed Checklists',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Move finished to-do items to a bottom section.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.moveCompletedChecklistsToBottom,
                      onChanged: (val) {
                        AppHaptics.selectionClick();
                        settings.setMoveCompletedChecklistsToBottom(val);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppLayout.spaceM),

              // Finance Module Toggle Card
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceL,
                  vertical: AppLayout.spaceS,
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    Icons.account_balance_wallet_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Financial Manager',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppLayout.spaceS),
                      if (settings.showFinancialManager)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Active',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    'Track expenses, dual bank accounts (Daily & Savings), interactive donut charts, budgets, and bank SMS auto-import.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  value: settings.showFinancialManager,
                  onChanged: (val) {
                    AppHaptics.selectionClick();
                    settings.setShowFinancialManager(val);
                  },
                ),
              ),
              if (settings.showFinancialManager) ...[
                const SizedBox(height: AppLayout.spaceS),
                AppCard(
                  margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceXS,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.sms_outlined,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                    title: Text(
                      'SMS Bank Import',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Automatically parse bank alerts into transactions.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    value: settings.enableSmsImport,
                    onChanged: (val) {
                      AppHaptics.selectionClick();
                      settings.setEnableSmsImport(val);
                    },
                  ),
                ),
                if (settings.enableSmsImport) ...[
                  const SizedBox(height: AppLayout.spaceS),
                  AppCard(
                    margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppLayout.spaceL,
                      vertical: AppLayout.spaceXS,
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.sync_rounded,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      title: Text(
                        'Auto SMS Background Sync',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Non-blocking background sync for bank debit/credit notifications.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      value: settings.dailySyncEnabled,
                      onChanged: (val) {
                        AppHaptics.selectionClick();
                        settings.setDailySyncEnabled(val);
                      },
                    ),
                  ),
                ],
                const SizedBox(height: AppLayout.spaceS),
                AppCard(
                  margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceXS,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.donut_large_outlined,
                      color: theme.colorScheme.tertiary,
                      size: 20,
                    ),
                    title: Text(
                      'Budgets & Visual Analytics',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Monthly category limits, 80%/100% budget alerts, and visual analytics.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    value: settings.enableBudgetsAndAnalytics,
                    onChanged: (val) {
                      AppHaptics.selectionClick();
                      settings.setEnableBudgetsAndAnalytics(val);
                    },
                  ),
                ),
                const SizedBox(height: AppLayout.spaceS),
                AppCard(
                  margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceXS,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.event_repeat_outlined,
                      color: theme.colorScheme.secondary,
                      size: 20,
                    ),
                    title: Text(
                      'Recurring Subscriptions',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Track repeating bills, periodic income, and 48h pre-due reminders.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    value: settings.enableRecurringRules,
                    onChanged: (val) {
                      AppHaptics.selectionClick();
                      settings.setEnableRecurringRules(val);
                    },
                  ),
                ),
                const SizedBox(height: AppLayout.spaceS),
                AppCard(
                  margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceXS,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.account_balance_wallet_outlined,
                      color: theme.colorScheme.secondary,
                      size: 20,
                    ),
                    title: Text(
                      'Savings Vault & Dual Accounts',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Separate daily cash flow from long-term savings.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    value: settings.enableSavingsVault,
                    onChanged: (val) {
                      AppHaptics.selectionClick();
                      settings.setEnableSavingsVault(val);
                    },
                  ),
                ),
                const SizedBox(height: AppLayout.spaceS),
                AppCard(
                  margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceXS,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.call_split_rounded,
                      color: theme.colorScheme.tertiary,
                      size: 20,
                    ),
                    title: Text(
                      'Split Bills & Shared Debts',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Split expenses, simplify group debts, scan receipts with OCR, and track settlements.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    value: settings.showSplitBills,
                    onChanged: (val) {
                      AppHaptics.selectionClick();
                      settings.setShowSplitBills(val);
                    },
                  ),
                ),
                const SizedBox(height: AppLayout.spaceS),
                AppCard(
                  margin: const EdgeInsetsDirectional.only(start: AppLayout.spaceL),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceS,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: AppLayout.spaceM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Custom Bank SMS Training',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Teach custom rules for unique bank SMS and OTP formats.',
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          AppHaptics.selectionClick();
                          AppRouter.push(context, const SmsRulesScreen());
                        },
                        child: const Text('Configure'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppLayout.spaceM),

              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceL, vertical: AppLayout.spaceS),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(Icons.water_drop_outlined, color: theme.colorScheme.tertiary),
                  title: Text('Period & Health Tracker', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                  subtitle: Text('Offline cycle logging, predictions, regularity analytics, and discreet alerts.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  value: settings.isPeriodTrackerEnabled,
                  onChanged: (val) {
                    AppHaptics.selectionClick();
                    settings.setIsPeriodTrackerEnabled(val);
                  },
                ),
              ),
              if (settings.isDeviceAiSupported) ...[
                const SizedBox(height: AppLayout.spaceM),
                // Consolidated Hardware-Aware On-Device AI Toggle (Invariant 3)
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceL, vertical: AppLayout.spaceS),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary),
                        title: Text(
                          AppLocalizations.of(context)?.onboardingAiSectionTitle ?? 'On-Device AI Assistant',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          settings.isGenAiSupported
                              ? 'Gemini Nano hardware acceleration detected on device.'
                              : 'On-device semantic categorization & smart tags ready (100% offline).',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                        value: settings.useOnDeviceAi,
                        onChanged: (val) {
                          AppHaptics.selectionClick();
                          settings.setUseOnDeviceAi(val);
                        },
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppLayout.spaceM),
            ],
          ),
        );
      },
    );
  }
}
