import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../utils/rich_text_utils.dart';
import '../../data/note_repository.dart';

/// Displays local saved snapshots for a note and restores any selected revision.
class NoteVersionHistorySheet {
  static Future<NoteVersion?> show(
    BuildContext context, {
    required String noteId,
  }) {
    return AppBottomSheet.show<NoteVersion>(
      context: context,
      title: 'Version History',
      isScrollControlled: true,
      child: _NoteVersionHistoryBody(noteId: noteId),
    );
  }
}

class _NoteVersionHistoryBody extends StatefulWidget {
  final String noteId;

  const _NoteVersionHistoryBody({required this.noteId});

  @override
  State<_NoteVersionHistoryBody> createState() => _NoteVersionHistoryBodyState();
}

class _NoteVersionHistoryBodyState extends State<_NoteVersionHistoryBody> {
  late Future<List<NoteVersion>> _versionsFuture;

  @override
  void initState() {
    super.initState();
    _versionsFuture = NoteRepository.instance.getNoteVersions(widget.noteId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat('MMM d, yyyy · h:mm a');

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.65,
      ),
      child: FutureBuilder<List<NoteVersion>>(
        future: _versionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 160,
              child: Center(child: ExpressiveShapeMorphIndicator(size: 36)),
            );
          }
          final versions = snapshot.data ?? const [];
          if (versions.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: 40,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No saved snapshots yet',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Snapshots are captured automatically on major saves so you can roll back anytime.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            shrinkWrap: true,
            physics: const BouncingScrollPhysics(),
            itemCount: versions.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final v = versions[index];
              final preview = RichTextUtils.contentToPlainText(v.content, maxLines: 3);
              final isFirst = index == 0;
              final isLast = index == versions.length - 1;
              final groupPos = versions.length == 1
                  ? AppCardGroupPosition.single
                  : isFirst
                      ? AppCardGroupPosition.first
                      : isLast
                          ? AppCardGroupPosition.last
                          : AppCardGroupPosition.middle;

              return AppCard(
                groupPosition: groupPos,
                backgroundColor: colorScheme.surfaceContainerLow,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.history_toggle_off_rounded, size: 16, color: colorScheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            dateFmt.format(v.savedAt),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 40),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          onPressed: () async {
                            final confirmed = await AppDialog.showConfirm(
                              context: context,
                              title: 'Restore Version?',
                              message: 'Restore note content from ${dateFmt.format(v.savedAt)}? Your current content will be saved as a snapshot first.',
                              confirmLabel: 'Restore',
                            );
                            if (confirmed == true && context.mounted) {
                              AppHaptics.mediumImpact();
                              Navigator.pop(context, v);
                            }
                          },
                          child: const Text('Restore'),
                        ),
                      ],
                    ),
                    if (v.title.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        v.title.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                    if (preview.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        preview.trim(),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
