import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../data/note_model.dart';
import '../../features/notes/providers/note_provider.dart';
import '../../features/settings/providers/settings_provider.dart';
import '../tag_filter_bar.dart';
import 'home_app_bar.dart';
import 'note_view_builder.dart';
import 'universal_search_overlay.dart';

/// Notes tab scrollable body extracted from [HomeScreen] for modularity.
class NotesTabBody extends StatelessWidget {
  final ScrollController scrollController;
  final VoidCallback onClearSelection;
  final VoidCallback onBulkArchive;
  final VoidCallback onBulkDelete;
  final VoidCallback onBulkTag;
  final VoidCallback onBulkMoveToFolder;
  final VoidCallback onCycleViewMode;
  final Future<void> Function({bool scrollOnModified}) onRefresh;
  final void Function(String) onTagLongPress;
  final void Function(Note, VoidCallback) onNoteTap;
  final void Function(Note) onNoteLongPress;

  const NotesTabBody({
    super.key,
    required this.scrollController,
    required this.onClearSelection,
    required this.onBulkArchive,
    required this.onBulkDelete,
    required this.onBulkTag,
    required this.onBulkMoveToFolder,
    required this.onCycleViewMode,
    required this.onRefresh,
    required this.onTagLongPress,
    required this.onNoteTap,
    required this.onNoteLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final searchQuery = context.select<NoteProvider, String>((p) => p.searchQuery);
    final showTagFilterBar = context.select<SettingsProvider, bool>((s) => s.showTagFilterBar);
    final isSearching = searchQuery.isNotEmpty;
    final colorScheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: !isSearching,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (isSearching) {
          context.read<NoteProvider>().setSearchQuery('');
        }
      },
      child: RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top + 72.0,
        color: colorScheme.primary,
        backgroundColor: colorScheme.surfaceContainerHigh,
        notificationPredicate: isSearching
            ? (_) => false
            : defaultScrollNotificationPredicate,
        onRefresh: () => onRefresh(),
        child: AnimationLimiter(
          child: CustomScrollView(
            key: const PageStorageKey<String>('home_notes_scroll_view'),
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            scrollCacheExtent: const ScrollCacheExtent.pixels(600.0),
            slivers: [
              HomeAppBar(
                onClearSelection: onClearSelection,
                onBulkArchive: onBulkArchive,
                onBulkDelete: onBulkDelete,
                onBulkTag: onBulkTag,
                onBulkMoveToFolder: onBulkMoveToFolder,
                onCycleViewMode: onCycleViewMode,
                onRefresh: onRefresh,
              ),
              if (isSearching)
                SliverToBoxAdapter(
                  child: UniversalSearchOverlay(query: searchQuery),
                ),
              if (showTagFilterBar && !isSearching)
                SliverToBoxAdapter(child: TagFilterBar(onTagLongPress: onTagLongPress)),
              if (!isSearching)
                NoteViewBuilder(
                  onRefresh: onRefresh,
                  onNoteTap: onNoteTap,
                  onNoteLongPress: onNoteLongPress,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
