import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/services/app_haptics.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../../features/sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/features/sync/presentation/screens/p2p_sync_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/settings_screen.dart';
import 'package:note_taking_app/features/notes/presentation/screens/manage_tags_screen.dart';
import 'package:note_taking_app/features/notes/presentation/screens/filtered_notes_screen.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_migration_sheet.dart';
import '../../core/theme/app_layout.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_dialog.dart';
import '../../core/ui/app_bottom_sheet.dart';
import '../../core/ui/expressive_shape_morph_indicator.dart';
import '../../core/routes/app_router.dart';
import '../bouncing_widget.dart';
import 'global_command_palette.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';

class HomeAppBar extends StatefulWidget implements PreferredSizeWidget {
  final VoidCallback onClearSelection;
  final VoidCallback onBulkArchive;
  final VoidCallback onBulkDelete;
  final VoidCallback onBulkTag;
  final VoidCallback onBulkMoveToFolder;
  final VoidCallback onCycleViewMode;
  final VoidCallback onRefresh;

  static final ValueNotifier<bool> searchRequestedNotifier = ValueNotifier<bool>(false);

  const HomeAppBar({
    super.key,
    required this.onClearSelection,
    required this.onBulkArchive,
    required this.onBulkDelete,
    required this.onBulkTag,
    required this.onBulkMoveToFolder,
    required this.onCycleViewMode,
    required this.onRefresh,
  });

  @override
  State<HomeAppBar> createState() => _HomeAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(72);
}

class _HomeAppBarState extends State<HomeAppBar> {
  bool _isSearching = false;
  bool _skipNextSearchAnimation = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    HomeAppBar.searchRequestedNotifier.addListener(_handleSearchRequest);
  }

  void _handleSearchRequest() {
    if (HomeAppBar.searchRequestedNotifier.value && mounted) {
      final currentQuery = context.read<NoteProvider>().searchQuery;
      setState(() {
        _skipNextSearchAnimation = true;
        _isSearching = true;
        if (currentQuery.isNotEmpty && _searchController.text != currentQuery) {
          _searchController.text = currentQuery;
        }
      });
      HomeAppBar.searchRequestedNotifier.value = false;
    }
  }

  @override
  void dispose() {
    HomeAppBar.searchRequestedNotifier.removeListener(_handleSearchRequest);
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final noteProvider = context.watch<NoteProvider>();
    if (_skipNextSearchAnimation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _skipNextSearchAnimation) {
          _skipNextSearchAnimation = false;
        }
      });
    }
    if (_isSearching &&
        noteProvider.searchQuery.isEmpty &&
        _searchController.text.isNotEmpty &&
        !(_debounceTimer?.isActive ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (context.read<NoteProvider>().searchQuery.isEmpty && _isSearching) {
          setState(() {
            _skipNextSearchAnimation = true;
            _isSearching = false;
            _searchController.clear();
          });
        }
      });
    }
    final noteViewMode = context.select<SettingsProvider, NoteViewMode>((s) => s.noteViewMode);
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final startInset = math.max(16.0, isRtl ? viewPadding.right : viewPadding.left);
    final endInset = math.max(16.0, isRtl ? viewPadding.left : viewPadding.right);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);

    final totalHeight = statusBarHeight + 72.0 * textScale;

    return SliverAppBar(
      pinned: true,
      floating: false,
      snap: false,
      primary: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: totalHeight,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      flexibleSpace: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            top: statusBarHeight + 6,
            start: startInset,
            end: endInset,
            bottom: 6,
          ),
          child: Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 60.0 * textScale),
              child: AnimatedSwitcher(
                duration: (_skipNextSearchAnimation || _isSearching || AppLayout.shouldReduceMotion(context))
                    ? Duration.zero
                    : AppLayout.animFast,
                switchInCurve: AppLayout.curveStrongEaseOut,
                switchOutCurve: AppLayout.curveEmphasizedAccelerate,
                child: noteProvider.isSelectionMode
                    ? KeyedSubtree(
                        key: const ValueKey('selection_mode'),
                        child: _buildSelectionMode(context, noteProvider))
                    : _isSearching
                        ? KeyedSubtree(
                            key: const ValueKey('search_mode'),
                            child: Container(
                              height: 48 * textScale,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
                                border: Border.all(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outlineVariant
                                      .withValues(alpha: 0.3),
                                  width: 1,
                                ),
                              ),
                              child: _buildSearchMode(context),
                            ),
                          )
                        : KeyedSubtree(
                            key: const ValueKey('normal_mode'),
                            child: _buildNormalMode(context, noteViewMode)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionMode(BuildContext context, NoteProvider noteProvider) {
    final l10n = AppLocalizations.of(context);
    final allSelected = noteProvider.selectedNoteIds.length == noteProvider.notes.length &&
        noteProvider.notes.isNotEmpty;

    return Row(
      children: [
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: l10n?.clearSelection ?? 'Clear selection',
          onPressed: () {
            AppHaptics.selectionClick();
            widget.onClearSelection();
          },
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n?.selectedCount(noteProvider.selectedNoteIds.length) ??
                '${noteProvider.selectedNoteIds.length} selected',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontFamily: AppTheme.fontGoogleSansFlex,
                  fontFamilyFallback: AppTheme.fontFallbacks,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontVariations: AppTheme.buildFontVariations(
                    size: 16.0,
                    brightness: Theme.of(context).brightness,
                    weight: 700,
                  ),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
          ),
        ),
        IconButton(
          icon: Icon(allSelected ? Icons.deselect_rounded : Icons.select_all_rounded),
          tooltip: allSelected
              ? (l10n?.deselectAll ?? 'Deselect all')
              : (l10n?.selectAll ?? 'Select all'),
          onPressed: () {
            AppHaptics.selectionClick();
            if (allSelected) {
              noteProvider.clearSelection();
            } else {
              noteProvider.selectAll();
            }
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildSearchMode(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: l10n?.closeSearch ?? 'Close search',
          onPressed: () {
            context.read<NoteProvider>().setSearchQuery('');
            setState(() {
              _skipNextSearchAnimation = true;
              _isSearching = false;
              _searchController.clear();
            });
          },
        ),
        Expanded(
          child: TextField(
            controller: _searchController,
            autofocus: true,
            style: theme.textTheme.titleMedium,
            enableInteractiveSelection: true,
            textCapitalization: TextCapitalization.sentences,
            autocorrect: true,
            decoration: InputDecoration(
              hintText: l10n?.searchNotes ?? 'Search notes, settings, tags...',
              hintStyle: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              filled: false,
              fillColor: Colors.transparent,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onChanged: (val) {
              _debounceTimer?.cancel();
              _debounceTimer = Timer(const Duration(milliseconds: 150), () {
                if (mounted) {
                  context.read<NoteProvider>().setSearchQuery(val);
                }
              });
              setState(() {});
            },
            onSubmitted: (query) {
              FocusScope.of(context).unfocus();
            },
          ),
        ),
        if (_searchController.text.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: l10n?.clearQuery ?? 'Clear query',
            onPressed: () {
              _searchController.clear();
              context.read<NoteProvider>().setSearchQuery('');
              setState(() {});
            },
          ),
        IconButton(
          icon: const Icon(Icons.bolt_rounded, size: 20),
          tooltip: l10n?.commandPaletteTitle ?? 'Spotlight Command',
          onPressed: () {
            AppHaptics.selectionClick();
            GlobalCommandPalette.show(context);
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  void _showCreateFolderDialog(BuildContext context, NoteProvider noteProvider) {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    AppDialog.show(
      context: context,
      builder: (ctx) => AppDialog(
        title: l10n?.createNewFolder ?? 'Create New Folder',
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n?.folderName ?? 'Folder name',
            prefixIcon: const Icon(Icons.create_new_folder_outlined),
          ),
          onSubmitted: (v) {
            final name = v.trim();
            if (name.isNotEmpty) {
              noteProvider.createFolder(name);
              Navigator.pop(ctx);
            }
          },
        ),
        cancelLabel: l10n?.cancel ?? 'Cancel',
        confirmLabel: l10n?.save ?? 'Create',
        onCancel: () => Navigator.pop(ctx),
        onConfirm: () {
          final name = controller.text.trim();
          if (name.isNotEmpty) {
            noteProvider.createFolder(name);
            Navigator.pop(ctx);
          }
        },
      ),
    ).whenComplete(controller.dispose);
  }

  void _showFolderPicker(BuildContext context, NoteProvider noteProvider) {
    final l10n = AppLocalizations.of(context);
    final folders = ['Notes', 'All Notes', ...noteProvider.folders];
    final currentFolder = noteProvider.selectedFolder ?? 'Notes';

    String getFolderTitle(String folder) {
      if (folder == 'Notes') return l10n?.navNotes ?? 'Notes';
      if (folder == 'All Notes') return l10n?.allNotes ?? 'All Notes';
      return folder;
    }

    AppBottomSheet.show(
      context: context,
      title: l10n?.filterByFolder ?? 'Filter by folder',
      actions: [
        TextButton.icon(
          icon: const Icon(Icons.create_new_folder_outlined, size: 18),
          label: Text(l10n?.newFolder ?? 'New Folder'),
          onPressed: () {
            Navigator.pop(context); // Close bottom sheet
            _showCreateFolderDialog(context, noteProvider);
          },
        ),
      ],
      child: ListView(
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          ...folders.map((folder) {
            final isSelected = !noteProvider.filterChecklistsOnly && folder == currentFolder;
            final count = noteProvider.folderCounts[folder];
            final isCustomFolder = folder != 'Notes' && folder != 'All Notes';
            return ListTile(
              leading: Icon(
                folder == 'Notes'
                    ? Icons.folder_open_outlined
                    : folder == 'All Notes'
                        ? Icons.folder_copy_outlined
                        : Icons.folder,
                color: isSelected ? Theme.of(context).colorScheme.primary : null,
              ),
              title: Text(
                getFolderTitle(folder),
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Theme.of(context).colorScheme.primary : null,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (count != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: Text(
                        '$count',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontFamily: AppTheme.fontGoogleSansFlex,
                              fontFamilyFallback: AppTheme.fontFallbacks,
                              fontSize: 13.0,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                    ),
                  if (isSelected)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 2),
                      child: Icon(Icons.check, color: Theme.of(context).colorScheme.primary),
                    ),
                  if (isCustomFolder)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, size: 20),
                      tooltip: 'Manage folder $folder',
                      popUpAnimationStyle: AppLayout.popupAnimationStyle(context),
                      onSelected: (action) async {
                        Navigator.pop(context);
                        if (action == 'rename') {
                          final renameCtrl = TextEditingController(text: folder);
                          await AppDialog.show(
                            context: context,
                            builder: (ctx) => AppDialog(
                              title: 'Rename Folder',
                              content: TextField(
                                controller: renameCtrl,
                                autofocus: true,
                                decoration: const InputDecoration(labelText: 'Folder name'),
                              ),
                              cancelLabel: l10n?.cancel ?? 'Cancel',
                              confirmLabel: l10n?.save ?? 'Save',
                              onCancel: () => Navigator.pop(ctx),
                              onConfirm: () {
                                final newName = renameCtrl.text.trim();
                                if (newName.isNotEmpty) {
                                  unawaited(noteProvider.renameFolder(folder, newName));
                                }
                                Navigator.pop(ctx);
                              },
                            ),
                          ).whenComplete(renameCtrl.dispose);
                        } else if (action == 'delete') {
                          final confirm = await AppDialog.showConfirm(
                            context: context,
                            title: 'Delete Folder?',
                            message: 'Notes in "$folder" will be moved to Notes.',
                            confirmLabel: 'Delete',
                            isDestructive: true,
                          );
                          if (confirm == true) {
                            await noteProvider.deleteFolder(folder);
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Rename folder')),
                        PopupMenuItem(value: 'delete', child: Text('Delete folder')),
                      ],
                    ),
                ],
              ),
              onTap: () {
                noteProvider.setFolder(folder);
                Navigator.pop(context);
              },
            );
          }),
          const SizedBox(height: AppLayout.spaceM),
          ListTile(
            leading: Icon(
              Icons.checklist_rtl_rounded,
              color: noteProvider.filterChecklistsOnly
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            title: Text(
              l10n?.checklistsAndTasks ?? 'Checklists & Tasks',
              style: TextStyle(
                fontWeight: noteProvider.filterChecklistsOnly ? FontWeight.bold : FontWeight.normal,
                color: noteProvider.filterChecklistsOnly ? Theme.of(context).colorScheme.primary : null,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (noteProvider.checklistNotesCount > 0)
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: noteProvider.filterChecklistsOnly ? 8 : 0),
                    child: Text(
                      '${noteProvider.checklistNotesCount}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontFamily: AppTheme.fontGoogleSansFlex,
                            fontFamilyFallback: AppTheme.fontFallbacks,
                            fontSize: 13.0,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                if (noteProvider.filterChecklistsOnly)
                  Icon(Icons.check, color: Theme.of(context).colorScheme.primary),
              ],
            ),
            onTap: () {
              noteProvider.setFilterChecklistsOnly(!noteProvider.filterChecklistsOnly);
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: Icon(Icons.archive_outlined, color: Theme.of(context).colorScheme.onSurfaceVariant),
            title: Text(l10n?.archivedNotes ?? 'Archived Notes'),
            trailing: noteProvider.archivedCount > 0
                ? Text(
                    '${noteProvider.archivedCount}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontFamily: AppTheme.fontGoogleSansFlex,
                          fontFamilyFallback: AppTheme.fontFallbacks,
                          fontSize: 13.0,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  )
                : null,
            onTap: () {
              Navigator.pop(context);
              AppRouter.push(context, const FilteredNotesScreen(filterType: FilterType.archived))
                  .then((_) => widget.onRefresh());
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_outline_rounded, color: Theme.of(context).colorScheme.error),
            title: Text(l10n?.trashBin ?? 'Trash Bin', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            trailing: noteProvider.trashCount > 0
                ? Text(
                    '${noteProvider.trashCount}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontFamily: AppTheme.fontGoogleSansFlex,
                          fontFamilyFallback: AppTheme.fontFallbacks,
                          fontSize: 13.0,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.error,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  )
                : null,
            onTap: () {
              Navigator.pop(context);
              AppRouter.push(context, const FilteredNotesScreen(filterType: FilterType.trash))
                  .then((_) => widget.onRefresh());
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNormalMode(BuildContext context, NoteViewMode noteViewMode) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final noteProvider = context.read<NoteProvider>();
    final isChecklistsView = noteProvider.filterChecklistsOnly;
    final displayFolder = noteProvider.selectedFolder ?? 'Notes';
    final count = isChecklistsView
        ? noteProvider.checklistNotesCount
        : (noteProvider.folderCounts[displayFolder] ??
            (noteProvider.folderCounts.isEmpty
                ? (noteProvider.tagCounts['All'] ?? 0)
                : 0));

    String getFolderLabel(String folder) {
      if (folder == 'Notes') return l10n?.navNotes ?? 'Notes';
      if (folder == 'All Notes') return l10n?.allNotes ?? 'All Notes';
      return folder;
    }

    final scopeLabel = isChecklistsView
        ? (l10n?.checklistsAndTasks ?? 'Checklists & Tasks')
        : getFolderLabel(displayFolder);
    const minBtnWidth = 48.0;

    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Folder: $scopeLabel, $count notes. Tap to change folder',
            excludeSemantics: true,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppLayout.radiusM),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
                onTap: () {
                  _showFolderPicker(context, noteProvider);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n?.navNotes ?? 'Notes',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                              fontFamily: AppTheme.fontGoogleSansFlex,
                              fontFamilyFallback: AppTheme.fontFallbacks,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              fontVariations: AppTheme.buildFontVariations(
                                size: 18.0,
                                brightness: theme.brightness,
                                weight: 700,
                              ),
                            ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(alpha: isDark ? 0.35 : 0.45),
                          borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                          border: Border.all(
                            color: colorScheme.primary.withValues(alpha: 0.28),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isChecklistsView ? Icons.checklist_rtl_rounded : Icons.folder_outlined,
                              color: colorScheme.primary,
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '$scopeLabel · $count',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                      fontFamily: AppTheme.fontGoogleSansFlex,
                                      fontFamilyFallback: AppTheme.fontFallbacks,
                                      fontSize: 11.5,
                                      color: colorScheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.0,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      fontVariations: AppTheme.buildFontVariations(
                                        size: 11.5,
                                        brightness: theme.brightness,
                                        weight: 600,
                                      ),
                                    ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: colorScheme.primary,
                              size: 14,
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
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.search_rounded),
          tooltip: l10n?.searchNotes ?? 'Search notes',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: minBtnWidth, minHeight: 48),
          onPressed: () {
            setState(() {
              _skipNextSearchAnimation = true;
              _isSearching = true;
            });
          },
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.sort_rounded),
          tooltip: l10n?.sortNotes ?? 'Sort notes',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: minBtnWidth, minHeight: 48),
          popUpAnimationStyle: AppLayout.popupAnimationStyle(context),
          onSelected: (sortMode) {
            noteProvider.setSortMode(sortMode);
          },
          itemBuilder: (context) {
            final colorScheme = Theme.of(context).colorScheme;
            final currentSort = noteProvider.sortMode;

            return [
              ('modified', l10n?.sortByLastModified ?? 'Sort by Last Modified', Icons.access_time_rounded),
              ('created', l10n?.sortByDateCreated ?? 'Sort by Date Created', Icons.calendar_today_rounded),
              ('title', l10n?.sortByTitle ?? 'Sort by Title', Icons.sort_by_alpha_rounded),
              ('color', l10n?.sortByColor ?? 'Sort by Color', Icons.palette_outlined),
            ].map((item) {
              final isSelected = currentSort == item.$1;
              return PopupMenuItem<String>(
                value: item.$1,
                height: 48,
                child: Row(
                  children: [
                    Icon(
                      item.$3,
                      size: 20,
                      color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.$2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? colorScheme.primary : colorScheme.onSurface,
                            ),
                      ),
                    ),
                    if (isSelected)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                  ],
                ),
              );
            }).toList();
          },
        ),
        Consumer<P2pSyncProvider>(
          builder: (context, syncProvider, _) {
            // Show when there are paired devices (regardless of auto-sync toggle)
            if (syncProvider.pairedDevices.isEmpty) {
              return const SizedBox.shrink();
            }
            final isSyncing = syncProvider.status == SyncStatus.syncing;
            final isError = syncProvider.status == SyncStatus.error;
            IconData syncIcon;
            Color? iconColor;
            if (isSyncing) {
              syncIcon = Icons.sync_rounded;
              iconColor = null;
            } else if (isError) {
              syncIcon = Icons.sync_problem_rounded;
              iconColor = Theme.of(context).colorScheme.error;
            } else if (syncProvider.status == SyncStatus.completed) {
              syncIcon = Icons.sync_rounded;
              iconColor = Theme.of(context).colorScheme.primary;
            } else {
              syncIcon = Icons.sync_rounded;
              iconColor = null;
            }
            final syncTooltip = isSyncing
                ? 'Syncing...'
                : isError
                    ? 'Sync failed — long-press for Sync settings'
                    : 'Quick Sync (Tap) | P2P Sync Hub (Hold)';
            return Semantics(
              button: true,
              label: syncTooltip,
              excludeSemantics: true,
              child: Tooltip(
                message: syncTooltip,
                child: BouncingWidget(
                  passive: true,
                  scaleFactor: 0.94,
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: isSyncing
                          ? null
                          : () async {
                              AppHaptics.lightImpact();
                              await syncProvider.syncNow(onCompleted: () {
                                noteProvider.refreshNotes();
                              });
                            },
                      onLongPress: () {
                        AppHaptics.mediumImpact();
                        AppRouter.push(context, const P2pSyncScreen());
                      },
                      child: SizedBox(
                        width: minBtnWidth,
                        height: 48,
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: AppLayout.shouldReduceMotion(context)
                                ? Duration.zero
                                : AppLayout.animFast,
                            transitionBuilder: (child, animation) =>
                                AppLayout.scaleFadeTransitionBuilder(
                              child,
                              animation,
                              reduceMotion: AppLayout.shouldReduceMotion(context),
                            ),
                            child: isSyncing
                                ? ExpressiveShapeMorphIndicator(
                                    key: const ValueKey('home_p2p_syncing'),
                                    size: 20,
                                    color: Theme.of(context).colorScheme.primary,
                                    semanticLabel: 'Syncing',
                                  )
                                : Icon(
                                    syncIcon,
                                    key: ValueKey('home_p2p_icon_${syncProvider.status.name}'),
                                    color: iconColor,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded),
          tooltip: l10n?.notesTools ?? 'Notes Tools',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: minBtnWidth, minHeight: 48),
          popUpAnimationStyle: AppLayout.popupAnimationStyle(context),
          onSelected: (action) {
            if (action == 'view_mode') {
              widget.onCycleViewMode();
            } else if (action == 'manage_tags') {
              AppRouter.push(context, const ManageTagsScreen())
                  .then((_) => widget.onRefresh());
            } else if (action == 'import_notes') {
              NoteMigrationSheet.show(context);
            } else if (action == 'archived') {
              AppRouter.push(context, const FilteredNotesScreen(filterType: FilterType.archived))
                  .then((_) => widget.onRefresh());
            } else if (action == 'trash') {
              AppRouter.push(context, const FilteredNotesScreen(filterType: FilterType.trash))
                  .then((_) => widget.onRefresh());
            }
          },
          itemBuilder: (context) {
            final colorScheme = Theme.of(context).colorScheme;

            return [
              PopupMenuItem<String>(
                value: 'view_mode',
                height: 48,
                child: Row(
                  children: [
                    Icon(
                      _getIconForMode(noteViewMode),
                      size: 20,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _getTooltipForMode(noteViewMode, l10n),
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurface,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'manage_tags',
                height: 48,
                child: Row(
                  children: [
                    Icon(Icons.label_outline_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n?.manageTags ?? 'Manage Tags',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurface,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'import_notes',
                height: 48,
                child: Row(
                  children: [
                    Icon(Icons.import_contacts_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n?.importNotes ?? 'Import Notes',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurface,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'archived',
                height: 48,
                child: Row(
                  children: [
                    Icon(Icons.archive_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n?.archivedNotes ?? 'Archived Notes',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colorScheme.onSurface,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'trash',
                height: 48,
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 20, color: colorScheme.error),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n?.trashBin ?? 'Trash Bin',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colorScheme.error,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: l10n?.settingsTitle ?? 'Settings',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: minBtnWidth, minHeight: 48),
          onPressed: () {
            AppRouter.push(context, const SettingsScreen())
                .then((_) => widget.onRefresh());
          },
        ),
      ],
    );
  }

  IconData _getIconForMode(NoteViewMode mode) {
    switch (mode) {
      case NoteViewMode.list:
        return Icons.grid_view_outlined;
      case NoteViewMode.grid:
        return Icons.view_agenda_outlined;
    }
  }

  String _getTooltipForMode(NoteViewMode mode, AppLocalizations? l10n) {
    switch (mode) {
      case NoteViewMode.list:
        return l10n?.switchToGridView ?? 'Switch to grid view';
      case NoteViewMode.grid:
        return l10n?.switchToListView ?? 'Switch to list view';
    }
  }
}
