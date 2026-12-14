import 'package:flutter/material.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_color_palette_grid.dart';

/// Standardized modal bottom sheet for picking note colors.
class NoteColorPickerSheet extends StatelessWidget {
  final int selectedColor;
  final ValueChanged<int> onColorSelected;

  const NoteColorPickerSheet({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
  });

  static Future<void> show({
    required BuildContext context,
    required int selectedColor,
    required ValueChanged<int> onColorSelected,
  }) {
    return AppBottomSheet.show(
      context: context,
      title: 'Note Color',
      child: NoteColorPickerSheet(
        selectedColor: selectedColor,
        onColorSelected: onColorSelected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedName = AppColorPaletteGrid.labelFor(selectedColor);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppLayout.spaceM,
              vertical: AppLayout.spaceXS,
            ),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
            ),
            child: Text(
              selectedName,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: AppLayout.spaceM),
          AppColorPaletteGrid(
            selectedColor: selectedColor,
            onColorSelected: (colorVal) {
              onColorSelected(colorVal);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
