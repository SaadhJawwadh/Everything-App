import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/routes/app_router.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../utils/app_constants.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../widgets/bouncing_widget.dart';
import '../../../../widgets/home/keyboard_shortcuts_dialog.dart';
import '../../../notes/presentation/widgets/note_migration_sheet.dart';
import '../../../sync/presentation/screens/p2p_sync_screen.dart';
import '../../providers/settings_provider.dart';

/// Page 4: On-Device AI & Smart Intelligence slide for [OnboardingScreen].
class OnboardingAiSlide extends StatelessWidget {
  final ThemeData theme;

  const OnboardingAiSlide({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        final isGenAi = settings.isGenAiSupported;
        final isEmbedding = settings.isEmbeddingSupported;
        final isSupported = isGenAi || isEmbedding;

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceXL),
          child: Column(
            children: [
              const SizedBox(height: AppLayout.spaceL),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: theme.colorScheme.onTertiaryContainer,
                  size: 32,
                ),
              ),
              const SizedBox(height: AppLayout.spaceXL),
              Text(
                'On-Device AI Assistant',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppLayout.spaceS),
              Text(
                'Private intelligence powered by on-device semantic models and Google AICore.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppLayout.spaceXL),

              // Hardware Status Badge Card
              AppCard(
                padding: AppLayout.paddingAllL,
                child: Row(
                  children: [
                    Icon(
                      isSupported ? Icons.memory_rounded : Icons.info_outline_rounded,
                      color: isSupported ? theme.colorScheme.primary : theme.colorScheme.outline,
                    ),
                    const SizedBox(width: AppLayout.spaceM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isGenAi
                                ? 'Hardware NPU Detected'
                                : (isEmbedding
                                    ? 'On-Device Semantic AI Ready'
                                    : 'Offline Rule-Based AI Engine'),
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: AppLayout.spaceXS),
                          Text(
                            isGenAi
                                ? 'Your device supports Gemini Nano hardware acceleration plus universal smart categorization.'
                                : (isEmbedding
                                    ? 'Smart expense categorization, note tag suggestions, and history learning run 100% offline on your device.'
                                    : 'Using high-speed local regular expression engines & heuristics.'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppLayout.spaceL),

              // AI Feature Toggle Card (strictly hardware-gated per Invariant 3)
              if (isSupported)
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceL,
                    vertical: AppLayout.spaceS,
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(
                      Icons.psychology_outlined,
                      color: theme.colorScheme.tertiary,
                    ),
                    title: Text(
                      'On-Device AI Assistance',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      isGenAi
                          ? 'Enables smart SMS auto-categorization, merchant history learning, note tag suggestions, and AI summaries.'
                          : 'Enables offline smart SMS categorization, merchant learning, and tag suggestions.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    value: settings.useOnDeviceAi,
                    onChanged: (val) {
                      AppHaptics.selectionClick();
                      settings.setUseOnDeviceAi(val);
                    },
                  ),
                ),
              const SizedBox(height: AppLayout.spaceM),
              AppCard.tonal(
                color: theme.colorScheme.secondaryContainer,
                padding: AppLayout.paddingAllL,
                child: Row(
                  children: [
                    Icon(
                      Icons.mic_none_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppLayout.spaceM),
                    Expanded(
                      child: Text(
                        'Optional Offline Voice Typing (TinyASR): Choose your languages, download packs on demand, and dictate with the Everything Voice keyboard or floating mic bubble.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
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

/// Page 5: Ready to Explore & Pro-Tips slide for [OnboardingScreen].
class OnboardingTipsSlide extends StatelessWidget {
  final ThemeData theme;

  const OnboardingTipsSlide({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceXL),
      child: Column(
        children: [
          const SizedBox(height: AppLayout.spaceL),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.tips_and_updates_rounded,
              color: theme.colorScheme.onPrimaryContainer,
              size: 32,
            ),
          ),
          const SizedBox(height: AppLayout.spaceXL),
          Text(
            l10n?.onboardingReadyTitle ?? 'Ready to Explore!',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppLayout.spaceS),
          Text(
            'Here are a few quick tips to get the most out of Everything App.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppLayout.spaceXL),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.bolt_rounded,
            title: 'Smart Action Cards in Search',
            desc: 'Type natural phrases like "spent 1200 on coffee", "todo buy milk", or "split 3000 dinner" in Universal Search to log expenses, tasks, or split bills in one tap.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.keyboard_command_key_rounded,
            title: 'Laptop & Tablet Keyboard Shortcuts',
            desc: 'Full hardware keyboard navigation (Ctrl/Cmd + F Search, Ctrl/Cmd + K Command Palette, Ctrl/Cmd + N Note, Ctrl/Cmd + T Expense, and Ctrl/Cmd + /).',
            actionLabel: 'View Keyboard Shortcuts →',
            onAction: () {
              KeyboardShortcutsDialog.show(context);
            },
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.checklist_rtl_rounded,
            title: 'Unified Checklists & Tasks View',
            desc: 'Open the Folder Picker at the top of Notes to view and manage all active checklists across every folder in one place.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.dashboard_customize_rounded,
            title: 'Interactive Settings Control Center',
            desc: 'Tap any top status badge in Settings to jump directly to Finances, Health Tracker, Gemini AI, Security, or Sync & Backups.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.animation_rounded,
            title: 'Material 3 Expressive Motion & Squircles',
            desc: 'Tactile spring physics, connected squircle morphing, and Google Sans Flex variable typography that react naturally to gesture momentum.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.widgets_rounded,
            title: 'Home Screen Widgets',
            desc: 'Tasks & Notes and Finances widgets with adaptive wallpaper colors, responsive resizing, and instant list switching.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.security_rounded,
            title: 'Resilient Storage & Safety Snapshots',
            desc: 'Encrypted SQLCipher local database with automated rolling pre-migration safety snapshots and graceful 1-tap recovery in Settings.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.calendar_view_week_rounded,
            title: 'Days of Clarity & Mindful Focus',
            desc: 'Build focus without anxiety. An ambient 14-day mosaic strip celebrates your daily consistency without streak shaming or broken-chain guilt.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.vibration_rounded,
            title: 'Restrained Tactile Haptics',
            desc: 'Satisfying mechanical micro-vibrations for sliders, chips, and actions synthesize the feel of physical tools. Turn off anytime in Settings.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.savings_outlined,
            title: 'Savings Pockets & Split Calculator',
            desc: 'Organize goal-oriented savings with daily pacing, or split shared expenses fairly with ML Kit offline receipt OCR scanning and automatic penny balancing.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.keyboard_voice_rounded,
            title: 'System-Wide Offline Voice Typing',
            desc: 'Download only the languages you need in Settings to dictate offline inside notes, expenses, or any other app via the Everything Voice keyboard and floating mic bubble.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.photo_library_outlined,
            title: 'Story Card Studio & Article Reader',
            desc: 'Turn quotes, notes, or checklists into high-res multi-slide carousels and share or save all slides at once.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.checklist_rounded,
            title: 'Interactive Checklists & Android Widgets',
            desc: 'Organize tasks with instant in-place strikethrough completion, clear progress metrics, and cycle notes directly from your home screen widget.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.sync_lock_rounded,
            title: 'P2P Device Sync & Backups',
            desc: 'Bi-directional P2P sync across Wi-Fi and E2EE Relay, plus encrypted background auto-backups and recovery key support.',
            actionLabel: l10n?.onboardingConfigureP2p ?? 'Configure P2P Sync →',
            onAction: () {
              AppRouter.push(context, const P2pSyncScreen());
            },
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.import_contacts_rounded,
            title: 'Google Keep & Markdown Import',
            desc: 'Direct 1-tap Google Takeout link with Keep pre-selected, smart clean headings, duplicate prevention, and undo rollback.',
            actionLabel: 'Import Notes Now →',
            onAction: () {
              NoteMigrationSheet.show(context);
            },
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.unfold_more_rounded,
            title: 'Precision Text Editing & Gestures',
            desc: 'Floating symmetrical formatting pill with single-tap character nudges, double-tap word jumps, and line-level navigation.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.lock_outline_rounded,
            title: 'App Lock & Resilient Security',
            desc: 'Protect the full app or individual Finances & Health tabs with biometrics, optional screenshot protection, and built-in recovery.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.gesture_rounded,
            title: 'Multi-Select Batch Actions',
            desc: 'Long press any note card to select multiple notes for tagging, archiving, or deleting in bulk.',
          ),
          const SizedBox(height: AppLayout.spaceM),
          buildOnboardingFeatureCard(
            theme,
            icon: Icons.navigation_outlined,
            title: 'Responsive Navigation',
            desc: 'Enabling modules reveals a bottom navigation bar on phones or a sleek side rail on larger screens.',
          ),
        ],
      ),
    );
  }
}

Widget buildOnboardingFeatureCard(
  ThemeData theme, {
  required IconData icon,
  required String title,
  required String desc,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  return AppCard(
    padding: AppLayout.paddingAllL,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(AppLayout.spaceS),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppLayout.radiusM),
          ),
          child: Icon(icon, color: theme.colorScheme.primary, size: 24),
        ),
        const SizedBox(width: AppLayout.spaceM),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppLayout.spaceXS),
              Text(
                desc,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppLayout.spaceS),
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    minimumSize: const Size(0, 48),
                    backgroundColor: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                    foregroundColor: theme.colorScheme.primary,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    actionLabel,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

Widget buildThemeOptionTile(
  ThemeData theme, {
  required String title,
  required IconData icon,
  required bool isSelected,
  required VoidCallback onTap,
}) {
  return Expanded(
    child: BouncingWidget(
      onTap: () {
        AppHaptics.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppLayout.spaceM,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppLayout.radiusM),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(height: AppLayout.spaceXS),
            Text(
              title,
              style: theme.textTheme.labelMedium?.copyWith(
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget buildLanguageChip(
  ThemeData theme,
  String label,
  String code,
  SettingsProvider settings,
) {
  final isSelected = settings.selectedLanguageCode == code;
  return Padding(
    padding: const EdgeInsetsDirectional.only(end: AppLayout.spaceS),
    child: FilterChip(
      selected: isSelected,
      showCheckmark: false,
      label: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurface,
        ),
      ),
      backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      selectedColor: theme.colorScheme.primaryContainer,
      shape: const StadiumBorder(),
      side: BorderSide(
        color: isSelected
            ? theme.colorScheme.primary
            : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        width: isSelected ? 1.5 : 1.0,
      ),
      onSelected: (_) {
        AppHaptics.selectionClick();
        settings.setSelectedLanguage(code);
      },
    ),
  );
}

Widget buildCurrencyChip(
  ThemeData theme,
  CurrencyInfo info,
  SettingsProvider settings,
) {
  final isSelected =
      settings.currency == info.code || settings.currency == info.symbol;
  return Padding(
    padding: const EdgeInsetsDirectional.only(end: AppLayout.spaceS),
    child: FilterChip(
      selected: isSelected,
      showCheckmark: false,
      label: Text(
        '${info.symbol} ${info.code}',
        style: theme.textTheme.labelMedium?.copyWith(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurface,
        ),
      ),
      backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      selectedColor: theme.colorScheme.primaryContainer,
      shape: const StadiumBorder(),
      side: BorderSide(
        color: isSelected
            ? theme.colorScheme.primary
            : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        width: isSelected ? 1.5 : 1.0,
      ),
      onSelected: (_) {
        AppHaptics.selectionClick();
        settings.setCurrency(info.code);
      },
    ),
  );
}
