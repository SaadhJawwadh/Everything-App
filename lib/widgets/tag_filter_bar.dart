import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../core/services/app_haptics.dart';
import '../core/ui/app_chip.dart';

class TagFilterBar extends StatefulWidget {
  final Function(String) onTagLongPress;

  const TagFilterBar({super.key, required this.onTagLongPress});

  @override
  State<TagFilterBar> createState() => _TagFilterBarState();
}

class _TagFilterBarState extends State<TagFilterBar> {
  final ScrollController _scrollController = ScrollController();
  bool _fadeLeading = false;
  bool _fadeTrailing = false;
  int _lastItemCount = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollEdges());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _syncScrollEdges() {
    if (!mounted || !_scrollController.hasClients) return;
    _updateScrollEdges(_scrollController.position);
  }

  void _updateScrollEdges(ScrollMetrics metrics) {
    final nextLeading = metrics.pixels > 2.0;
    final nextTrailing = metrics.extentAfter > 2.0;
    if (nextLeading == _fadeLeading && nextTrailing == _fadeTrailing) return;

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollEdges());
    } else {
      if (!mounted) return;
      setState(() {
        _fadeLeading = nextLeading;
        _fadeTrailing = nextTrailing;
      });
    }
  }

  int _resolveTagCount(NoteProvider noteProvider, String tag) {
    if (tag == 'All') {
      final activeFolder = noteProvider.selectedFolder ?? 'Notes';
      if (activeFolder == 'All Notes') {
        return noteProvider.folderCounts['All Notes'] ??
            noteProvider.tagCounts['All'] ??
            0;
      }
      return noteProvider.folderCounts[activeFolder] ??
          (noteProvider.folderCounts.isEmpty
              ? (noteProvider.tagCounts['All'] ?? 0)
              : 0);
    }
    return noteProvider.tagCounts[tag] ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final surfaceColor = Theme.of(context).colorScheme.surface;

    return Consumer<NoteProvider>(
      builder: (context, noteProvider, child) {
        final allTags = noteProvider.allTags;
        final tagColors = noteProvider.tagColors;
        final checklistCount = noteProvider.checklistNotesCount;
        final isChecklistFiltered = noteProvider.filterChecklistsOnly;
        final showChecklistChip = checklistCount > 0;
        final itemCount = allTags.length + (showChecklistChip ? 1 : 0);
        if (itemCount != _lastItemCount) {
          _lastItemCount = itemCount;
          WidgetsBinding.instance.addPostFrameCallback((_) => _syncScrollEdges());
        }

        return Container(
          height: 48,
          margin: const EdgeInsets.only(top: 6, bottom: 2),
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              _updateScrollEdges(notification.metrics);
              return false;
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                _updateScrollEdges(notification.metrics);
                return false;
              },
              child: Stack(
                children: [
                  ListView.builder(
                    controller: _scrollController,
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
                          border = BorderSide(
                            color: colorScheme.secondary,
                            width: 1.5,
                          );
                        } else {
                          bg = colorScheme.secondaryContainer
                              .withValues(alpha: isDark ? 0.45 : 0.65);
                          fg = colorScheme.onSecondaryContainer;
                          border = BorderSide(
                            color: colorScheme.secondary.withValues(alpha: 0.5),
                            width: 1.2,
                          );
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
                              noteProvider
                                  .setFilterChecklistsOnly(!isChecklistFiltered);
                            },
                          ),
                        );
                      }

                      final tagIndex =
                          (showChecklistChip && index > 1) ? index - 1 : index;
                      final tag = allTags[tagIndex];
                      final isSelected = noteProvider.isTagSelected(tag);
                      final tagColorValue = tagColors[tag];
                      final chipColors = AppChip.getTagColors(
                        context,
                        tagColorValue,
                        isSelected: isSelected,
                      );
                      final tagCount = _resolveTagCount(noteProvider, tag);

                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: AppChip(
                          label: tagCount > 0 ? '$tag · $tagCount' : tag,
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
                            widget.onTagLongPress(tag);
                          },
                        ),
                      );
                    },
                  ),
                  if (_fadeLeading)
                    PositionedDirectional(
                      key: const ValueKey('tag_filter_leading_fade'),
                      start: 0,
                      top: 0,
                      bottom: 0,
                      width: 28.0,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: AlignmentDirectional.centerEnd,
                              end: AlignmentDirectional.centerStart,
                              colors: [
                                surfaceColor.withValues(alpha: 0.0),
                                surfaceColor,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_fadeTrailing)
                    PositionedDirectional(
                      key: const ValueKey('tag_filter_trailing_fade'),
                      end: 0,
                      top: 0,
                      bottom: 0,
                      width: 28.0,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: AlignmentDirectional.centerStart,
                              end: AlignmentDirectional.centerEnd,
                              colors: [
                                surfaceColor.withValues(alpha: 0.0),
                                surfaceColor,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
