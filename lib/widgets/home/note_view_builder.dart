import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';
import 'package:animations/animations.dart';
import '../../data/note_model.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/notes/presentation/screens/note_editor_screen.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_card.dart';
import '../../features/notes/data/note_repository.dart';
import '../../core/theme/app_layout.dart';
import '../../core/ui/app_snack_bar.dart';
import '../../l10n/app_localizations.dart';
import '../skeleton_card.dart';
import '../../core/routes/app_router.dart';

class NoteViewBuilder extends StatelessWidget {
  final Future<void> Function({bool scrollOnModified}) onRefresh;
  final Function(Note, VoidCallback) onNoteTap;
  final Function(Note) onNoteLongPress;

  const NoteViewBuilder({
    super.key,
    required this.onRefresh,
    required this.onNoteTap,
    required this.onNoteLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final noteProvider = context.watch<NoteProvider>();
    final noteViewMode = context.select<SettingsProvider, NoteViewMode>((s) => s.noteViewMode);

    if (noteProvider.isLoading) {
      // Skeleton cards instead of a bare spinner — mirrors the grid/list the
      // content will land in. Shared SkeletonPulseScope uses a single ticker.
      if (noteViewMode == NoteViewMode.list) {
        return SkeletonPulseScope(
          child: SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, AppLayout.spaceXL),
            sliver: SliverList.builder(
              itemCount: 6,
              itemBuilder: (context, index) => const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: SkeletonCard.noteList(),
              ),
            ),
          ),
        );
      }
      final skeletonColumns =
          (MediaQuery.sizeOf(context).width / 220).floor().clamp(2, 4);
      const skeletonHeights = [150.0, 190.0, 120.0, 170.0, 140.0, 200.0];
      return SkeletonPulseScope(
        child: SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, AppLayout.spaceXL),
          sliver: SliverMasonryGrid.count(
            crossAxisCount: skeletonColumns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childCount: skeletonHeights.length,
            itemBuilder: (context, index) =>
                SkeletonCard.noteGrid(height: skeletonHeights[index]),
          ),
        ),
      );
    }

    if (noteProvider.filteredNotes.isEmpty) {
      final isSearching = noteProvider.searchQuery.isNotEmpty;
      final selectedFolder = noteProvider.selectedFolder;
      final isChecklistFiltered = noteProvider.filterChecklistsOnly;
      final selectedTags = noteProvider.selectedTags;

      final l10n = AppLocalizations.of(context);
      final String emptyTitle;
      final String emptySubtitle;
      final Widget? actionButton;

      if (isSearching) {
        emptyTitle = 'No matching notes';
        emptySubtitle = 'No notes found for "${noteProvider.searchQuery}"';
        actionButton = OutlinedButton.icon(
          onPressed: () => noteProvider.setSearchQuery(''),
          icon: const Icon(Icons.clear_rounded, size: 18),
          label: Text(l10n?.clear ?? 'Clear Search'),
        );
      } else if (isChecklistFiltered) {
        emptyTitle = 'No checklists found';
        emptySubtitle = 'None of your notes currently contain checklist items';
        actionButton = OutlinedButton.icon(
          onPressed: () => noteProvider.setFilterChecklistsOnly(false),
          icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
          label: Text(l10n?.all ?? 'Show All Notes'),
        );
      } else if (selectedTags.isNotEmpty) {
        emptyTitle = l10n?.emptyTagTitle ?? 'No notes with this tag';
        emptySubtitle = 'No notes tagged with ${selectedTags.join(", ")}';
        actionButton = OutlinedButton.icon(
          onPressed: () => noteProvider.setTag('All'),
          icon: const Icon(Icons.label_off_outlined, size: 18),
          label: Text(l10n?.clear ?? 'Clear Tag Filter'),
        );
      } else if (selectedFolder != null && selectedFolder != 'All Notes' && selectedFolder != 'Notes') {
        emptyTitle = l10n?.emptyFolderTitle ?? 'No notes in this folder';
        emptySubtitle = 'No notes in folder "$selectedFolder" yet';
        actionButton = FilledButton.icon(
          onPressed: () {
            AppRouter.push(context, NoteEditorScreen(
                  initialFolder: selectedFolder,
                )).then((_) => onRefresh());
          },
          icon: const Icon(Icons.add),
          label: Text('Create Note in $selectedFolder'),
        );
      } else {
        emptyTitle = l10n?.emptyNotesTitle ?? 'No notes here yet';
        emptySubtitle = l10n?.emptyNotesSubtitle ?? 'Tap + to create your first note';
        actionButton = FilledButton.icon(
          onPressed: () {
            AppRouter.push(context, NoteEditorScreen(
                  initialFolder: noteProvider.selectedFolder,
                )).then((_) => onRefresh());
          },
          icon: const Icon(Icons.add),
          label: Text(l10n?.newNote ?? 'Create My First Note'),
        );
      }

      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          key: const ValueKey('empty'),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isSearching
                      ? Icons.search_off_rounded
                      : isChecklistFiltered
                          ? Icons.checklist_rtl_rounded
                          : Icons.note_alt_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  emptyTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  emptySubtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 24),
                actionButton,
              ],
            ),
          ),
        ),
      );
    }

    final reduceMotion = AppLayout.shouldReduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: reduceMotion ? const Duration(milliseconds: 120) : AppLayout.animFast,
      curve: AppLayout.curveStrongEaseOut,
      builder: (context, value, child) => SliverOpacity(
        opacity: value,
        sliver: child!,
      ),
      child: SliverPadding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          AppLayout.bottomScrollClearance(context),
        ),
        sliver: _buildSliverLayout(context, noteViewMode, noteProvider),
      ),
    );
  }

  Widget _buildSliverLayout(BuildContext context, NoteViewMode noteViewMode, NoteProvider noteProvider) {
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    if (noteViewMode == NoteViewMode.list) {
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final note = noteProvider.filteredNotes[index];
            final card = Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildDismissibleNoteCard(context, note, onRefresh, noteProvider),
            );
            if (reduceMotion) {
              return KeyedSubtree(key: ValueKey(note.id), child: card);
            }
            return AnimationConfiguration.staggeredList(
              key: ValueKey(note.id),
              position: index.clamp(0, 8),
              duration: AppLayout.animShort,
              child: SlideAnimation(
                verticalOffset: 16.0,
                curve: AppLayout.curveStrongEaseOut,
                child: FadeInAnimation(
                  curve: AppLayout.curveStrongEaseOut,
                  child: card,
                ),
              ),
            );
          },
          childCount: noteProvider.filteredNotes.length,
        ),
      );
    } else {
      // Grid (Masonry Grid) — column count adapts to width so tablets and
      // foldables get 3-4 columns instead of two stretched ones.
      final width = MediaQuery.sizeOf(context).width;
      final columnCount = (width / 220).floor().clamp(2, 4);
      final notes = noteProvider.filteredNotes;
      final scopeKey = Object.hash(
        noteProvider.selectedFolder,
        noteProvider.filterChecklistsOnly,
        noteProvider.searchQuery,
        Object.hashAll(noteProvider.selectedTags),
      );
      return _MasonryNotesSliver(
        notes: notes,
        columnCount: columnCount,
        scopeKey: scopeKey,
        reduceMotion: reduceMotion,
        cardBuilder: (context, note) => _buildOpenContainer(
          context,
          note,
          onRefresh,
          noteProvider,
          isListView: false,
        ),
      );
    }
  }

  Widget _buildDismissibleNoteCard(BuildContext context, Note note, Future<void> Function({bool scrollOnModified}) refresh, NoteProvider noteProvider) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.horizontal,
      background: Container(
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
        ),
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.archive_outlined, color: colorScheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Text(
              l10n?.archiveAction ?? 'Archive',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
        ),
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n?.trashAction ?? 'Trash',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.delete_outline_rounded, color: colorScheme.onErrorContainer),
          ],
        ),
      ),
      onDismissed: (direction) async {
        // Optimistically remove from the list in 0ms so Dismissible never stays
        // in the widget tree while SQLite writes execute.
        final messenger = ScaffoldMessenger.of(context);
        final trashBar = AppSnackBar.build(
          context,
          message: 'Note moved to trash',
          type: SnackBarType.info,
          icon: Icons.delete_outline_rounded,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              await NoteRepository.instance.restoreNote(note.id);
              await refresh(scrollOnModified: true);
            },
          ),
        );
        final archiveBar = AppSnackBar.build(
          context,
          message: 'Note archived',
          type: SnackBarType.info,
          icon: Icons.archive_outlined,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              final reverted = note.copyWith(
                isArchived: false,
                dateModified: DateTime.now(),
              );
              await NoteRepository.instance.updateNote(reverted);
              await refresh(scrollOnModified: true);
            },
          ),
        );

        noteProvider.removeNoteOptimistically(note.id);
        if (direction == DismissDirection.endToStart) {
          await NoteRepository.instance.softDeleteNote(note.id);
          messenger
            ..clearSnackBars()
            ..showSnackBar(trashBar);
        } else {
          final updated = note.copyWith(
            isArchived: true,
            dateModified: DateTime.now(),
          );
          await NoteRepository.instance.updateNote(updated);
          messenger
            ..clearSnackBars()
            ..showSnackBar(archiveBar);
        }
        await refresh(scrollOnModified: true);
      },
      child: _buildOpenContainer(
        context,
        note,
        refresh,
        noteProvider,
        isListView: true,
      ),
    );
  }

  Widget _buildOpenContainer(
    BuildContext context,
    Note note,
    Future<void> Function({bool scrollOnModified}) refresh,
    NoteProvider noteProvider, {
    required bool isListView,
  }) {
    int? targetLineIndex;
    String? targetChecklistText;
    final theme = Theme.of(context);
    final cardBg = NoteCard.resolveCardBackground(note, theme);

    return OpenContainer<bool>(
      key: ValueKey('open_${note.id}'),
      tappable: false,
      transitionType: ContainerTransitionType.fadeThrough,
      transitionDuration: AppLayout.shouldReduceMotion(context) ? Duration.zero : AppLayout.animModal,
      openBuilder: (context, _) => NoteEditorScreen(
        note: note,
        targetLineIndex: targetLineIndex,
        targetChecklistText: targetChecklistText,
        refreshOnPop: false,
      ),
      closedElevation: 0,
      openElevation: 0,
      closedColor: cardBg,
      openColor: cardBg,
      closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppLayout.radiusL)),
      onClosed: (returned) {
        unawaited(refresh(scrollOnModified: returned == true));
      },
      closedBuilder: (context, openContainer) {
        return NoteCard(
          note: note,
          isListView: isListView,
          onTap: () {
            targetLineIndex = null;
            targetChecklistText = null;
            onNoteTap(note, openContainer);
          },
          onChecklistTap: (lineIdx, text) {
            unawaited(noteProvider.toggleChecklistItem(note, lineIdx, text));
          },
          isSelected: noteProvider.selectedNoteIds.contains(note.id),
          tagColors: noteProvider.tagColors,
          onLongPress: () => onNoteLongPress(note),
        );
      },
    );
  }
}

/// Wraps [SliverMasonryGrid.count] with prefix-stable epoch keying.
///
/// `flutter_staggered_grid_view`'s `RenderSliverMasonryGrid` retains
/// `crossAxisIndex` and `layoutOffset` on existing child `RenderBox`es across
/// updates. When an earlier index swaps keys while a later child keeps its key
/// and stale offset (e.g. after editing/toggling a checklist, archiving, or
/// reordering notes), `performLayout()` seeds that column's `scrollOffset` from
/// the stale later child and leaves an empty void at the top of that column.
///
/// Pure pagination appends (and identical order updates) keep the existing
/// sliver mounted with zero scroll jump, while any reorder, insertion, deletion,
/// scope change, or column-count change advances [_gridEpoch] to reset masonry
/// column offsets cleanly without re-fading already-settled cards.
class _MasonryNotesSliver extends StatefulWidget {
  final List<Note> notes;
  final int columnCount;
  final int scopeKey;
  final bool reduceMotion;
  final Widget Function(BuildContext context, Note note) cardBuilder;

  const _MasonryNotesSliver({
    required this.notes,
    required this.columnCount,
    required this.scopeKey,
    required this.reduceMotion,
    required this.cardBuilder,
  });

  @override
  State<_MasonryNotesSliver> createState() => _MasonryNotesSliverState();
}

class _MasonryNotesSliverState extends State<_MasonryNotesSliver> {
  late int _lastScopeKey;
  late int _lastColumnCount;
  late List<String> _lastNoteIds;
  Set<String> _settledIds = <String>{};
  int _gridEpoch = 0;
  bool _loadedFromStorage = false;

  ValueKey<String> _settledStorageKey(int scopeKey) =>
      ValueKey<String>('note_grid_settled_ids_$scopeKey');

  @override
  void initState() {
    super.initState();
    _lastScopeKey = widget.scopeKey;
    _lastColumnCount = widget.columnCount;
    _lastNoteIds = widget.notes.map((n) => n.id).toList(growable: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedFromStorage) {
      _loadedFromStorage = true;
      final bucket = PageStorage.maybeOf(context);
      final stored = bucket?.readState(
        context,
        identifier: _settledStorageKey(widget.scopeKey),
      );
      if (stored is Set<String>) {
        _settledIds = Set<String>.from(stored);
      }
    }
  }

  bool _isPrefixStableAppend(List<String> nextIds) {
    if (nextIds.length < _lastNoteIds.length) return false;
    for (int i = 0; i < _lastNoteIds.length; i++) {
      if (_lastNoteIds[i] != nextIds[i]) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant _MasonryNotesSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIds = widget.notes.map((n) => n.id).toList(growable: false);
    final sameScope = widget.scopeKey == _lastScopeKey;
    final sameColumns = widget.columnCount == _lastColumnCount;
    final prefixStable = sameScope && sameColumns && _isPrefixStableAppend(nextIds);

    if (!prefixStable) {
      _gridEpoch++;
    }

    final bucket = PageStorage.maybeOf(context);
    if (!sameScope) {
      final stored = bucket?.readState(
        context,
        identifier: _settledStorageKey(widget.scopeKey),
      );
      _settledIds = stored is Set<String> ? Set<String>.from(stored) : <String>{};
    } else if (!prefixStable || nextIds.length != _lastNoteIds.length) {
      final currentIdSet = nextIds.toSet();
      _settledIds
        ..addAll(_lastNoteIds)
        ..retainAll(currentIdSet);
      bucket?.writeState(
        context,
        Set<String>.from(_settledIds),
        identifier: _settledStorageKey(widget.scopeKey),
      );
    }

    _lastScopeKey = widget.scopeKey;
    _lastColumnCount = widget.columnCount;
    _lastNoteIds = nextIds;
  }

  @override
  Widget build(BuildContext context) {
    return SliverMasonryGrid.count(
      key: ValueKey<(int, int)>((widget.columnCount, _gridEpoch)),
      crossAxisCount: widget.columnCount,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childCount: widget.notes.length,
      itemBuilder: (context, index) {
        final note = widget.notes[index];
        final card = widget.cardBuilder(context, note);
        if (widget.reduceMotion || _settledIds.contains(note.id)) {
          return KeyedSubtree(key: ValueKey(note.id), child: card);
        }
        return AnimationConfiguration.staggeredGrid(
          key: ValueKey(note.id),
          position: (index - _settledIds.length).clamp(0, 8),
          duration: AppLayout.animShort,
          columnCount: widget.columnCount,
          child: ScaleAnimation(
            scale: 0.95,
            curve: AppLayout.curveStrongEaseOut,
            child: FadeInAnimation(
              curve: AppLayout.curveStrongEaseOut,
              child: card,
            ),
          ),
        );
      },
    );
  }
}

