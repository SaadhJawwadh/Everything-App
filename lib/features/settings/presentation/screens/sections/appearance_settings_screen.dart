import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../core/services/app_haptics.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/ui/app_card.dart';
import '../../../../../core/ui/app_snack_bar.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../utils/widget_helper.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../settings_dialogs.dart';

class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  Future<void> _requestPinWidget(BuildContext context, String widgetType) async {
    AppHaptics.mediumImpact();
    final l10n = AppLocalizations.of(context);
    final pinned = await WidgetHelper.requestPinWidget(widgetType);
    if (!context.mounted) return;
    AppSnackBar.showInfo(
      context,
      message: pinned
          ? (l10n?.pinWidgetSent ?? 'Pin request sent to your launcher')
          : (l10n?.pinWidgetUnsupported ??
              'Launcher pinning not supported. Add from your home screen widget menu.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.appearance ?? 'Appearance & UI',
                showBackButton: true,
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppLayout.spaceXL,
                  AppLayout.spaceL,
                  AppLayout.spaceXL,
                  AppLayout.bottomScrollClearance(context),
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Live surface & accent preview (strictly avoids duplicate 'Light'/'Dark' strings)
                    AppCard.tonal(
                      color: colorScheme.primaryContainer.withValues(alpha: theme.brightness == Brightness.dark ? 0.24 : 0.48),
                      borderColor: colorScheme.primary.withValues(alpha: 0.30),
                      padding: const EdgeInsets.all(AppLayout.spaceM),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              borderRadius: BorderRadius.circular(AppLayout.radiusM),
                            ),
                            child: Icon(Icons.auto_awesome_rounded, color: colorScheme.onPrimary, size: 20),
                          ),
                          const SizedBox(width: AppLayout.spaceM),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n?.liveWorkspacePreview ?? 'Live Workspace Preview',
                                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${settings.useDynamicColor ? 'Dynamic Material You' : 'Standard Palette'}${settings.oledDarkMode ? ' · OLED' : ''}',
                                  style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                            ),
                            child: Text(
                              '${settings.textSize.toInt()}sp',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppLayout.spaceL),
                    SettingsSection(
                      title: l10n?.themeAndColorSystem ?? 'Theme & Color System',
                      icon: Icons.palette_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsSegmentedTile<ThemeMode>(
                          icon: Icons.brightness_medium_rounded,
                          title: l10n?.appThemeMode ?? l10n?.theme ?? 'App Theme Mode',
                          subtitle: SettingsDialogs.getThemeLabel(settings.themeMode),
                          segments: [
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: const Icon(Icons.brightness_auto_rounded, size: 16),
                              label: Text(
                                () {
                                  final raw = l10n?.themeSystem ?? 'Auto';
                                  return raw.toLowerCase() == 'system default' ? 'Auto' : raw;
                                }(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: const Icon(Icons.light_mode_rounded, size: 16),
                              label: Text(
                                l10n?.themeLight ?? 'Light',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: const Icon(Icons.dark_mode_rounded, size: 16),
                              label: Text(
                                l10n?.themeDark ?? 'Dark',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          selectedValue: settings.themeMode,
                          onSelectionChanged: settings.setThemeMode,
                        ),
                        if (defaultTargetPlatform != TargetPlatform.iOS)
                          SettingsSwitchTile(
                            icon: Icons.color_lens_outlined,
                            iconColor: colorScheme.secondary,
                            title: l10n?.dynamicWallpaperTheme ?? 'Dynamic Wallpaper Theme',
                            subtitle: l10n?.dynamicWallpaperSubtitle ?? 'Match app colors with device wallpaper (Android 12+)',
                            value: settings.useDynamicColor,
                            onChanged: settings.setUseDynamicColor,
                          ),
                        SettingsSwitchTile(
                          icon: Icons.dark_mode_outlined,
                          iconColor: colorScheme.primary,
                          title: 'OLED Pitch-Black Dark Mode',
                          subtitle: 'Use true #000000 surface background in dark theme',
                          value: settings.oledDarkMode,
                          onChanged: settings.setOledDarkMode,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceL),
                    SettingsSection(
                      title: l10n?.interactionAndAccessibility ?? 'Interaction & Accessibility',
                      icon: Icons.touch_app_outlined,
                      accentColor: colorScheme.tertiary,
                      children: [
                        SettingsSwitchTile(
                          icon: Icons.vibration_rounded,
                          iconColor: colorScheme.tertiary,
                          title: l10n?.tactileHaptics ?? 'Tactile Haptics',
                          subtitle: l10n?.tactileHapticsSubtitle ?? 'Restrained physical feedback for sliders, long-press, and actions',
                          value: settings.enableHaptics,
                          onChanged: settings.setEnableHaptics,
                        ),
                        SettingsSegmentedTile<double>(
                          icon: Icons.text_fields,
                          title: l10n?.textScale ?? 'Text Scale',
                          subtitle: l10n?.textScaleSubtitle ?? 'Global font sizing',
                          segments: [
                            ButtonSegment(value: 14.0, label: Text(l10n?.textScaleSmall ?? 'Small')),
                            ButtonSegment(value: 16.0, label: Text(l10n?.textScaleMedium ?? 'Medium')),
                            ButtonSegment(value: 20.0, label: Text(l10n?.textScaleLarge ?? 'Large')),
                          ],
                          selectedValue: settings.textSize,
                          onSelectionChanged: settings.setTextSize,
                        ),
                        SettingsTile(
                          icon: Icons.translate_rounded,
                          iconColor: colorScheme.primary,
                          title: l10n?.appLanguage ?? l10n?.language ?? 'Language',
                          subtitle: SettingsDialogs.getLanguageDisplayName(settings.selectedLanguageCode),
                          valueBadge: SettingsDialogs.getLanguageBadge(settings.selectedLanguageCode),
                          showArrow: true,
                          onTap: () => SettingsDialogs.showLanguagePicker(context, settings),
                        ),
                      ],
                    ),
                    if (!kIsWeb && Platform.isAndroid) ...[
                      const SizedBox(height: AppLayout.spaceL),
                      SettingsSection(
                        title: 'Home Screen Widgets',
                        icon: Icons.widgets_outlined,
                        accentColor: colorScheme.secondary,
                        children: [
                          SettingsTile(
                            icon: Icons.checklist_rtl_rounded,
                            iconColor: colorScheme.primary,
                            title: 'Tasks & Notes Widget',
                            subtitle: 'Interactive checklist with 1-tap completion, list selector, and quick capture',
                            trailing: FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              onPressed: () => _requestPinWidget(context, 'todo'),
                              child: Text(l10n?.pinAction ?? 'Pin'),
                            ),
                            onTap: () => _requestPinWidget(context, 'todo'),
                          ),
                          if (settings.showFinancialManager)
                            SettingsTile(
                              icon: Icons.account_balance_wallet_outlined,
                              iconColor: colorScheme.secondary,
                              title: 'Finances Widget',
                              subtitle: 'Daily and monthly cash flow, dual accounts, and spending pace sparkline',
                              trailing: FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                onPressed: () => _requestPinWidget(context, 'finance'),
                                child: Text(l10n?.pinAction ?? 'Pin'),
                              ),
                              onTap: () => _requestPinWidget(context, 'finance'),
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
}
