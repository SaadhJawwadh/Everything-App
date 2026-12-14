import 'package:flutter/material.dart';
import '../../../../core/theme/app_layout.dart';

/// AI summary panel positioned cleanly above the bottom toolbar without overlap.
class NoteAiSummaryPanel extends StatelessWidget {
  final String summary;
  final ColorScheme noteScheme;
  final VoidCallback onClose;
  final VoidCallback onCopy;
  final VoidCallback onAppend;
  final bool floating;

  const NoteAiSummaryPanel({
    super.key,
    required this.summary,
    required this.noteScheme,
    required this.onClose,
    required this.onCopy,
    required this.onAppend,
    this.floating = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final card = Card(
      color: noteScheme.surfaceContainerHigh,
      elevation: 4,
      margin: floating
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 4, 16, 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppLayout.radiusL),
        side: BorderSide(
          color: noteScheme.outlineVariant.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: noteScheme.primary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'AI Summary',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Close summary',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClose,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 120),
              child: SingleChildScrollView(
                child: Text(
                  summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.4,
                    color: noteScheme.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copy'),
                  onPressed: onCopy,
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Append'),
                  onPressed: onAppend,
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (!floating) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
          child: card,
        ),
      );
    }

    return PositionedDirectional(
      start: 16,
      end: 16,
      bottom: 80,
      child: card,
    );
  }
}
