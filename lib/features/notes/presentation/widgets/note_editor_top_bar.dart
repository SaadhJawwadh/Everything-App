import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';

/// Top bar for NoteEditorScreen, encapsulating both search mode and the primary navigation/action bar.
class NoteEditorTopBar extends StatelessWidget {
  final bool isSearching;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final bool isCaseSensitive;
  final List<int> searchOffsets;
  final int currentSearchIndex;
  final VoidCallback onCloseSearch;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSearchSubmitted;
  final VoidCallback onToggleCaseSensitive;
  final VoidCallback onPreviousSearchMatch;
  final VoidCallback onNextSearchMatch;
  final VoidCallback onBackPressed;
  final Color textColor;
  final QuillController quillController;
  final VoidCallback onTagPicker;
  final DateTime? reminderAt;
  final bool isNoteLocked;
  final bool isNoteInTrash;
  final bool isPinned;
  final bool isArchived;
  final bool minimalEditorMode;
  final ValueChanged<String> onMenuSelected;

  const NoteEditorTopBar({
    super.key,
    required this.isSearching,
    required this.searchController,
    required this.searchFocusNode,
    required this.isCaseSensitive,
    required this.searchOffsets,
    required this.currentSearchIndex,
    required this.onCloseSearch,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.onToggleCaseSensitive,
    required this.onPreviousSearchMatch,
    required this.onNextSearchMatch,
    required this.onBackPressed,
    required this.textColor,
    required this.quillController,
    required this.onTagPicker,
    required this.reminderAt,
    required this.isNoteLocked,
    required this.isNoteInTrash,
    this.isPinned = false,
    this.isArchived = false,
    required this.minimalEditorMode,
    required this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final searchBtnWidth = MediaQuery.sizeOf(context).width < 380 ? 44.0 : 48.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: const BoxDecoration(
          color: Colors.transparent,
        ),
        child: isSearching
            ? CallbackShortcuts(
                bindings: <ShortcutActivator, VoidCallback>{
                  const SingleActivator(LogicalKeyboardKey.escape): onCloseSearch,
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      IconButton(
                        constraints: BoxConstraints(minWidth: searchBtnWidth, minHeight: 48),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.arrow_back),
                        color: theme.colorScheme.onSurfaceVariant,
                        tooltip: 'Close search',
                        onPressed: onCloseSearch,
                      ),
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          focusNode: searchFocusNode,
                          style: TextStyle(color: theme.colorScheme.onSurface),
                          decoration: const InputDecoration(
                            hintText: 'Search in note...',
                            filled: false,
                            fillColor: Colors.transparent,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                            isDense: true,
                          ),
                          onChanged: onSearchChanged,
                          onSubmitted: onSearchSubmitted,
                        ),
                      ),
                      Tooltip(
                        message: 'Match case',
                        child: Semantics(
                          button: true,
                          selected: isCaseSensitive,
                          label: 'Match case',
                          child: InkWell(
                            onTap: onToggleCaseSensitive,
                            borderRadius: BorderRadius.circular(AppLayout.radiusS),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              child: Center(
                                widthFactor: 1.0,
                                child: AnimatedContainer(
                                  duration: AppLayout.shouldReduceMotion(context)
                                      ? Duration.zero
                                      : AppLayout.animMicro,
                                  curve: AppLayout.curveStrongEaseOut,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isCaseSensitive
                                        ? theme.colorScheme.primaryContainer
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(AppLayout.radiusS),
                                    border: Border.all(
                                      color: isCaseSensitive
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    'Aa',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontFamily: AppTheme.fontGoogleSansFlex,
                                      fontFamilyFallback: AppTheme.fontFallbacks,
                                      fontSize: 13.0,
                                      fontWeight: isCaseSensitive ? FontWeight.bold : FontWeight.w500,
                                      color: isCaseSensitive
                                          ? theme.colorScheme.onPrimaryContainer
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (searchController.text.isNotEmpty)
                        AnimatedContainer(
                          duration: AppLayout.shouldReduceMotion(context)
                              ? Duration.zero
                              : AppLayout.animMicro,
                          curve: AppLayout.curveStrongEaseOut,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: searchOffsets.isNotEmpty
                                ? theme.colorScheme.secondaryContainer
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppLayout.radiusM),
                          ),
                          child: Text(
                            searchOffsets.isNotEmpty
                                ? '${currentSearchIndex + 1}/${searchOffsets.length}'
                                : '0/0',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontFamily: AppTheme.fontGoogleSansFlex,
                              fontFamilyFallback: AppTheme.fontFallbacks,
                              fontSize: 13.0,
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: searchOffsets.isNotEmpty
                                  ? theme.colorScheme.onSecondaryContainer
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (searchOffsets.isNotEmpty) ...[
                        IconButton(
                          constraints: BoxConstraints(minWidth: searchBtnWidth, minHeight: 48),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
                          color: theme.colorScheme.onSurfaceVariant,
                          tooltip: 'Previous match',
                          onPressed: onPreviousSearchMatch,
                        ),
                        IconButton(
                          constraints: BoxConstraints(minWidth: searchBtnWidth, minHeight: 48),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                          color: theme.colorScheme.onSurfaceVariant,
                          tooltip: 'Next match',
                          onPressed: onNextSearchMatch,
                        ),
                      ],
                      if (searchController.text.isNotEmpty)
                        IconButton(
                          constraints: BoxConstraints(minWidth: searchBtnWidth, minHeight: 48),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: theme.colorScheme.onSurfaceVariant,
                          tooltip: 'Clear search text',
                          onPressed: () {
                            searchController.clear();
                            onSearchChanged('');
                          },
                        ),
                    ],
                  ),
                ),
              )
            : Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'Back',
                    color: textColor,
                    onPressed: onBackPressed,
                  ),
                  const SizedBox(width: AppLayout.spaceS),
                  QuillToolbarHistoryButton(
                    isUndo: true,
                    controller: quillController,
                    options: QuillToolbarHistoryButtonOptions(
                      iconTheme: QuillIconTheme(
                        iconButtonUnselectedData: IconButtonData(
                          style: IconButton.styleFrom(
                            foregroundColor: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  QuillToolbarHistoryButton(
                    isUndo: false,
                    controller: quillController,
                    options: QuillToolbarHistoryButtonOptions(
                      iconTheme: QuillIconTheme(
                        iconButtonUnselectedData: IconButtonData(
                          style: IconButton.styleFrom(
                            foregroundColor: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.label_outline),
                    tooltip: 'Tags',
                    color: textColor,
                    onPressed: onTagPicker,
                  ),
                  const SizedBox(width: 4.0),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: textColor),
                    tooltip: 'More',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    popUpAnimationStyle: AppLayout.popupAnimationStyle(context),
                    onSelected: onMenuSelected,
                    itemBuilder: (context) {
                      return [
                        PopupMenuItem(
                          value: 'search',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(Icons.find_replace_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Find & Replace', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        if (!isNoteInTrash) ...[
                          PopupMenuItem(
                            value: 'pin',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(isPinned ? Icons.push_pin : Icons.push_pin_outlined, size: 20, color: isPinned ? colorScheme.primary : colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text(isPinned ? 'Unpin note' : 'Pin note', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'color',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(Icons.palette_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text('Note color', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'wiki_link',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(Icons.link_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text('Insert [[Wiki-Link]]', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                        ],
                        if (minimalEditorMode)
                          PopupMenuItem(
                            value: 'table',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(Icons.table_chart_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text('Insert Table', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                        PopupMenuItem(
                          value: 'reminder',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(reminderAt != null ? Icons.alarm_on_rounded : Icons.alarm_add_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text(reminderAt != null ? 'Change reminder' : 'Set reminder', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        if (reminderAt != null)
                          PopupMenuItem(
                            value: 'clear_reminder',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(Icons.alarm_off_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text('Remove reminder', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                        PopupMenuItem(
                          value: 'folder',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(Icons.folder_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Move to folder', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'versions',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(Icons.history_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Version history', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        if (!isNoteInTrash) ...[
                          PopupMenuItem(
                            value: 'save_template',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(Icons.bookmark_add_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text('Save as template', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'archive',
                            height: 48,
                            child: Row(
                              children: [
                                Icon(isArchived ? Icons.unarchive_outlined : Icons.archive_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                                const SizedBox(width: 12),
                                Expanded(child: Text(isArchived ? 'Unarchive note' : 'Archive note', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                              ],
                            ),
                          ),
                        ],
                        const PopupMenuDivider(height: 8),
                        PopupMenuItem(
                          value: 'details',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(Icons.info_outline_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Note Details & Stats', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'share',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(Icons.share_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Share & Export', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(height: 8),
                        PopupMenuItem(
                          value: 'lock',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(isNoteLocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                              const SizedBox(width: 12),
                              Expanded(child: Text(isNoteLocked ? 'Unlock note' : 'Lock note', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          height: 48,
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 20, color: colorScheme.error),
                              const SizedBox(width: 12),
                              Expanded(child: Text(isNoteInTrash ? 'Delete Permanently' : 'Move to Trash', overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.error, fontWeight: FontWeight.w500))),
                            ],
                          ),
                        ),
                      ];
                    },
                  ),
                ],
              ),
      ),
    );
  }
}
