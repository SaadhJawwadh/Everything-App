import 'package:flutter/material.dart';
import '../services/app_haptics.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';

/// Canonical WYSIWYG color palette swatch grid backed by [AppTheme.noteColors].
///
/// Renders each color using its actual brightness-adapted [AppTheme.cachedSeedScheme]
/// surface + primary accent dot so Light and Dark/OLED previews match the real
/// resulting note/tag card. Guarantees >=48x48dp touch targets and full screen-reader
/// semantics.
class AppColorPaletteGrid extends StatelessWidget {
  final int selectedColor;
  final ValueChanged<int> onColorSelected;
  final VoidCallback? onShuffle;
  final bool showLabels;

  const AppColorPaletteGrid({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
    this.onShuffle,
    this.showLabels = false,
  });

  static const Map<int, String> colorNames = {
    0x00000000: 'Default',
    0xFFE06D53: 'Coral Dusk',
    0xFFD9779B: 'Soft Rose',
    0xFF9E7BB5: 'Lavender Dusk',
    0xFF6A7EC0: 'Indigo Dusk',
    0xFF5194B6: 'Sky Blue',
    0xFF4E9F90: 'Sage Teal',
    0xFF5A9E75: 'Emerald',
    0xFF86A148: 'Olive Green',
    0xFFD49339: 'Amber Harvest',
    0xFFC86F4B: 'Terracotta',
    0xFF917265: 'Warm Brown',
    0xFF758596: 'Slate Blue',
  };

  static String labelFor(int colorValue) =>
      colorNames[colorValue] ?? 'Custom Color';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    final List<int> paletteValues = [
      for (final c in AppTheme.noteColors) c.toARGB32(),
    ];
    if (selectedColor != 0 && !paletteValues.contains(selectedColor)) {
      paletteValues.add(selectedColor);
    }

    return Wrap(
      spacing: AppLayout.spaceS,
      runSpacing: AppLayout.spaceS,
      alignment: WrapAlignment.center,
      children: [
        for (final colorVal in paletteValues)
          _SwatchItem(
            colorValue: colorVal,
            label: labelFor(colorVal),
            isSelected: selectedColor == colorVal,
            showLabel: showLabels,
            reduceMotion: reduceMotion,
            onTap: () {
              AppHaptics.selectionClick();
              onColorSelected(colorVal);
            },
          ),
        if (onShuffle != null)
          Semantics(
            button: true,
            label: 'Randomize color',
            excludeSemantics: true,
            child: Tooltip(
              message: 'Randomize color',
              child: InkResponse(
                onTap: () {
                  AppHaptics.selectionClick();
                  onShuffle!();
                },
                radius: 24,
                child: SizedBox(
                  width: 48,
                  height: showLabels ? 64 : 48,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorScheme.outlineVariant
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        child: Icon(
                          Icons.shuffle_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (showLabels) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Shuffle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SwatchItem extends StatelessWidget {
  final int colorValue;
  final String label;
  final bool isSelected;
  final bool showLabel;
  final bool reduceMotion;
  final VoidCallback onTap;

  const _SwatchItem({
    required this.colorValue,
    required this.label,
    required this.isSelected,
    required this.showLabel,
    required this.reduceMotion,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDefault = colorValue == 0;

    final ColorScheme? seeded = isDefault
        ? null
        : AppTheme.cachedSeedScheme(colorValue, theme.brightness);

    final Color surfaceFill = isDefault
        ? colorScheme.surfaceContainerHighest
        : seeded!.surfaceContainerLow;
    final Color accentColor =
        isDefault ? colorScheme.onSurfaceVariant : seeded!.primary;
    final Color checkColor =
        isDefault ? colorScheme.primary : seeded!.primary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 26,
          child: SizedBox(
            width: showLabel ? 64 : 48,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Center(
                    child: AnimatedContainer(
                      duration:
                          reduceMotion ? Duration.zero : AppLayout.animMicro,
                      curve: AppLayout.curveStrongEaseOut,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: surfaceFill,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? checkColor
                              : (isDefault
                                  ? colorScheme.outlineVariant
                                      .withValues(alpha: 0.6)
                                  : accentColor.withValues(alpha: 0.65)),
                          width: isSelected ? 2.5 : 1.5,
                        ),
                      ),
                      child: Center(
                        child: isSelected
                            ? Icon(
                                Icons.check_rounded,
                                size: 20,
                                color: checkColor,
                              )
                            : isDefault
                                ? Icon(
                                    Icons.format_color_reset_rounded,
                                    size: 18,
                                    color: colorScheme.onSurfaceVariant,
                                  )
                                : Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: accentColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                      ),
                    ),
                  ),
                ),
                if (showLabel) ...[
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isSelected
                          ? checkColor
                          : colorScheme.onSurfaceVariant,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
