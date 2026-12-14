import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../core/services/app_haptics.dart';
import '../core/ui/app_chip.dart';
import '../core/ui/edge_fade_mask.dart';

class TagFilterBar extends StatelessWidget {
  final Function(String) onTagLongPress;

  const TagFilterBar({super.key, required this.onTagLongPress});

  @override
  Widget build(BuildContext context) {
    return Consumer<NoteProvider>(
      builder: (context, noteProvider, child) {
        final allTags = noteProvider.allTags;
        final tagColors = noteProvider.tagColors;
        final checklistCount = noteProvider.checklistNotesCount;
        final isChecklistFiltered = noteProvider.filterChecklistsOnly;
        final showChecklistChip = checklistCount > 0;
        final itemCount = allTags.length + (showChecklistChip ? 1 : 0);

        return Container(
          height: 48,
          margin: const EdgeInsets.symmetric(vertical: 2),
          child: EdgeFadeMask(
            axis: EdgeFadeAxis.horizontalRight,
            fadeColor: Theme.of(context).colorScheme.surface,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: itemCount,
              itemBuilder: (context, index) {
                if (showChecklistChip && index == 1) {
                  final theme = Theme.of(context);
                  final colorScheme = theme.colorScheme;
                  final isDark = theme.brightness == Brightness.dark;
                  final Color bg;
                  final Color fg;
                  final BorderSide border;
                  if (isChecklistFiltered) {
                    bg = colorScheme.secondary;
                    fg = colorScheme.onSecondary;
                    border = BorderSide(color: colorScheme.secondary, width: 1.5);
                  } else {
                    bg = colorScheme.secondaryContainer.withValues(alpha: isDark ? 0.45 : 0.65);
                    fg = colorScheme.onSecondaryContainer;
                    border = BorderSide(color: colorScheme.secondary.withValues(alpha: 0.5), width: 1.2);
                  }

                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: AppChip(
                      icon: Icons.checklist_rtl_rounded,
                      label: 'Checklists · $checklistCount',
                      isSelected: isChecklistFiltered,
                      isCompact: true,
                      backgroundColor: bg,
                      selectedBackgroundColor: bg,
                      textColor: fg,
                      border: border,
                      onTap: () {
                        noteProvider.setFilterChecklistsOnly(!isChecklistFiltered);
                      },
                    ),
                  );
                }

                final tagIndex = (showChecklistChip && index > 1) ? index - 1 : index;
                final tag = allTags[tagIndex];
                final isSelected = noteProvider.isTagSelected(tag);
                final tagColorValue = tagColors[tag];
                final chipColors = AppChip.getTagColors(context, tagColorValue, isSelected: isSelected);

                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: AppChip(
                    label: (noteProvider.tagCounts[tag] ?? 0) > 0
                        ? '$tag · ${noteProvider.tagCounts[tag]}'
                        : tag,
                    isSelected: isSelected,
                    isCompact: true,
                    backgroundColor: chipColors.bg,
                    selectedBackgroundColor: chipColors.bg,
                    textColor: chipColors.fg,
                    border: chipColors.border,
                    onTap: () {
                      noteProvider.toggleTag(tag);
                    },
                    onLongPress: () {
                      AppHaptics.mediumImpact();
                      onTagLongPress(tag);
                    },
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
