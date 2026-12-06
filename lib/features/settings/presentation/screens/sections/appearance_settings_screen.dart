import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../core/services/app_haptics.dart';
import '../../../../../core/theme/app_layout.dart';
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pinned
              ? (l10n?.pinWidgetSent ?? 'Pin request sent to your launcher')
              : (l10n?.pinWidgetUnsupported ??
                  'Launcher pinning not supported. Add from your home screen widget menu.'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceXL,
                  vertical: AppLayout.spaceL,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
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
                    const SizedBox(height: AppLayout.fabBottomPadding),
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
