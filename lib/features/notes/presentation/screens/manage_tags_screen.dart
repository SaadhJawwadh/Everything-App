import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/core/services/app_haptics.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/ui/app_card.dart';
import 'package:note_taking_app/core/ui/app_dialog.dart';
import 'package:note_taking_app/core/ui/expressive_sliver_app_bar.dart';
import 'package:note_taking_app/core/ui/expressive_shape_morph_indicator.dart';

class ManageTagsScreen extends StatefulWidget {
  const ManageTagsScreen({super.key});

  @override
  State<ManageTagsScreen> createState() => _ManageTagsScreenState();
}

class _ManageTagsScreenState extends State<ManageTagsScreen> {
  List<String> _tags = [];
  Map<String, int> _tagColors = {};
  Map<String, int> _tagCounts = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTags();
  }

  Future<void> _loadTags() async {
    if (_tags.isEmpty) {
      setState(() => _isLoading = true);
    }
    final tags = await NoteRepository.instance.getAllTags();
    final col = await NoteRepository.instance.getAllTagColors();
    final counts = await NoteRepository.instance.getTagCounts();
    setState(() {
      _tags = tags;
      _tagColors = col;
      _tagCounts = counts;
      _isLoading = false;
    });
  }

  Future<void> _createTag() async {
    final controller = TextEditingController();
    int selectedColor = 0;

    await AppDialog.show(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AppDialog(
            title: 'Create Tag',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(labelText: 'Tag Name'),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                const Text('Tag Color'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: AppTheme.noteColors.map((c) {
                    final isSystem = c.toARGB32() == 0;
                    final isSelected = !isSystem && selectedColor == c.toARGB32();
                    return InkWell(
                      onTap: () {
                        AppHaptics.selectionClick();
                        if (isSystem) {
                          final nonZero = AppTheme.noteColors.where((col) => col.toARGB32() != 0).toList();
                          setDialogState(() => selectedColor = (nonZero..shuffle()).first.toARGB32());
                        } else {
                          setDialogState(() => selectedColor = c.toARGB32());
                        }
                      },
                      borderRadius: BorderRadius.circular(24),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isSystem
                                  ? Theme.of(dialogContext).colorScheme.surfaceContainerHigh
                                  : c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? Theme.of(dialogContext).colorScheme.primary
                                    : Theme.of(dialogContext).colorScheme.outlineVariant,
                                width: isSelected ? 3 : 1,
                              ),
                            ),
                            child: isSystem
                                ? const Icon(Icons.shuffle, size: 16)
                                : (isSelected
                                    ? Icon(
                                        Icons.check,
                                        size: 18,
                                        color: c.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                                      )
                                    : null),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            cancelLabel: 'Cancel',
            confirmLabel: 'Create',
            onCancel: () => Navigator.pop(dialogContext),
            onConfirm: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                await context.read<NoteProvider>().createTag(
                      name,
                      color: selectedColor == 0 ? 0xFF607D8B : selectedColor,
                    );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                await _loadTags();
              }
            },
          );
        },
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _editTag(String tag) async {
    final controller = TextEditingController(text: tag);
    int selectedColor = _tagColors[tag] ?? 0;

    await AppDialog.show(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialogState) {
        return AppDialog(
          title: 'Edit Tag',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(labelText: 'Tag Name'),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              const Text('Tag Color'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: AppTheme.noteColors.map((c) {
                  final bool isSystem = c.toARGB32() == 0;
                  final bool isSelected = !isSystem && selectedColor == c.toARGB32();
                  return GestureDetector(
                    onTap: () {
                      AppHaptics.selectionClick();
                      if (isSystem) {
                        final nonZeroColors = AppTheme.noteColors.where((color) => color.toARGB32() != 0).toList();
                        final randomColor = (nonZeroColors..shuffle()).first;
                        setDialogState(() => selectedColor = randomColor.toARGB32());
                      } else {
                        setDialogState(() => selectedColor = c.toARGB32());
                      }
                    },
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: AnimatedContainer(
                          duration: AppLayout.shouldReduceMotion(dialogContext)
                              ? Duration.zero
                              : AppLayout.animShort,
                          curve: AppLayout.curveStrongEaseOut,
                          width: isSelected ? 36 : 32,
                          height: isSelected ? 36 : 32,
                          decoration: BoxDecoration(
                            color: isSystem
                                ? Theme.of(dialogContext).colorScheme.surfaceContainerHigh
                                : c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? Theme.of(dialogContext).colorScheme.primary
                                  : Theme.of(dialogContext).colorScheme.outlineVariant,
                              width: isSelected ? 3 : 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: c.withValues(alpha: 0.4),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: isSystem
                              ? const Icon(Icons.shuffle, size: 16)
                              : (isSelected
                                  ? Icon(Icons.check,
                                      size: 18,
                                      color: c.computeLuminance() > 0.5
                                          ? Colors.black
                                          : Colors.white)
                                  : null),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          cancelLabel: 'Cancel',
          confirmLabel: 'Save',
          onCancel: () => Navigator.pop(dialogContext),
          onConfirm: () async {
            final newName = controller.text.trim();
            if (newName.isNotEmpty) {
              if (newName != tag) {
                await NoteRepository.instance.renameTag(tag, newName);
              }
              if (selectedColor != (_tagColors[tag] ?? 0)) {
                await NoteRepository.instance.setTagColor(newName, selectedColor);
              }
              AppHaptics.mediumImpact();
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
              await _loadTags();
              if (mounted) {
                await context.read<NoteProvider>().handleTagRenamed(tag, newName);
              }
            }
          },
        );
      }),
    );
  }

  Future<void> _deleteTag(String tag) async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete Tag?',
      message: 'Are you sure you want to delete "$tag"? This will remove the tag from all notes.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );

    if (confirmed == true) {
      AppHaptics.mediumImpact();
      await NoteRepository.instance.deleteTag(tag);
      await _loadTags();
      if (mounted) {
        await context.read<NoteProvider>().refreshNotes();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: AnimationLimiter(
        child: CustomScrollView(
          slivers: [
            ExpressiveSliverAppBar(
              titleText: 'Manage Tags',
              showBackButton: true,
              actions: [
                IconButton(
                  icon: const Icon(Icons.add_rounded),
                  tooltip: 'Create tag',
                  onPressed: _createTag,
                ),
              ],
            ),
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(child: ExpressiveShapeMorphIndicator(size: 44)),
              )
            else if (_tags.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'No tags found',
                        style: textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: _createTag,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create Tag'),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final tag = _tags[index];
                      final tagColorValue = _tagColors[tag];
                      final tagColor =
                          tagColorValue != null && tagColorValue != 0
                              ? Color(tagColorValue)
                              : null;
                      final count = _tagCounts[tag] ?? 0;
                      final isFirst = index == 0;
                      final isLast = index == _tags.length - 1;
                      final connectedRadius = BorderRadius.vertical(
                        top: Radius.circular(isFirst ? AppLayout.radiusL : 4),
                        bottom: Radius.circular(isLast ? AppLayout.radiusL : 4),
                      );

                      final reduceMotion = AppLayout.shouldReduceMotion(context);
                      final tagCard = Semantics(
                        label: 'Tag: $tag, $count notes',
                        child: Padding(
                          padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
                          child: AppCard(
                            borderRadiusGeometry: connectedRadius,
                            backgroundColor: colorScheme.surfaceContainerLow,
                            padding: EdgeInsets.zero,
                            onTap: () {
                              context.read<NoteProvider>().setTag(tag);
                              Navigator.pop(context);
                            },
                            child: ListTile(
                              leading: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: tagColor ?? colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              title: Text(tag),
                              subtitle: Text(
                                '$count note${count == 1 ? '' : 's'}',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    tooltip: 'Edit',
                                    onPressed: () => _editTag(tag),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    tooltip: 'Delete',
                                    onPressed: () => _deleteTag(tag),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                      if (reduceMotion) {
                        return tagCard;
                      }
                      return AnimationConfiguration.staggeredList(
                        position: index.clamp(0, 8),
                        duration: AppLayout.animShort,
                        child: SlideAnimation(
                          verticalOffset: 16.0,
                          curve: AppLayout.curveStrongEaseOut,
                          child: FadeInAnimation(
                            curve: AppLayout.curveStrongEaseOut,
                            child: tagCard,
                          ),
                        ),
                      );
                    },
                    childCount: _tags.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
