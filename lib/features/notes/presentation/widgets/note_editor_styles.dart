import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../../../../core/theme/app_layout.dart';

/// Standard typography and block formatting styles for FlutterQuill in NoteEditorScreen.
class NoteEditorStyles {
  static DefaultStyles build({
    required ThemeData theme,
    required ColorScheme noteScheme,
  }) {
    return DefaultStyles(
      inlineCode: InlineCodeStyle(
        style: TextStyle(
          color: noteScheme.onSurface,
          backgroundColor: noteScheme.onSurface.withValues(alpha: 0.15),
          fontFamily: 'monospace',
        ),
      ),
      h1: DefaultTextBlockStyle(
        theme.textTheme.headlineMedium!.copyWith(
          color: noteScheme.onSurface,
          fontSize: 26,
          height: 1.24,
          fontWeight: FontWeight.bold,
        ),
        const HorizontalSpacing(0, 0),
        const VerticalSpacing(16, 4),
        const VerticalSpacing(0, 0),
        null,
      ),
      h2: DefaultTextBlockStyle(
        theme.textTheme.headlineSmall!.copyWith(
          color: noteScheme.onSurface,
          fontSize: 22,
          height: 1.28,
          fontWeight: FontWeight.w700,
        ),
        const HorizontalSpacing(0, 0),
        const VerticalSpacing(14, 2),
        const VerticalSpacing(0, 0),
        null,
      ),
      h3: DefaultTextBlockStyle(
        theme.textTheme.titleLarge!.copyWith(
          color: noteScheme.onSurface,
          fontSize: 19,
          height: 1.32,
          fontWeight: FontWeight.w600,
        ),
        const HorizontalSpacing(0, 0),
        const VerticalSpacing(12, 2),
        const VerticalSpacing(0, 0),
        null,
      ),
      paragraph: DefaultTextBlockStyle(
        theme.textTheme.bodyLarge!.copyWith(
          color: noteScheme.onSurface,
          fontSize: 16,
          height: 1.55,
        ),
        const HorizontalSpacing(0, 0),
        const VerticalSpacing(4, 4),
        const VerticalSpacing(0, 0),
        null,
      ),
      quote: DefaultTextBlockStyle(
        theme.textTheme.bodyLarge!.copyWith(
          color: noteScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
          fontSize: 16,
          height: 1.5,
        ),
        const HorizontalSpacing(16, 0),
        const VerticalSpacing(8, 8),
        const VerticalSpacing(0, 0),
        BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(
              width: 4,
              color: noteScheme.primary,
            ),
          ),
        ),
      ),
      code: DefaultTextBlockStyle(
        TextStyle(
          color: noteScheme.onSurface,
          fontFamily: 'monospace',
          fontSize: 13.5,
          height: 1.4,
        ),
        const HorizontalSpacing(12, 12),
        const VerticalSpacing(8, 8),
        const VerticalSpacing(0, 0),
        BoxDecoration(
          color: noteScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppLayout.radiusM),
          border: Border.all(
            color: noteScheme.outlineVariant.withValues(alpha: 0.4),
            width: 1.0,
          ),
        ),
      ),
    );
  }
}
