import 'package:flutter/material.dart';
import '../core/services/app_haptics.dart';
import '../core/theme/app_layout.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/app_card.dart';
import '../core/ui/app_chip.dart';
import '../l10n/app_localizations.dart';

/// Top Hero Dashboard Card displaying status indicators, active modules, and optional inline theme toggle.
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
    final semanticColors = theme.extension<AppSemanticColors>();
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    final heroBg = Color.alphaBlend(
      colorScheme.primaryContainer.withValues(alpha: isDark ? 0.20 : 0.52),
      colorScheme.surface,
    );

    final financeAccent = semanticColors?.success ?? colorScheme.secondary;
    final healthAccent = semanticColors?.phaseMenstrual ?? colorScheme.tertiary;
    final backupAccent = colorScheme.tertiary;

    final autoRaw = l10n?.themeSystem ?? 'Auto';
    final autoLabel = autoRaw.toLowerCase() == 'system default' ? 'Auto' : autoRaw;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.spaceL),
      child: Container(
        decoration: BoxDecoration(
          color: heroBg,
          borderRadius: BorderRadius.circular(AppLayout.radiusXL),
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
              // 1. Header & Security Status Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colorScheme.primary,
                          ),
                          child: Icon(
                            Icons.tune_rounded,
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
                                l10n?.settingsTitle ?? 'Control Center',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Encrypted on device',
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
                  ),
                  const SizedBox(width: AppLayout.spaceS),
                  AppChip(
                    isCompact: true,
                    icon: isAppLockEnabled
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    label: isAppLockEnabled ? 'Locked' : 'Unlocked',
                    isSelected: isAppLockEnabled,
                    onTap: onAppLockTap,
                    selectedBackgroundColor: isAppLockEnabled
                        ? Color.alphaBlend(
                            colorScheme.primary.withValues(alpha: isDark ? 0.25 : 0.16),
                            heroBg,
                          )
                        : colorScheme.surfaceContainerHighest,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    textColor: isAppLockEnabled
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ],
              ),

              // 2. Optional inline Quick Theme toggle (only rendered when caller wires both props)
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
                        label: Text(autoLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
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
                        return colorScheme.surface.withValues(alpha: isDark ? 0.45 : 0.65);
                      }),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: AppLayout.spaceM),

              // 3. Concise Active Status Pills (single horizontal row, never leaves an orphan chip)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    Semantics(
                      hint: isFinancialManagerEnabled ? 'Active' : 'Off',
                      child: AppChip(
                        isCompact: true,
                        icon: Icons.account_balance_wallet_rounded,
                        label: l10n?.navFinances ?? 'Finances',
                        isSelected: isFinancialManagerEnabled,
                        onTap: onFinancesTap,
                        selectedBackgroundColor: Color.alphaBlend(
                          financeAccent.withValues(alpha: isDark ? 0.24 : 0.16),
                          colorScheme.surfaceContainerLowest,
                        ),
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        textColor: isFinancialManagerEnabled
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Semantics(
                      hint: isPeriodTrackerEnabled ? 'Active' : 'Off',
                      child: AppChip(
                        isCompact: true,
                        icon: Icons.favorite_rounded,
                        label: 'Cycle',
                        isSelected: isPeriodTrackerEnabled,
                        onTap: onHealthTap,
                        selectedBackgroundColor: Color.alphaBlend(
                          healthAccent.withValues(alpha: isDark ? 0.24 : 0.16),
                          colorScheme.surfaceContainerLowest,
                        ),
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        textColor: isPeriodTrackerEnabled
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (isAiEnabled) ...[
                      const SizedBox(width: 6),
                      Semantics(
                        hint: 'Active',
                        child: AppChip(
                          isCompact: true,
                          icon: Icons.auto_awesome_rounded,
                          label: (aiLabel == null || aiLabel == 'Smart AI') ? 'AI' : aiLabel!,
                          isSelected: true,
                          onTap: onAiTap,
                          selectedBackgroundColor: Color.alphaBlend(
                            colorScheme.primary.withValues(alpha: isDark ? 0.24 : 0.16),
                            colorScheme.surfaceContainerLowest,
                          ),
                          textColor: colorScheme.onSurface,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    AppChip(
                      isCompact: true,
                      icon: autoBackupEnabled
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_sync_rounded,
                      label: autoBackupEnabled
                          ? (lastAutoBackupTimeFormatted != null
                              ? 'Backup $lastAutoBackupTimeFormatted'
                              : 'Auto-Backup')
                          : 'Backup',
                      isSelected: autoBackupEnabled,
                      onTap: onBackupTap,
                      selectedBackgroundColor: Color.alphaBlend(
                        backupAccent.withValues(alpha: isDark ? 0.24 : 0.16),
                        colorScheme.surfaceContainerLowest,
                      ),
                      textColor: autoBackupEnabled
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// M3 Expressive grouped settings section rendering connected-corner [AppCard] rows.
class SettingsSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Color? accentColor;

  const SettingsSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.accentColor,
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

    final cardFill = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainer;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.spaceL),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppLayout.spaceS,
              bottom: AppLayout.spaceS,
              top: AppLayout.spaceXS,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: effectiveAccent,
                ),
                const SizedBox(width: AppLayout.spaceS),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: effectiveAccent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < visibleChildren.length; i++) ...[
            if (i > 0) const SizedBox(height: 2.0),
            AppCard(
              padding: EdgeInsets.zero,
              backgroundColor: cardFill,
              border: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.24 : 0.30),
                width: 1.0,
              ),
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
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final effectiveIconBg = iconBackgroundColor ??
        colorScheme.primaryContainer.withValues(alpha: 0.45);
    final effectiveIconColor = iconColor ?? colorScheme.primary;

    final tileChild = _HighlightPulseContainer(
      isHighlighted: isHighlighted,
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          leading: customLeading ??
              (icon != null
                  ? Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: effectiveIconBg,
                        borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      ),
                      child: Icon(icon, size: 20, color: effectiveIconColor),
                    )
                  : null),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          trailing: trailing ??
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (valueBadge != null) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: AppChip(
                        isCompact: true,
                        label: valueBadge!,
                        backgroundColor:
                            colorScheme.surfaceContainerHighest.withValues(alpha: 0.85),
                        textColor: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (showArrow) const SizedBox(width: AppLayout.spaceXS),
                  ],
                  if (showArrow)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colorScheme.outline,
                    ),
                ],
              ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: AppLayout.spaceL, vertical: AppLayout.spaceXS),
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
      return Semantics(
        button: true,
        child: tileChild,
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
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final effectiveIconBg = iconBackgroundColor ??
        (value
            ? colorScheme.primaryContainer.withValues(alpha: 0.5)
            : colorScheme.surfaceContainerHighest);
    final effectiveIconColor = iconColor ??
        (value ? colorScheme.primary : colorScheme.onSurfaceVariant);

    return _HighlightPulseContainer(
      isHighlighted: isHighlighted,
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          secondary: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: effectiveIconBg,
              borderRadius: BorderRadius.circular(AppLayout.radiusM),
            ),
            child: Icon(icon, size: 20, color: effectiveIconColor),
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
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
            return Icon(Icons.close_rounded, color: colorScheme.onSurfaceVariant);
          }),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: AppLayout.spaceL, vertical: AppLayout.spaceXS),
          activeThumbColor: colorScheme.primary,
        ),
      ),
    );
  }
}

class SettingsSegmentedTile<T> extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<ButtonSegment<T>> segments;
  final T selectedValue;
  final bool isHighlighted;
  final ValueChanged<T> onSelectionChanged;

  const SettingsSegmentedTile({
    super.key,
    required this.icon,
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

    return _HighlightPulseContainer(
      isHighlighted: isHighlighted,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceL, vertical: AppLayout.spaceM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  ),
                  child: Icon(icon, size: 20, color: colorScheme.primary),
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
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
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
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
