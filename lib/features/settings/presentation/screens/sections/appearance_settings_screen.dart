import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/ui/app_card.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../settings_dialogs.dart';

class AppearanceSettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const AppearanceSettingsScreen({super.key, this.highlightSettingId});

  @override
  State<AppearanceSettingsScreen> createState() => _AppearanceSettingsScreenState();
}

class _AppearanceSettingsScreenState extends State<AppearanceSettingsScreen> {
  String? _activeHighlightId;
  Timer? _highlightTimer;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semanticColors = theme.extension<AppSemanticColors>();
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final successColor = semanticColors?.success ?? colorScheme.secondary;
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.appearance ?? 'Appearance & Language',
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
                    // Live mini workspace preview (strictly avoids duplicate literal 'Light'/'Dark' strings)
                    AppCard(
                      backgroundColor: Color.alphaBlend(
                        colorScheme.primaryContainer.withValues(alpha: isDark ? 0.21 : 0.52),
                        colorScheme.surface,
                      ),
                      border: BorderSide(
                        color: colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.45),
                        width: 1.2,
                      ),
                      borderRadius: settingsCardOuterRadius,
                      padding: const EdgeInsets.all(AppLayout.spaceL),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  borderRadius: BorderRadius.circular(AppLayout.radiusS + 2),
                                ),
                                child: Icon(
                                  Icons.auto_awesome_rounded,
                                  color: colorScheme.onPrimary,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: AppLayout.spaceM),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n?.liveWorkspacePreview ?? 'Live Workspace Preview',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${settings.useDynamicColor ? 'Wallpaper palette' : 'Classic palette'}'
                                      '${settings.oledDarkMode ? ' · OLED black' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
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
                          const SizedBox(height: AppLayout.spaceM),
                          // Miniature note card + balance chip previewing real-time font scale & surface contrast
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Container(
                                  padding: const EdgeInsets.all(AppLayout.spaceM),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                                    border: Border.all(
                                      color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.30 : 0.45),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Weekend Plan',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Buy coffee beans, review bills',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppLayout.spaceS),
                              Expanded(
                                flex: 2,
                                child: Container(
                                  padding: const EdgeInsets.all(AppLayout.spaceM),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                                    border: Border.all(
                                      color: successColor.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Balance',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: AlignmentDirectional.centerStart,
                                        child: Text(
                                          '${settings.currencySymbol} 1,240',
                                          style: theme.textTheme.titleSmall?.copyWith(
                                            color: successColor,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppLayout.spaceL),
                    SettingsSection(
                      title: l10n?.themeAndColorSystem ?? 'Theme & Colors',
                      icon: Icons.palette_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsSegmentedTile<ThemeMode>(
                          icon: Icons.brightness_medium_rounded,
                          title: l10n?.appThemeMode ?? l10n?.theme ?? 'App Theme',
                          subtitle: SettingsDialogs.getThemeLabel(settings.themeMode),
                          isHighlighted: _activeHighlightId == 'theme',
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
                            title: 'Wallpaper Colors',
                            subtitle: l10n?.dynamicWallpaperSubtitle ??
                                'Adapt app colors to match your wallpaper (Android 12+)',
                            isHighlighted: _activeHighlightId == 'dynamic_color',
                            value: settings.useDynamicColor,
                            onChanged: settings.setUseDynamicColor,
                          ),
                        SettingsSwitchTile(
                          icon: Icons.dark_mode_outlined,
                          iconColor: colorScheme.primary,
                          title: 'OLED Pitch-Black Mode',
                          subtitle: 'Pure black backgrounds to save power on OLED displays',
                          isHighlighted: _activeHighlightId == 'oled_dark_mode',
                          value: settings.oledDarkMode,
                          onChanged: settings.setOledDarkMode,
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: l10n?.interactionAndAccessibility ?? 'Reading, Touch & Language',
                      icon: Icons.touch_app_outlined,
                      accentColor: colorScheme.tertiary,
                      children: [
                        SettingsSegmentedTile<double>(
                          icon: Icons.text_fields_rounded,
                          iconColor: colorScheme.tertiary,
                          title: l10n?.textScale ?? 'Text Size',
                          subtitle: l10n?.textScaleSubtitle ?? 'Adjust interface and reading size',
                          isHighlighted: _activeHighlightId == 'text_size',
                          segments: [
                            ButtonSegment(value: 14.0, label: Text(l10n?.textScaleSmall ?? 'Small')),
                            ButtonSegment(value: 16.0, label: Text(l10n?.textScaleMedium ?? 'Medium')),
                            ButtonSegment(value: 20.0, label: Text(l10n?.textScaleLarge ?? 'Large')),
                          ],
                          selectedValue: settings.textSize,
                          onSelectionChanged: settings.setTextSize,
                        ),
                        SettingsSwitchTile(
                          icon: Icons.vibration_rounded,
                          iconColor: colorScheme.tertiary,
                          title: l10n?.tactileHaptics ?? 'Tactile Haptics',
                          subtitle: l10n?.tactileHapticsSubtitle ??
                              'Subtle vibration feedback on taps, sliders, and gestures',
                          isHighlighted: _activeHighlightId == 'haptics',
                          value: settings.enableHaptics,
                          onChanged: settings.setEnableHaptics,
                        ),
                        SettingsTile(
                          icon: Icons.translate_rounded,
                          iconColor: colorScheme.primary,
                          title: l10n?.appLanguage ?? l10n?.language ?? 'Language',
                          subtitle: SettingsDialogs.getLanguageDisplayName(settings.selectedLanguageCode),
                          valueBadge: SettingsDialogs.getLanguageBadge(settings.selectedLanguageCode),
                          isHighlighted: _activeHighlightId == 'language',
                          showArrow: true,
                          onTap: () => SettingsDialogs.showLanguagePicker(context, settings),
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
}
