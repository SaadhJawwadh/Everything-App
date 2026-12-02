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
import '../../screens/home_screen.dart'; // For NoteCard for now, maybe move it too
import '../../features/notes/data/note_repository.dart';
import '../../core/theme/app_layout.dart';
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
      // Skeleton cards instead of a bare spinner — mirrors the grid the
      // content will land in.
      final skeletonColumns =
          (MediaQuery.sizeOf(context).width / 220).floor().clamp(2, 4);
      const skeletonHeights = [150.0, 190.0, 120.0, 170.0, 140.0, 200.0];
      return SliverMasonryGrid.count(
        crossAxisCount: skeletonColumns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childCount: skeletonHeights.length,
        itemBuilder: (context, index) =>
            SkeletonCard(height: skeletonHeights[index]),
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
        emptyTitle = 'No tagged notes';
        emptySubtitle = 'No notes tagged with ${selectedTags.join(", ")}';
        actionButton = OutlinedButton.icon(
          onPressed: () => noteProvider.setTag('All'),
          icon: const Icon(Icons.label_off_outlined, size: 18),
          label: Text(l10n?.clear ?? 'Clear Tag Filter'),
        );
      } else if (selectedFolder != null && selectedFolder != 'All Notes' && selectedFolder != 'Notes') {
        emptyTitle = 'Folder is empty';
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

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, AppLayout.fabBottomPadding),
      sliver: _buildSliverLayout(context, noteViewMode, noteProvider),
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
      final layoutOrderKey = Object.hash(
        columnCount,
        notes.length,
        Object.hashAll(notes.map((n) => n.id)),
      );
      // Track note IDs already committed to a rendered layout so appending paginated notes
      // or reordering preserves SliverMasonryGrid's layoutOrderKey without re-fading existing cards.
      final bucket = PageStorage.maybeOf(context);
      const settledKey = ValueKey<String>('note_grid_settled_ids');
      const prevOrderKey = ValueKey<String>('note_grid_prev_order_key');
      const activeKey = ValueKey<String>('note_grid_active_ids');
      final settledIds =
          bucket?.readState(context, identifier: settledKey) as Set<String>? ?? <String>{};
      final activeIds =
          bucket?.readState(context, identifier: activeKey) as Set<String>? ?? <String>{};
      final lastOrder = bucket?.readState(context, identifier: prevOrderKey) as int?;
      if (bucket != null && lastOrder != layoutOrderKey) {
        final currentIdSet = notes.map((n) => n.id).toSet();
        if (lastOrder != null) {
          settledIds
            ..addAll(activeIds)
            ..retainAll(currentIdSet);
        }
        activeIds
          ..clear()
          ..addAll(currentIdSet);
        bucket.writeState(context, settledIds, identifier: settledKey);
        bucket.writeState(context, activeIds, identifier: activeKey);
        bucket.writeState(context, layoutOrderKey, identifier: prevOrderKey);
      }
      return SliverMasonryGrid.count(
        key: ValueKey<int>(layoutOrderKey),
        crossAxisCount: columnCount,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childCount: notes.length,
        itemBuilder: (context, index) {
          final note = notes[index];
          final card = _buildOpenContainer(context, note, onRefresh, noteProvider);
          if (reduceMotion || settledIds.contains(note.id)) {
            return KeyedSubtree(key: ValueKey(note.id), child: card);
          }
          return AnimationConfiguration.staggeredGrid(
            key: ValueKey(note.id),
            position: (index - settledIds.length).clamp(0, 8),
            duration: AppLayout.animShort,
            columnCount: columnCount,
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

  Widget _buildDismissibleNoteCard(BuildContext context, Note note, Future<void> Function({bool scrollOnModified}) refresh, NoteProvider noteProvider) {
    final colorScheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.horizontal,
      background: Container(
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.archive, color: colorScheme.onPrimaryContainer),
      ),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.delete, color: colorScheme.onErrorContainer),
      ),
      onDismissed: (direction) async {
        // Optimistically remove from the list in 0ms so Dismissible never stays
        // in the widget tree while SQLite writes execute.
        noteProvider.removeNoteOptimistically(note.id);
        if (direction == DismissDirection.endToStart) {
          await NoteRepository.instance.softDeleteNote(note.id);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: const Text('Note moved to trash'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () async {
                  await NoteRepository.instance.restoreNote(note.id);
                  await refresh(scrollOnModified: true);
                },
              ),
            ),
          );
        } else {
          final updated = note.copyWith(
            isArchived: true,
            dateModified: DateTime.now(),
          );
          await NoteRepository.instance.updateNote(updated);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: const Text('Note archived'),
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
            ),
          );
        }
        await refresh(scrollOnModified: true);
      },
      child: _buildOpenContainer(context, note, refresh, noteProvider),
    );
  }

  Widget _buildOpenContainer(BuildContext context, Note note, Future<void> Function({bool scrollOnModified}) refresh, NoteProvider noteProvider) {
    int? targetLineIndex;
    String? targetChecklistText;
    final theme = Theme.of(context);
    final cardBg = NoteCard.resolveCardBackground(note, theme);

    return OpenContainer<bool>(
      key: ValueKey('open_${note.id}'),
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
          onTap: () {
            targetLineIndex = null;
            targetChecklistText = null;
            onNoteTap(note, openContainer);
          },
          onChecklistTap: (lineIdx, text) {
            targetLineIndex = lineIdx;
            targetChecklistText = text;
            onNoteTap(note, openContainer);
          },
          isSelected: noteProvider.selectedNoteIds.contains(note.id),
          tagColors: noteProvider.tagColors,
          onLongPress: () => onNoteLongPress(note),
        );
      },
    );
  }
}
