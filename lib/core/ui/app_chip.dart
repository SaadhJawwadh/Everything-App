import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../services/app_haptics.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';

/// Reusable Chip/Pill component for tags, categories, phase badges, and filters.
class AppChip extends StatelessWidget {
  final String label;
  final Widget? avatar;
  final IconData? icon;
  final bool isSelected;
  final bool isCompact;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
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
    this.onLongPress,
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
    final l10n = AppLocalizations.of(context);
    final effectiveBg = isSelected
        ? (selectedBackgroundColor ?? theme.colorScheme.primaryContainer)
        : (backgroundColor ?? theme.colorScheme.surfaceContainerHighest);

    final effectiveFg = textColor ??
        (isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant);

    final horizPadding = isCompact ? 12.0 : 14.0;
    final vertPadding = isCompact ? 6.0 : 8.0;
    final visualMinHeight = isCompact ? 34.0 : 38.0;
    const fontSize = 13.0;
    final iconSize = isCompact ? 15.0 : 16.0;

    final effectiveRadius = borderRadiusGeometry ??
        BorderRadius.circular(borderRadius ?? AppLayout.radiusStadium);
    final resolvedRadius = effectiveRadius.resolve(Directionality.of(context));

    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final hasMainTap = onTap != null || onLongPress != null;

    final VoidCallback? handleTap = onTap != null
        ? () {
            AppHaptics.selectionClick();
            onTap!();
          }
        : null;
    final VoidCallback? handleLongPress = onLongPress != null
        ? () {
            AppHaptics.mediumImpact();
            onLongPress!();
          }
        : null;
    final VoidCallback? handleDelete = onDelete != null
        ? () {
            AppHaptics.lightImpact();
            onDelete!();
          }
        : null;

    final Widget mainContent = InkWell(
      onTap: handleTap,
      onLongPress: handleLongPress,
      borderRadius: resolvedRadius,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: horizPadding,
          end: handleDelete != null ? AppLayout.spaceXS : horizPadding,
          top: vertPadding,
          bottom: vertPadding,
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
                    round: 50.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final Widget chipPill = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : AppLayout.animMicro,
      curve: AppLayout.curveStrongEaseOut,
      constraints: BoxConstraints(minHeight: visualMinHeight),
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: resolvedRadius,
        border: border != null ? Border.fromBorderSide(border!) : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: resolvedRadius,
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: mainContent),
            if (handleDelete != null)
              InkWell(
                onTap: handleDelete,
                customBorder: const CircleBorder(),
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: AppLayout.spaceXS,
                    end: isCompact ? 8.0 : 10.0,
                    top: vertPadding,
                    bottom: vertPadding,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: iconSize,
                    color: effectiveFg,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (!hasMainTap && handleDelete == null) {
      return chipPill;
    }

    if (handleDelete == null) {
      return Semantics(
        button: true,
        selected: isSelected,
        label: label,
        excludeSemantics: true,
        onTap: handleTap,
        onLongPress: handleLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: handleTap,
            onLongPress: handleLongPress,
            child: Align(
              alignment: Alignment.center,
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: chipPill,
            ),
          ),
        ),
      );
    }

    final deleteLabel = l10n?.deleteItemWithLabel(label) ?? 'Delete $label';
    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: hasMainTap ? 96 : 48,
        minHeight: 48,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Row(
              children: [
                if (hasMainTap)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: label,
                      excludeSemantics: true,
                      onTap: handleTap,
                      onLongPress: handleLongPress,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: handleTap,
                        onLongPress: handleLongPress,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Semantics(
                      label: label,
                      excludeSemantics: true,
                    ),
                  ),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: Semantics(
                    button: true,
                    label: deleteLabel,
                    excludeSemantics: true,
                    onTap: handleDelete,
                    child: Tooltip(
                      message: deleteLabel,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: handleDelete,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.center,
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: ExcludeSemantics(child: chipPill),
          ),
        ],
      ),
    );
  }
}
