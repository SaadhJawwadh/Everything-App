import 'dart:async';
import 'package:flutter/material.dart';
import 'package:note_taking_app/core/services/app_haptics.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:animations/animations.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';

import 'package:note_taking_app/screens/home_screen.dart';
import 'package:note_taking_app/features/notes/presentation/screens/note_editor_screen.dart';
import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/ui/expressive_sliver_app_bar.dart';
import 'package:note_taking_app/core/ui/expressive_floating_toolbar.dart';
import 'package:note_taking_app/core/ui/app_card.dart';
import 'package:note_taking_app/core/ui/app_dialog.dart';
import 'package:note_taking_app/core/ui/app_snack_bar.dart';
import 'package:note_taking_app/core/ui/expressive_shape_morph_indicator.dart';

enum FilterType { archived, trash }

class FilteredNotesScreen extends StatefulWidget {
  final FilterType filterType;

  const FilteredNotesScreen({super.key, required this.filterType});

  @override
  State<FilteredNotesScreen> createState() => _FilteredNotesScreenState();
}

class _FilteredNotesScreenState extends State<FilteredNotesScreen> {
  List<Note> displayedNotes = [];
  bool isLoading = true;
  Map<String, int> _tagColors = {};
  final Set<String> _selectedNoteIds = {};

  bool get _isSelectionMode => _selectedNoteIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
      }
    });
    refreshNotes();
  }

  void _toggleSelection(String id) {
    AppHaptics.selectionClick();
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      if (_selectedNoteIds.contains(id)) {
        _selectedNoteIds.remove(id);
      } else {
        _selectedNoteIds.add(id);
      }
    });
  }

  void _clearSelection() {
    AppHaptics.selectionClick();
    setState(() {
      _selectedNoteIds.clear();
    });
  }

  void _selectAll() {
    AppHaptics.selectionClick();
    setState(() {
      _selectedNoteIds.clear();
      for (final n in displayedNotes) {
        _selectedNoteIds.add(n.id);
      }
    });
  }

  Future<void> _bulkRestore() async {
    AppHaptics.mediumImpact();
    final count = _selectedNoteIds.length;
    final idsToRestore = List<String>.from(_selectedNoteIds);
    for (final id in idsToRestore) {
      await NoteRepository.instance.restoreNote(id);
    }
    setState(() => _selectedNoteIds.clear());
    await refreshNotes();
    if (mounted) {
      unawaited(context.read<NoteProvider>().refreshNotes());
      AppSnackBar.showSuccess(
        context,
        message: 'Restored $count note${count == 1 ? "" : "s"}',
      );
    }
  }

  Future<void> _bulkDeletePermanently() async {
    AppHaptics.mediumImpact();
    final count = _selectedNoteIds.length;
    final idsToDelete = List<String>.from(_selectedNoteIds);

    if (!mounted) return;
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete $count Note${count == 1 ? "" : "s"} Permanently?',
      message: 'These notes will be removed forever and cannot be recovered.',
      confirmLabel: 'Delete Forever',
      isDestructive: true,
    );

    if (confirmed == true) {
      for (final id in idsToDelete) {
        await NoteRepository.instance.deleteNote(id);
      }
      setState(() => _selectedNoteIds.clear());
      await refreshNotes();
      if (mounted) {
        unawaited(context.read<NoteProvider>().refreshNotes());
        AppSnackBar.showInfo(
          context,
          icon: Icons.delete_forever_outlined,
          message: 'Permanently deleted $count note${count == 1 ? "" : "s"}',
        );
      }
    }
  }

  Future<void> _bulkUnarchive() async {
    AppHaptics.mediumImpact();
    final count = _selectedNoteIds.length;
    final idsToUnarchive = List<String>.from(_selectedNoteIds);
    for (final id in idsToUnarchive) {
      await NoteRepository.instance.archiveNote(id, false);
    }
    setState(() => _selectedNoteIds.clear());
    await refreshNotes();
    if (mounted) {
      unawaited(context.read<NoteProvider>().refreshNotes());
      AppSnackBar.showSuccess(
        context,
        message: 'Unarchived $count note${count == 1 ? "" : "s"}',
      );
    }
  }

  Future<void> _bulkMoveToTrash() async {
    AppHaptics.mediumImpact();
    final count = _selectedNoteIds.length;
    final idsToTrash = List<String>.from(_selectedNoteIds);
    for (final id in idsToTrash) {
      await NoteRepository.instance.softDeleteNote(id);
    }
    setState(() => _selectedNoteIds.clear());
    await refreshNotes();
    if (mounted) {
      unawaited(context.read<NoteProvider>().refreshNotes());
      AppSnackBar.showInfo(
        context,
        icon: Icons.delete_outline_rounded,
        message: 'Moved $count note${count == 1 ? "" : "s"} to Trash',
      );
    }
  }

  Future refreshNotes() async {
    if (displayedNotes.isEmpty) {
      setState(() => isLoading = true);
    }
    final colors = await NoteRepository.instance.getAllTagColors();
    _tagColors = colors;

    if (widget.filterType == FilterType.archived) {
      displayedNotes = await NoteRepository.instance.readAllNotes(isArchived: true);
      displayedNotes.sort((a, b) => b.dateModified.compareTo(a.dateModified));
    } else {
      displayedNotes = await NoteRepository.instance.readTrashedNotes();
      displayedNotes.sort((a, b) {
        final aDt = a.deletedAt ?? a.dateModified;
        final bDt = b.deletedAt ?? b.dateModified;
        return bDt.compareTo(aDt);
      });
    }

    setState(() => isLoading = false);
  }

  Future<void> _emptyTrash() async {
    if (displayedNotes.isEmpty) return;
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Empty Trash?',
      message: 'Permanently delete all ${displayedNotes.length} notes in Trash? This cannot be undone.',
      confirmLabel: 'Empty Trash',
      isDestructive: true,
    );
    if (confirmed != true) return;
    AppHaptics.heavyImpact();
    await NoteRepository.instance.emptyTrash();
    await refreshNotes();
    if (mounted) {
      unawaited(context.read<NoteProvider>().refreshNotes());
      AppSnackBar.showSuccess(
        context,
        message: 'Trash emptied',
      );
    }
  }

  Widget _buildSelectionToolbar(BuildContext context, ColorScheme colorScheme) {
    return SafeArea(
      key: const ValueKey('filtered_notes_selection_toolbar'),
      top: false,
      child: Center(
        child: ExpressiveFloatingToolbar(
          isVibrant: true,
          mainAxisSize: MainAxisSize.min,
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
          children: widget.filterType == FilterType.trash
              ? [
                  ExpressiveFloatingToolbar.labeledActionButton(
                    icon: Icons.restore_from_trash_outlined,
                    label: 'Restore',
                    color: colorScheme.primary,
                    onPressed: _bulkRestore,
                  ),
                  ExpressiveFloatingToolbar.spacer(),
                  ExpressiveFloatingToolbar.labeledActionButton(
                    icon: Icons.delete_forever_outlined,
                    label: 'Delete Forever',
                    color: colorScheme.error,
                    onPressed: _bulkDeletePermanently,
                  ),
                ]
              : [
                  ExpressiveFloatingToolbar.labeledActionButton(
                    icon: Icons.unarchive_outlined,
                    label: 'Unarchive',
                    color: colorScheme.primary,
                    onPressed: _bulkUnarchive,
                  ),
                  ExpressiveFloatingToolbar.spacer(),
                  ExpressiveFloatingToolbar.labeledActionButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Move to Trash',
                    color: colorScheme.error,
                    onPressed: _bulkMoveToTrash,
                  ),
                ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.filterType == FilterType.archived ? 'Archived' : 'Trash';
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final allSelected = displayedNotes.isNotEmpty &&
        _selectedNoteIds.length == displayedNotes.length;

    return Consumer<SettingsProvider>(builder: (context, settings, child) {
      return PopScope(
        canPop: !_isSelectionMode,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          _clearSelection();
        },
        child: Scaffold(
          body: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  ExpressiveSliverAppBar(
                    leading: _isSelectionMode
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Clear selection',
                            onPressed: _clearSelection,
                          )
                        : null,
                    showBackButton: !_isSelectionMode,
                    titleText: _isSelectionMode ? '${_selectedNoteIds.length} selected' : title,
                    actions: _isSelectionMode
                        ? [
                            IconButton(
                              icon: Icon(allSelected ? Icons.deselect_rounded : Icons.select_all_rounded),
                              tooltip: allSelected ? 'Deselect all' : 'Select all',
                              onPressed: allSelected ? _clearSelection : _selectAll,
                            ),
                          ]
                        : (widget.filterType == FilterType.trash && displayedNotes.isNotEmpty
                            ? [
                                TextButton.icon(
                                  onPressed: _emptyTrash,
                                  icon: Icon(Icons.delete_sweep_outlined, size: 18, color: colorScheme.error),
                                  label: Text('Empty Trash', style: TextStyle(color: colorScheme.error)),
                                ),
                              ]
                            : null),
                  ),
                  if (widget.filterType == FilterType.trash && !isLoading && !_isSelectionMode)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Builder(builder: (ctx) {
                          final isDark = Theme.of(ctx).brightness == Brightness.dark;
                          return AppCard.tonal(
                            color: colorScheme.errorContainer
                                .withValues(alpha: isDark ? 0.20 : 0.52),
                            borderColor: colorScheme.error
                                .withValues(alpha: isDark ? 0.35 : 0.45),
                            borderRadius: AppLayout.radiusL,
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: colorScheme.errorContainer.withValues(alpha: 0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.auto_delete_outlined,
                                    size: 20,
                                    color: colorScheme.error,
                                  ),
                                ),
                                const SizedBox(width: AppLayout.spaceM),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Trash Auto-Purge Active',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: colorScheme.error,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        settings.trashAutoPurgeDays > 0
                                            ? 'Notes in trash are automatically purged after ${settings.trashAutoPurgeDays} days.'
                                            : 'Notes in trash can be restored anytime before permanent deletion.',
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                          fontSize: 13.0,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  if (isLoading)
                    const SliverFillRemaining(
                      child: Center(child: ExpressiveShapeMorphIndicator(size: 44)),
                    )
                  else if (displayedNotes.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              widget.filterType == FilterType.trash
                                  ? Icons.delete_outline
                                  : Icons.archive_outlined,
                              size: 64,
                              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No notes in $title',
                              style: textTheme.bodyLarge?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: AppLayout.shouldReduceMotion(context)
                          ? const Duration(milliseconds: 120)
                          : AppLayout.animFast,
                      curve: AppLayout.curveStrongEaseOut,
                      builder: (context, value, child) => SliverOpacity(
                        opacity: value,
                        sliver: child!,
                      ),
                      child: SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        16.0,
                        16.0,
                        16.0,
                        AppLayout.bottomScrollClearance(context, hasFab: false),
                      ),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final note = displayedNotes[index];
                            final isSelected = _selectedNoteIds.contains(note.id);

                            final cardBg = NoteCard.resolveCardBackground(note, Theme.of(context));
                            final reduceMotion = AppLayout.shouldReduceMotion(context);
                            final cardWidget = Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: OpenContainer<bool>(
                                key: ValueKey('filtered_open_${note.id}'),
                                tappable: false,
                                transitionType: ContainerTransitionType.fadeThrough,
                                transitionDuration: reduceMotion ? Duration.zero : AppLayout.animModal,
                                openElevation: 0,
                                openColor: cardBg,
                                openBuilder: (context, _) => NoteEditorScreen(
                                  note: note,
                                  refreshOnPop: false,
                                ),
                                closedElevation: 0,
                                closedColor: cardBg,
                                closedShape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(AppLayout.radiusL),
                                ),
                                onClosed: (returned) async {
                                  await refreshNotes();
                                  if (context.mounted) {
                                    unawaited(context.read<NoteProvider>().refreshNotes());
                                  }
                                },
                                closedBuilder: (context, openContainer) {
                                  final card = NoteCard(
                                    note: note,
                                    onTap: () {
                                      if (_isSelectionMode) {
                                        _toggleSelection(note.id);
                                      } else {
                                        openContainer();
                                      }
                                    },
                                    tagColors: _tagColors,
                                    isSelected: isSelected,
                                    onLongPress: () {
                                      _toggleSelection(note.id);
                                    },
                                  );
                                  if (widget.filterType == FilterType.trash &&
                                      settings.trashAutoPurgeDays > 0 &&
                                      note.deletedAt != null) {
                                    final daysElapsed = DateTime.now().difference(note.deletedAt!).inDays;
                                    final remaining = (settings.trashAutoPurgeDays - daysElapsed).clamp(0, settings.trashAutoPurgeDays);
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        card,
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                                          child: Row(
                                            children: [
                                              Icon(Icons.schedule_rounded, size: 14, color: colorScheme.error),
                                              const SizedBox(width: 4),
                                              Text(
                                                remaining == 0 ? 'Purges soon' : 'Purges in $remaining day${remaining == 1 ? "" : "s"}',
                                                style: textTheme.labelSmall?.copyWith(color: colorScheme.error),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  }
                                  return card;
                                },
                              ),
                            );
                            if (reduceMotion) {
                              return KeyedSubtree(key: ValueKey(note.id), child: cardWidget);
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
                                  child: cardWidget,
                                ),
                              ),
                            );
                          },
                          childCount: displayedNotes.length,
                        ),
                      ),
                    ),
                    ),
                ],
              ),
              PositionedDirectional(
                bottom: MediaQuery.paddingOf(context).bottom + 20,
                start: 0,
                end: 0,
                child: AnimatedSwitcher(
                  duration: AppLayout.shouldReduceMotion(context) ? Duration.zero : AppLayout.animFast,
                  switchInCurve: AppLayout.curveStrongEaseOut,
                  switchOutCurve: AppLayout.curveEmphasizedAccelerate,
                  transitionBuilder: (child, animation) {
                    if (AppLayout.shouldReduceMotion(context)) {
                      return FadeTransition(opacity: animation, child: child);
                    }
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.0, 1.0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    );
                  },
                  child: _isSelectionMode
                      ? _buildSelectionToolbar(context, colorScheme)
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
