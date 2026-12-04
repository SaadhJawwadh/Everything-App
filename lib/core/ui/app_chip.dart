import 'package:flutter/material.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../services/app_haptics.dart';

/// Reusable Chip/Pill component for tags, categories, phase badges, and filters.
class AppChip extends StatelessWidget {
  final String label;
  final Widget? avatar;
  final IconData? icon;
  final bool isSelected;
  final bool isCompact;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final Color? backgroundColor;
  final Color? selectedBackgroundColor;
  final Color? textColor;
  final BorderSide? border;
  final double? borderRadius;
  final BorderRadiusGeometry? borderRadiusGeometry;

  const AppChip({
    super.key,
    required this.label,
    this.avatar,
    this.icon,
    this.isSelected = false,
    this.isCompact = false,
    this.onTap,
    this.onDelete,
    this.backgroundColor,
    this.selectedBackgroundColor,
    this.textColor,
    this.border,
    this.borderRadius,
    this.borderRadiusGeometry,
  });

  /// Helper to calculate high-contrast WCAG-compliant colors for any tag color seed
  static ({Color bg, Color fg, BorderSide border}) getTagColors(
    BuildContext context,
    int? tagColorVal, {
    required bool isSelected,
  }) {
    final theme = Theme.of(context);

    if (tagColorVal != null && tagColorVal != 0) {
      final scheme = AppTheme.cachedSeedScheme(tagColorVal, theme.brightness);

      if (isSelected) {
        return (
          bg: scheme.primary,
          fg: scheme.onPrimary,
          border: BorderSide(
            color: scheme.primary,
            width: 1.5,
          ),
        );
      } else {
        return (
          bg: scheme.secondaryContainer.withValues(alpha: 0.5),
          fg: scheme.onSecondaryContainer,
          border: BorderSide(
            color: scheme.primary.withValues(alpha: 0.6),
            width: 1.5,
          ),
        );
      }
    }

    if (isSelected) {
      return (
        bg: theme.colorScheme.primaryContainer,
        fg: theme.colorScheme.onPrimaryContainer,
        border: BorderSide(
          color: theme.colorScheme.primary,
          width: 1.5,
        ),
      );
    } else {
      return (
        bg: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        fg: theme.colorScheme.onSurfaceVariant,
        border: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: 1.5,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveBg = isSelected
        ? (selectedBackgroundColor ?? theme.colorScheme.primaryContainer)
        : (backgroundColor ?? theme.colorScheme.surfaceContainerHighest);

    final effectiveFg = textColor ??
        (isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant);

    final horizPadding = isCompact ? 10.0 : 14.0;
    final vertPadding = isCompact ? 4.0 : 7.0;
    const fontSize = 13.0;
    final iconSize = isCompact ? 15.0 : 16.0;

    final effectiveRadius = borderRadiusGeometry ??
        BorderRadius.circular(borderRadius ?? AppLayout.radiusStadium);

    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final chipWidget = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : AppLayout.animMicro,
      curve: AppLayout.curveStrongEaseOut,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: effectiveRadius,
        border: border != null ? Border.fromBorderSide(border!) : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: effectiveRadius is BorderRadius ? effectiveRadius : null,
        child: InkWell(
          onTap: onTap != null
              ? () {
                  AppHaptics.selectionClick();
                  onTap!();
                }
              : null,
          borderRadius: effectiveRadius is BorderRadius ? effectiveRadius : null,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizPadding,
              vertical: vertPadding,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (avatar != null) ...[
                  avatar!,
                  const SizedBox(width: AppLayout.spaceXS),
                ] else if (icon != null) ...[
                  Icon(icon, size: iconSize, color: effectiveFg),
                  const SizedBox(width: AppLayout.spaceXS),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (theme.textTheme.labelLarge ?? const TextStyle()).copyWith(
                      fontFamily: AppTheme.fontGoogleSansFlex,
                      fontFamilyFallback: AppTheme.fontFallbacks,
                      fontSize: fontSize,
                      color: effectiveFg,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontVariations: AppTheme.buildFontVariations(
                        size: fontSize,
                        brightness: theme.brightness,
                        weight: isSelected ? 650.0 : 500.0,
                        grade: isSelected ? 50.0 : null,
                      ),
                    ),
                  ),
                ),
                if (onDelete != null) ...[
                  const SizedBox(width: AppLayout.spaceXS),
                  Semantics(
                    button: true,
                    label: 'Delete $label',
                    child: GestureDetector(
                      onTap: () {
                        AppHaptics.lightImpact();
                        onDelete!();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Center(
                          child: Icon(
                            Icons.close_rounded,
                            size: iconSize,
                            color: effectiveFg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (onTap != null) {
      return Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1.0,
            child: chipWidget,
          ),
        ),
      );
    }
    return chipWidget;
  }
}
