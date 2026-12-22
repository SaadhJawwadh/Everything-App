import 'package:flutter/material.dart';
import '../core/services/app_haptics.dart';
import '../core/theme/app_layout.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/app_card.dart';
import '../core/ui/app_chip.dart';
import '../core/ui/edge_fade_mask.dart';
import '../l10n/app_localizations.dart';
import 'bouncing_widget.dart';

/// Shared M3 Expressive surface and geometry tokens for all Settings hubs and sub-screens.
const double settingsCardOuterRadius = AppLayout.radiusXL; // 20dp outer corners
const double settingsCardInnerGap = 3.0; // Crisp 3dp gap between connected cards

Color _settingsCardFill(ColorScheme colorScheme) => colorScheme.surfaceContainer;

BorderSide _settingsCardBorder(ColorScheme colorScheme, bool isDark) => BorderSide(
      color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.34),
      width: 1.0,
    );

/// Renders [text] with high-contrast inline query match highlights when [query] is non-empty.
Widget buildHighlightedSettingsText(
  BuildContext context, {
  required String text,
  String? query,
  TextStyle? style,
  int? maxLines,
  TextOverflow? overflow,
}) {
  final trimmed = query?.trim() ?? '';
  if (trimmed.isEmpty) {
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  final lowerText = text.toLowerCase();
  final lowerQuery = trimmed.toLowerCase();
  final firstMatch = lowerText.indexOf(lowerQuery);
  if (firstMatch == -1) {
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  final colorScheme = Theme.of(context).colorScheme;
  final highlightStyle = (style ?? const TextStyle()).copyWith(
    backgroundColor: colorScheme.primaryContainer,
    color: colorScheme.onPrimaryContainer,
    fontWeight: FontWeight.w700,
  );

  final spans = <TextSpan>[];
  int cursor = 0;
  int matchIndex = firstMatch;
  while (matchIndex != -1) {
    if (matchIndex > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, matchIndex)));
    }
    final matchEnd = matchIndex + lowerQuery.length;
    spans.add(
      TextSpan(
        text: text.substring(matchIndex, matchEnd),
        style: highlightStyle,
      ),
    );
    cursor = matchEnd;
    matchIndex = lowerText.indexOf(lowerQuery, cursor);
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }

  return Text.rich(
    TextSpan(style: style, children: spans),
    maxLines: maxLines,
    overflow: overflow ?? TextOverflow.clip,
  );
}

/// Compact, high-contrast M3 Expressive stadium status pill for hub cards and value badges.
class SettingsStatusPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final double maxWidth;

  const SettingsStatusPill({
    super.key,
    required this.label,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.maxWidth = 120.0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final effectiveBg = backgroundColor ?? colorScheme.surfaceContainerHighest;
    final effectiveFg = foregroundColor ?? colorScheme.onSurfaceVariant;
    final effectiveBorder = borderColor ??
        colorScheme.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.45);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.spaceS + 2,
          vertical: AppLayout.spaceXS,
        ),
        decoration: BoxDecoration(
          color: effectiveBg,
          borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
          border: Border.all(color: effectiveBorder, width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: effectiveFg),
              const SizedBox(width: AppLayout.spaceXS),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontFamily: AppTheme.fontGoogleSansFlex,
                  fontFamilyFallback: AppTheme.fontFallbacks,
                  color: effectiveFg,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Data model for a single domain hub row inside [SettingsHubGroup].
class SettingsHubItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final String? statusLabel;
  final bool statusIsActive;
  final VoidCallback onTap;

  const SettingsHubItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    this.statusLabel,
    this.statusIsActive = false,
    required this.onTap,
  });
}

/// M3 Expressive grouped hub section using connected corner morphing
/// (20dp outer corners, 6dp inner corners, 3dp surface gap).
class SettingsHubGroup extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color? accentColor;
  final List<SettingsHubItem> items;

  const SettingsHubGroup({
    super.key,
    required this.title,
    this.icon,
    this.accentColor,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final effectiveAccent = accentColor ?? colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.spaceL + AppLayout.spaceXS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppLayout.spaceXS,
              bottom: AppLayout.spaceS,
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: effectiveAccent.withValues(alpha: isDark ? 0.20 : 0.12),
                      borderRadius: BorderRadius.circular(AppLayout.radiusS),
                    ),
                    child: Icon(icon, size: 14, color: effectiveAccent),
                  ),
                  const SizedBox(width: AppLayout.spaceS),
                ],
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontFamily: AppTheme.fontGoogleSansFlex,
                      fontFamilyFallback: AppTheme.fontFallbacks,
                      color: effectiveAccent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: settingsCardInnerGap),
            SettingsHubCard(
              item: items[i],
              groupPosition: items.length == 1
                  ? AppCardGroupPosition.single
                  : i == 0
                      ? AppCardGroupPosition.first
                      : i == items.length - 1
                          ? AppCardGroupPosition.last
                          : AppCardGroupPosition.middle,
            ),
          ],
        ],
      ),
    );
  }
}

/// Single connected-corner M3 Expressive domain hub card row.
class SettingsHubCard extends StatelessWidget {
  final SettingsHubItem item;
  final AppCardGroupPosition groupPosition;

  const SettingsHubCard({
    super.key,
    required this.item,
    required this.groupPosition,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final badgeBg = item.accentColor.withValues(alpha: isDark ? 0.20 : 0.12);
    final badgeBorder = item.accentColor.withValues(alpha: isDark ? 0.28 : 0.18);

    return BouncingWidget(
      passive: true,
      scaleFactor: 0.985,
      child: AppCard(
        backgroundColor: _settingsCardFill(colorScheme),
        border: _settingsCardBorder(colorScheme, isDark),
        borderRadius: settingsCardOuterRadius,
        groupPosition: groupPosition,
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.spaceL,
          vertical: AppLayout.spaceM + 2,
        ),
        onTap: () {
          AppHaptics.selectionClick();
          item.onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  border: Border.all(color: badgeBorder, width: 1.0),
                ),
                child: Icon(
                  item.icon,
                  color: item.accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppLayout.spaceL),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.15,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.statusLabel != null && item.statusLabel!.isNotEmpty) ...[
                const SizedBox(width: AppLayout.spaceS),
                SettingsStatusPill(
                  label: item.statusLabel!,
                  maxWidth: 92,
                  backgroundColor: item.statusIsActive
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHighest,
                  foregroundColor: item.statusIsActive
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                  borderColor: item.statusIsActive
                      ? colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.25)
                      : colorScheme.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.42),
                ),
              ],
              const SizedBox(width: AppLayout.spaceXS),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top Control Center Hero Card displaying Local Vault privacy status,
/// balanced App Lock & Backup quick-action pills, active module shortcuts,
/// and an optional inline theme toggle when wired by a caller.
class SettingsHeroCard extends StatelessWidget {
  final bool isAppLockEnabled;
  final bool isFinancialManagerEnabled;
  final bool isPeriodTrackerEnabled;
  final bool isAiEnabled;
  final String? aiLabel;
  final bool autoBackupEnabled;
  final String? lastAutoBackupTimeFormatted;
  final ThemeMode? currentThemeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback? onAppLockTap;
  final VoidCallback? onFinancesTap;
  final VoidCallback? onHealthTap;
  final VoidCallback? onAiTap;
  final VoidCallback? onBackupTap;

  const SettingsHeroCard({
    super.key,
    required this.isAppLockEnabled,
    required this.isFinancialManagerEnabled,
    required this.isPeriodTrackerEnabled,
    required this.isAiEnabled,
    this.aiLabel,
    required this.autoBackupEnabled,
    this.lastAutoBackupTimeFormatted,
    this.currentThemeMode,
    this.onThemeModeChanged,
    this.onAppLockTap,
    this.onFinancesTap,
    this.onHealthTap,
    this.onAiTap,
    this.onBackupTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    // Invariant 1: 50-55% light / 20-22% dark dynamic hero container opacity + 1.2px accent border
    final heroBg = Color.alphaBlend(
      colorScheme.primaryContainer.withValues(alpha: isDark ? 0.21 : 0.52),
      colorScheme.surface,
    );

    final autoRaw = l10n?.themeSystem ?? 'Auto';
    final autoLabel = autoRaw.toLowerCase() == 'system default' ? 'Auto' : autoRaw;

    final vaultSubtitle =
        '${l10n?.onboardingTrustEncrypted ?? 'Encrypted'} · ${l10n?.onboardingTrustOffline ?? 'Zero Cloud'}';
    final lockStatusLabel = isAppLockEnabled ? 'Protected' : 'Off';
    final backupStatusLabel = autoBackupEnabled
        ? (lastAutoBackupTimeFormatted ?? 'Auto on')
        : 'Manual';

    final inactivePillBg = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainerLowest;
    final inactivePillBorder = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.42 : 0.55,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.spaceXL),
      child: Container(
        decoration: BoxDecoration(
          color: heroBg,
          borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.45),
            width: 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(AppLayout.spaceL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Calm Local Vault Privacy Status Header
              Row(
                children: [
                  AnimatedContainer(
                    duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                    curve: AppLayout.curveStrongEaseOut,
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      borderRadius: BorderRadius.circular(AppLayout.radiusL),
                    ),
                    child: Icon(
                      isAppLockEnabled
                          ? Icons.verified_user_rounded
                          : Icons.shield_outlined,
                      size: 22,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: AppLayout.spaceM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Local Vault',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                            letterSpacing: -0.15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vaultSubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppLayout.spaceM),

              // 2. Balanced Dual Quick-Action Pills (App Lock quick toggle + Backup quick action)
              Row(
                children: [
                  Expanded(
                    child: _HeroQuickActionPill(
                      icon: isAppLockEnabled
                          ? Icons.lock_rounded
                          : Icons.lock_open_rounded,
                      title: 'App Lock',
                      status: lockStatusLabel,
                      isActive: isAppLockEnabled,
                      backgroundColor:
                          isAppLockEnabled ? colorScheme.primary : inactivePillBg,
                      foregroundColor: isAppLockEnabled
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                      secondaryForegroundColor: isAppLockEnabled
                          ? colorScheme.onPrimary
                          : colorScheme.onSurfaceVariant,
                      iconColor: isAppLockEnabled
                          ? colorScheme.onPrimary
                          : colorScheme.primary,
                      borderColor: isAppLockEnabled
                          ? colorScheme.primary
                          : inactivePillBorder,
                      semanticLabel: 'App Lock, $lockStatusLabel',
                      isToggle: true,
                      onTap: onAppLockTap,
                    ),
                  ),
                  const SizedBox(width: AppLayout.spaceS),
                  Expanded(
                    child: _HeroQuickActionPill(
                      icon: autoBackupEnabled
                          ? Icons.cloud_done_rounded
                          : Icons.backup_outlined,
                      title: 'Backup',
                      status: backupStatusLabel,
                      isActive: autoBackupEnabled,
                      backgroundColor: autoBackupEnabled
                          ? colorScheme.secondaryContainer
                          : inactivePillBg,
                      foregroundColor: autoBackupEnabled
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.onSurface,
                      secondaryForegroundColor: autoBackupEnabled
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.onSurfaceVariant,
                      iconColor: autoBackupEnabled
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.secondary,
                      borderColor: autoBackupEnabled
                          ? colorScheme.secondary.withValues(
                              alpha: isDark ? 0.45 : 0.35,
                            )
                          : inactivePillBorder,
                      semanticLabel: 'Backup, $backupStatusLabel',
                      onTap: onBackupTap,
                    ),
                  ),
                ],
              ),

              // 3. Optional inline Quick Theme toggle (only rendered when caller wires both props)
              if (currentThemeMode != null && onThemeModeChanged != null) ...[
                const SizedBox(height: AppLayout.spaceM),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.brightness_auto_rounded, size: 16),
                        label: Text(
                          autoLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode_rounded, size: 16),
                        label: Text(
                          l10n?.themeLight ?? 'Light',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode_rounded, size: 16),
                        label: Text(
                          l10n?.themeDark ?? 'Dark',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {currentThemeMode!},
                    onSelectionChanged: (sel) {
                      AppHaptics.selectionClick();
                      onThemeModeChanged!(sel.first);
                    },
                    style: ButtonStyle(
                      minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      backgroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return colorScheme.primaryContainer;
                        }
                        return inactivePillBg;
                      }),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: AppLayout.spaceS),

              // 4. Active Module Quick-Jump Pills (AI strictly gated by isAiEnabled)
              EdgeFadeMask(
                fadeColor: heroBg,
                fadeExtent: 20.0,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      AppChip(
                        isCompact: true,
                        icon: Icons.account_balance_wallet_outlined,
                        label: l10n?.navFinances ?? 'Finances',
                        isSelected: isFinancialManagerEnabled,
                        onTap: onFinancesTap,
                        selectedBackgroundColor: colorScheme.secondaryContainer,
                        backgroundColor: inactivePillBg,
                        textColor: isFinancialManagerEnabled
                            ? colorScheme.onSecondaryContainer
                            : colorScheme.onSurfaceVariant,
                        border: BorderSide(
                          color: isFinancialManagerEnabled
                              ? colorScheme.secondary.withValues(
                                  alpha: isDark ? 0.45 : 0.35,
                                )
                              : inactivePillBorder,
                          width: 1.0,
                        ),
                      ),
                      const SizedBox(width: AppLayout.spaceS),
                      AppChip(
                        isCompact: true,
                        icon: Icons.favorite_outline_rounded,
                        label: 'Cycle',
                        isSelected: isPeriodTrackerEnabled,
                        onTap: onHealthTap,
                        selectedBackgroundColor: colorScheme.tertiaryContainer,
                        backgroundColor: inactivePillBg,
                        textColor: isPeriodTrackerEnabled
                            ? colorScheme.onTertiaryContainer
                            : colorScheme.onSurfaceVariant,
                        border: BorderSide(
                          color: isPeriodTrackerEnabled
                              ? colorScheme.tertiary.withValues(
                                  alpha: isDark ? 0.45 : 0.35,
                                )
                              : inactivePillBorder,
                          width: 1.0,
                        ),
                      ),
                      if (isAiEnabled) ...[
                        const SizedBox(width: AppLayout.spaceS),
                        AppChip(
                          isCompact: true,
                          icon: Icons.auto_awesome_rounded,
                          label: (aiLabel == null || aiLabel == 'Smart AI')
                              ? 'On-Device AI'
                              : aiLabel!,
                          isSelected: true,
                          onTap: onAiTap,
                          selectedBackgroundColor: colorScheme.primaryContainer,
                          textColor: colorScheme.onPrimaryContainer,
                          border: BorderSide(
                            color: colorScheme.primary.withValues(
                              alpha: isDark ? 0.45 : 0.35,
                            ),
                            width: 1.0,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroQuickActionPill extends StatelessWidget {
  final IconData icon;
  final String title;
  final String status;
  final bool isActive;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color secondaryForegroundColor;
  final Color iconColor;
  final Color borderColor;
  final String semanticLabel;
  final bool isToggle;
  final VoidCallback? onTap;

  const _HeroQuickActionPill({
    required this.icon,
    required this.title,
    required this.status,
    required this.isActive,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.secondaryForegroundColor,
    required this.iconColor,
    required this.borderColor,
    required this.semanticLabel,
    this.isToggle = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final radius = BorderRadius.circular(AppLayout.radiusXL);

    return Semantics(
      button: onTap != null,
      toggled: isToggle ? isActive : null,
      label: semanticLabel,
      excludeSemantics: true,
      child: BouncingWidget(
        passive: true,
        enabled: onTap != null,
        scaleFactor: 0.97,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : AppLayout.animFast,
          curve: AppLayout.curveStrongEaseOut,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: radius,
            border: Border.all(color: borderColor, width: 1.0),
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap == null
                  ? null
                  : () {
                      AppHaptics.selectionClick();
                      onTap!();
                    },
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52, minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceM,
                    vertical: AppLayout.spaceS,
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: 18, color: iconColor),
                      const SizedBox(width: AppLayout.spaceS),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontFamily: AppTheme.fontGoogleSansFlex,
                                fontFamilyFallback: AppTheme.fontFallbacks,
                                fontWeight: FontWeight.w700,
                                color: foregroundColor,
                                height: 1.15,
                              ),
                            ),
                            Text(
                              status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: secondaryForegroundColor,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// M3 Expressive grouped settings section rendering connected-corner [AppCard] rows
/// (20dp outer corners, 6dp inner corners, 3dp surface gap).
class SettingsSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Color? accentColor;
  final String? trailingLabel;

  const SettingsSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.accentColor,
    this.trailingLabel,
  });

  bool _isCollapsedPlaceholder(Widget widget) {
    if (widget is SizedBox) {
      return widget.child == null && (widget.height ?? 0) == 0 && (widget.width ?? 0) == 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final effectiveAccent = accentColor ?? colorScheme.primary;
    final isDark = theme.brightness == Brightness.dark;

    final visibleChildren = children.where((c) => !_isCollapsedPlaceholder(c)).toList();
    if (visibleChildren.isEmpty) return const SizedBox.shrink();

    final cardFill = _settingsCardFill(colorScheme);
    final cardBorder = _settingsCardBorder(colorScheme, isDark);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.spaceL + AppLayout.spaceXS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppLayout.spaceXS,
              bottom: AppLayout.spaceS,
              top: AppLayout.spaceXS,
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: effectiveAccent.withValues(alpha: isDark ? 0.20 : 0.12),
                    borderRadius: BorderRadius.circular(AppLayout.radiusS),
                  ),
                  child: Icon(
                    icon,
                    size: 14,
                    color: effectiveAccent,
                  ),
                ),
                const SizedBox(width: AppLayout.spaceS),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontFamily: AppTheme.fontGoogleSansFlex,
                      fontFamilyFallback: AppTheme.fontFallbacks,
                      color: effectiveAccent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
                if (trailingLabel != null && trailingLabel!.isNotEmpty) ...[
                  const SizedBox(width: AppLayout.spaceS),
                  SettingsStatusPill(
                    label: trailingLabel!,
                    maxWidth: 88,
                  ),
                ],
              ],
            ),
          ),
          for (int i = 0; i < visibleChildren.length; i++) ...[
            if (i > 0) const SizedBox(height: settingsCardInnerGap),
            AppCard(
              padding: EdgeInsets.zero,
              backgroundColor: cardFill,
              border: cardBorder,
              borderRadius: settingsCardOuterRadius,
              groupPosition: visibleChildren.length == 1
                  ? AppCardGroupPosition.single
                  : i == 0
                      ? AppCardGroupPosition.first
                      : i == visibleChildren.length - 1
                          ? AppCardGroupPosition.last
                          : AppCardGroupPosition.middle,
              child: visibleChildren[i],
            ),
          ],
        ],
      ),
    );
  }
}

class _HighlightPulseContainer extends StatelessWidget {
  final bool isHighlighted;
  final Widget child;

  const _HighlightPulseContainer({
    required this.isHighlighted,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : AppLayout.animTrustBeat,
      curve: AppLayout.curveStrongEaseOut,
      color: isHighlighted
          ? colorScheme.primaryContainer.withValues(alpha: 0.55)
          : Colors.transparent,
      child: child,
    );
  }
}

class SettingsTile extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final Color? iconBackgroundColor;
  final Widget? customLeading;
  final String title;
  final String? subtitle;
  final String? valueBadge;
  final Widget? trailing;
  final bool showArrow;
  final bool isHighlighted;
  final String? highlightQuery;
  final VoidCallback? onTap;

  const SettingsTile({
    super.key,
    this.icon,
    this.iconColor,
    this.iconBackgroundColor,
    this.customLeading,
    required this.title,
    this.subtitle,
    this.valueBadge,
    this.trailing,
    this.showArrow = false,
    this.isHighlighted = false,
    this.highlightQuery,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final effectiveIconColor = iconColor ?? colorScheme.primary;
    final effectiveIconBg = iconBackgroundColor ??
        effectiveIconColor.withValues(alpha: isDark ? 0.20 : 0.12);

    final tileChild = _HighlightPulseContainer(
      isHighlighted: isHighlighted,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          leading: customLeading ??
              (icon != null
                  ? Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: effectiveIconBg,
                        borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      ),
                      child: Icon(icon, size: 20, color: effectiveIconColor),
                    )
                  : null),
          title: buildHighlightedSettingsText(
            context,
            text: title,
            query: highlightQuery,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
              color: colorScheme.onSurface,
            ),
          ),
          subtitle: subtitle != null
              ? buildHighlightedSettingsText(
                  context,
                  text: subtitle!,
                  query: highlightQuery,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                )
              : null,
          trailing: trailing ??
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (valueBadge != null) ...[
                    SettingsStatusPill(
                      label: valueBadge!,
                      maxWidth: 120,
                    ),
                    if (showArrow) const SizedBox(width: AppLayout.spaceXS),
                  ],
                  if (showArrow)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppLayout.spaceL,
            vertical: AppLayout.spaceXS + 2,
          ),
          minVerticalPadding: AppLayout.spaceS,
          onTap: onTap == null
              ? null
              : () {
                  AppHaptics.selectionClick();
                  onTap!();
                },
        ),
      ),
    );

    if (onTap != null) {
      return BouncingWidget(
        passive: true,
        scaleFactor: 0.985,
        child: Semantics(
          button: true,
          child: tileChild,
        ),
      );
    }

    return tileChild;
  }
}

class SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final Color? iconBackgroundColor;
  final String title;
  final String? subtitle;
  final bool value;
  final bool isHighlighted;
  final String? highlightQuery;
  final ValueChanged<bool> onChanged;

  const SettingsSwitchTile({
    super.key,
    required this.icon,
    this.iconColor,
    this.iconBackgroundColor,
    required this.title,
    this.subtitle,
    required this.value,
    this.isHighlighted = false,
    this.highlightQuery,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    final accentColor = iconColor ?? colorScheme.primary;
    final effectiveIconBg = iconBackgroundColor ??
        (value
            ? accentColor.withValues(alpha: isDark ? 0.22 : 0.13)
            : colorScheme.surfaceContainerHighest);
    final effectiveIconColor = value ? accentColor : colorScheme.onSurfaceVariant;

    return _HighlightPulseContainer(
      isHighlighted: isHighlighted,
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          secondary: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : AppLayout.animFast,
            curve: AppLayout.curveStrongEaseOut,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: effectiveIconBg,
              borderRadius: BorderRadius.circular(AppLayout.radiusM),
            ),
            child: Icon(icon, size: 20, color: effectiveIconColor),
          ),
          title: buildHighlightedSettingsText(
            context,
            text: title,
            query: highlightQuery,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
              color: colorScheme.onSurface,
            ),
          ),
          subtitle: subtitle != null
              ? buildHighlightedSettingsText(
                  context,
                  text: subtitle!,
                  query: highlightQuery,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                )
              : null,
          value: value,
          onChanged: (v) {
            AppHaptics.selectionClick();
            onChanged(v);
          },
          thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
            if (states.contains(WidgetState.selected)) {
              return Icon(Icons.check_rounded, color: colorScheme.onPrimary);
            }
            return null;
          }),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppLayout.spaceL,
            vertical: AppLayout.spaceXS + 2,
          ),
          activeThumbColor: colorScheme.primary,
        ),
      ),
    );
  }
}

class SettingsSegmentedTile<T> extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final List<ButtonSegment<T>> segments;
  final T selectedValue;
  final bool isHighlighted;
  final ValueChanged<T> onSelectionChanged;

  const SettingsSegmentedTile({
    super.key,
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    required this.segments,
    required this.selectedValue,
    this.isHighlighted = false,
    required this.onSelectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final effectiveIconColor = iconColor ?? colorScheme.primary;

    return _HighlightPulseContainer(
      isHighlighted: isHighlighted,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.spaceL,
          vertical: AppLayout.spaceM + 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: effectiveIconColor.withValues(alpha: isDark ? 0.20 : 0.12),
                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  ),
                  child: Icon(icon, size: 20, color: effectiveIconColor),
                ),
                const SizedBox(width: AppLayout.spaceL),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.spaceM),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<T>(
                showSelectedIcon: false,
                segments: segments,
                selected: {selectedValue},
                onSelectionChanged: (Set<T> newSelection) {
                  AppHaptics.selectionClick();
                  onSelectionChanged(newSelection.first);
                },
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return colorScheme.primaryContainer;
                    }
                    return isDark
                        ? colorScheme.surfaceContainerHigh
                        : colorScheme.surfaceContainerLowest;
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thoughtful M3 Expressive empty-search card with category reset action and quick suggestion pills.
class SettingsEmptySearchCard extends StatelessWidget {
  final String query;
  final String selectedCategory;
  final int totalMatchesInAll;
  final List<String> suggestions;
  final VoidCallback onShowAllCategories;
  final ValueChanged<String> onSuggestionTap;

  const SettingsEmptySearchCard({
    super.key,
    required this.query,
    required this.selectedCategory,
    required this.totalMatchesInAll,
    required this.suggestions,
    required this.onShowAllCategories,
    required this.onSuggestionTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final hasCategoryFilter = selectedCategory != 'All';

    return AppCard(
      backgroundColor: _settingsCardFill(colorScheme),
      borderRadius: settingsCardOuterRadius,
      border: _settingsCardBorder(colorScheme, isDark),
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.spaceXL,
        vertical: AppLayout.spaceXXL,
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(
                alpha: isDark ? 0.30 : 0.65,
              ),
              borderRadius: BorderRadius.circular(AppLayout.radiusL),
            ),
            child: Icon(
              Icons.search_off_rounded,
              size: 28,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppLayout.spaceL),
          Text(
            l10n?.noSettingsFound(query) ?? 'No settings matching "$query"',
            style: theme.textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppLayout.spaceS),
          Text(
            hasCategoryFilter && totalMatchesInAll > 0
                ? '$totalMatchesInAll ${totalMatchesInAll == 1 ? 'result' : 'results'} found in other categories'
                : (l10n?.quickSuggestions ?? 'Try searching for:'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (hasCategoryFilter && totalMatchesInAll > 0) ...[
            const SizedBox(height: AppLayout.spaceL),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: const StadiumBorder(),
              ),
              onPressed: () {
                AppHaptics.selectionClick();
                onShowAllCategories();
              },
              icon: const Icon(Icons.filter_list_off_rounded, size: 18),
              label: Text(l10n?.showAll ?? 'Show All'),
            ),
          ],
          const SizedBox(height: AppLayout.spaceL),
          Wrap(
            spacing: AppLayout.spaceS,
            runSpacing: AppLayout.spaceS,
            alignment: WrapAlignment.center,
            children: suggestions.map((term) {
              return AppChip(
                icon: Icons.search_rounded,
                label: term,
                backgroundColor: colorScheme.surfaceContainerHighest,
                textColor: colorScheme.onSurface,
                onTap: () => onSuggestionTap(term),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Seamless M3 Expressive stadium search bar with focus-reactive accent border,
/// tabular result count badge, and >=48x48dp clear button.
class SettingsSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final bool isSearching;
  final int matchCount;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const SettingsSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.isSearching,
    required this.matchCount,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final l10n = AppLocalizations.of(context);
    final isActive = isSearching || isFocused;

    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : AppLayout.animFast,
      curve: AppLayout.curveStrongEaseOut,
      padding: const EdgeInsetsDirectional.only(
        start: AppLayout.spaceL,
        end: AppLayout.spaceXS,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
        border: Border.all(
          color: isActive
              ? colorScheme.primary.withValues(alpha: isDark ? 0.70 : 0.60)
              : colorScheme.outlineVariant.withValues(
                  alpha: isDark ? 0.34 : 0.45,
                ),
          width: isActive ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 20,
            color: isActive ? colorScheme.primary : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppLayout.spaceS),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                filled: false,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                constraints: const BoxConstraints(minHeight: 48),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: AppLayout.spaceM,
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: reduceMotion ? Duration.zero : AppLayout.animMicro,
            transitionBuilder: (child, animation) =>
                AppLayout.scaleFadeTransitionBuilder(
              child,
              animation,
              reduceMotion: reduceMotion,
            ),
            child: isSearching
                ? Row(
                    key: const ValueKey('search_active_actions'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SettingsStatusPill(
                        label: '$matchCount',
                        maxWidth: 56,
                        backgroundColor: colorScheme.primaryContainer,
                        foregroundColor: colorScheme.onPrimaryContainer,
                        borderColor: colorScheme.primary.withValues(
                          alpha: isDark ? 0.35 : 0.25,
                        ),
                      ),
                      IconButton(
                        onPressed: onClear,
                        tooltip: l10n?.clear ?? 'Clear search',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                : const SizedBox(
                    key: ValueKey('search_idle_spacer'),
                    width: AppLayout.spaceS,
                  ),
          ),
        ],
      ),
    );
  }
}


