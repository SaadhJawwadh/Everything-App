import 'dart:collection';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_quill/flutter_quill.dart';
import '../../../../data/note_model.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../widgets/home/universal_search_overlay.dart';
import '../../../../utils/quill_checklist_helper.dart';
import '../../../../utils/rich_text_utils.dart';
import '../../providers/note_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/app_localizations.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Map<String, int>? tagColors;
  final bool isSelected;
  final void Function(int lineIndex, String text)? onChecklistTap;
  final bool isListView;

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    this.onLongPress,
    this.tagColors,
    this.isSelected = false,
    this.onChecklistTap,
    this.isListView = false,
  });

  static final RegExp _checkedFallbackRegex = RegExp(r'"list"\s*:\s*"checked"');
  static final RegExp _uncheckedFallbackRegex = RegExp(r'"list"\s*:\s*"unchecked"');

  static final LinkedHashMap<String, ({List<ChecklistItemData> items, int checked, int unchecked})>
      _checklistCache = LinkedHashMap();

  /// Resolves the exact card background color so [OpenContainer.closedColor]
  /// matches [NoteCard] without surface flashes during expansion.
  static Color resolveCardBackground(Note note, ThemeData theme) {
    if (note.color == 0) {
      return theme.colorScheme.surface == Colors.black
          ? theme.colorScheme.surfaceContainerLow
          : theme.colorScheme.surface;
    }
    return AppTheme.cachedSeedScheme(note.color, theme.brightness).surfaceContainer;
  }

  static ({List<ChecklistItemData> items, int checked, int unchecked}) _getCachedChecklist(Note note) {
    final key = '${note.id}_${note.dateModified.microsecondsSinceEpoch}_${note.content.length}_${note.content.hashCode}';
    final cached = _checklistCache.remove(key);
    if (cached != null) {
      _checklistCache[key] = cached; // refresh LRU order
      return cached;
    }

    List<ChecklistItemData> checklistItems = const [];
    int checkedCount = 0;
    int uncheckedCount = 0;
    try {
      final delta = RichTextUtils.contentToDelta(note.content);
      final doc = Document.fromDelta(delta);
      checklistItems = QuillChecklistHelper.extractChecklistData(doc);
      checkedCount = checklistItems.where((i) => i.isDone).length;
      uncheckedCount = checklistItems.where((i) => !i.isDone).length;
    } catch (_) {
      checkedCount = _checkedFallbackRegex.allMatches(note.content).length;
      uncheckedCount = _uncheckedFallbackRegex.allMatches(note.content).length;
    }

    final entry = (items: checklistItems, checked: checkedCount, unchecked: uncheckedCount);
    if (_checklistCache.length >= 200) {
      _checklistCache.remove(_checklistCache.keys.first);
    }
    _checklistCache[key] = entry;
    return entry;
  }

  @override
  Widget build(BuildContext context) {
    final isSystemDefault = note.color == 0;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final ColorScheme cardScheme;
    final Color backgroundColor;
    final Color borderColor;

    if (isSystemDefault) {
      cardScheme = theme.colorScheme;
      final isOled = cardScheme.surface == Colors.black;
      backgroundColor =
          isOled ? cardScheme.surfaceContainerLow : cardScheme.surface;
      borderColor = cardScheme.outlineVariant.withValues(
        alpha: isOled ? 0.45 : 0.30,
      );
    } else {
      cardScheme = AppTheme.cachedSeedScheme(note.color, theme.brightness);
      backgroundColor = cardScheme.surfaceContainer;
      borderColor = cardScheme.outlineVariant.withValues(alpha: 0.45);
    }
    final activeAccentColor =
        isSelected ? theme.colorScheme.primary : cardScheme.primary;
    final cardOnSurface =
        isSelected ? theme.colorScheme.onPrimaryContainer : cardScheme.onSurface;
    final cardOnSurfaceVariant = isSelected
        ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.85)
        : cardScheme.onSurfaceVariant;

    final searchQuery = context.select<NoteProvider, String>((p) => p.searchQuery);

    List<ChecklistItemData> checklistItems = const [];
    int checkedCount = 0;
    int uncheckedCount = 0;
    if (!note.isLocked &&
        (note.content.contains('"checked"') ||
            note.content.contains('"unchecked"') ||
            note.content.contains('- [ ]') ||
            note.content.contains('- [x]') ||
            note.content.contains('- [X]'))) {
      final parsed = _getCachedChecklist(note);
      checklistItems = parsed.items;
      checkedCount = parsed.checked;
      uncheckedCount = parsed.unchecked;
    }
    final totalChecklistItems = checkedCount + uncheckedCount;
    final hasLeadingHeader = note.title.isNotEmpty || (!note.isLocked && note.imagePath != null);

    // 14dp card padding in 2-col grid preserves clean M3 breathing room while
    // expanding horizontal reading width for multi-line checklist items.
    final cardPadding = isListView
        ? AppLayout.paddingAllL
        : const EdgeInsets.all(AppLayout.spaceM + (AppLayout.spaceXS / 2));

    return Material(
      color: isSelected ? theme.colorScheme.primaryContainer : backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppLayout.radiusL),
        side: BorderSide(
          color: isSelected ? theme.colorScheme.primary : borderColor,
          width: isSelected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashFactory: InkSparkle.splashFactory,
        onTap: () {
          AppHaptics.lightImpact();
          onTap();
        },
        onLongPress: onLongPress != null
            ? () {
                AppHaptics.mediumImpact();
                onLongPress!();
              }
            : null,
        child: Padding(
          padding: cardPadding,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (note.title.isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: HighlightedText(
                            text: note.title,
                            query: searchQuery,
                            style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: cardOnSurface,
                                ) ??
                                TextStyle(color: cardOnSurface),
                            highlightStyle: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: activeAccentColor,
                                ) ??
                                TextStyle(color: activeAccentColor),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (note.isPinned)
                          Padding(
                            padding: EdgeInsetsDirectional.only(
                              start: AppLayout.spaceS,
                              end: isSelected ? 22.0 : 0.0,
                            ),
                            child: Icon(
                              Icons.push_pin,
                              size: AppLayout.iconS,
                              color: activeAccentColor,
                            ),
                          )
                        else if (isSelected)
                          const SizedBox(width: 22.0),
                      ],
                    ),
                  if (note.isLocked) ...[
                    const SizedBox(height: AppLayout.spaceS),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: AppLayout.iconS,
                          color: cardOnSurfaceVariant,
                        ),
                        const SizedBox(width: AppLayout.spaceXS),
                        Flexible(
                          child: Text(
                            l10n?.lockedNote ?? 'Locked note',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontFamily: AppTheme.fontGoogleSansFlex,
                              fontFamilyFallback: AppTheme.fontFallbacks,
                              fontSize: 13.0,
                              fontWeight: FontWeight.w500,
                              color: cardOnSurfaceVariant,
                              fontVariations: AppTheme.buildFontVariations(
                                size: 13.0,
                                brightness: theme.brightness,
                                weight: 500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!note.isLocked && note.imagePath != null) ...[
                    const SizedBox(height: AppLayout.spaceM),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      child: Image.file(
                        File(note.imagePath!),
                        semanticLabel: 'Note attachment preview',
                        cacheWidth: 400,
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (c, e, s) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                  if (!note.isLocked && totalChecklistItems > 0) ...[
                    if (hasLeadingHeader) const SizedBox(height: AppLayout.spaceS),
                    if (checkedCount < totalChecklistItems) ...[
                      _ChecklistProgressHeader(
                        checkedCount: checkedCount,
                        totalCount: totalChecklistItems,
                        cardScheme: cardScheme,
                        activeAccentColor: activeAccentColor,
                        isSelected: isSelected,
                      ),
                      const SizedBox(height: AppLayout.spaceS),
                    ],
                    ..._buildChecklistPreview(
                      context,
                      theme,
                      cardScheme,
                      searchQuery,
                      checklistItems,
                      cardOnSurface: cardOnSurface,
                      cardOnSurfaceVariant: cardOnSurfaceVariant,
                      activeAccentColor: activeAccentColor,
                    ),
                  ] else if (!note.isLocked &&
                      ((note.previewText?.isNotEmpty ?? false) || note.content.isNotEmpty))
                    Flexible(
                      child: HighlightedText(
                        text: note.previewText ?? '...',
                        query: searchQuery,
                        style: theme.textTheme.bodyMedium?.copyWith(color: cardOnSurfaceVariant) ??
                            TextStyle(color: cardOnSurfaceVariant),
                        highlightStyle: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: activeAccentColor,
                            ) ??
                            TextStyle(color: activeAccentColor),
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (note.tags.isNotEmpty) ...[
                    const SizedBox(height: AppLayout.spaceM),
                    Wrap(
                      spacing: AppLayout.spaceXS + 2,
                      runSpacing: AppLayout.spaceXS + 2,
                      children: [
                        ...note.tags.take(3).map((tag) {
                          final colorVal = tagColors?[tag];
                          Color bg;
                          Color fg;
                          Color chipBorder;
                          if (isSelected) {
                            bg = theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.14);
                            fg = theme.colorScheme.onPrimaryContainer;
                            chipBorder = theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.25);
                          } else if (colorVal != null && colorVal != 0) {
                            final scheme = AppTheme.cachedSeedScheme(colorVal, theme.brightness);
                            bg = scheme.primaryContainer.withValues(alpha: isDark ? 0.55 : 0.72);
                            fg = scheme.onPrimaryContainer;
                            chipBorder = scheme.primary.withValues(alpha: isDark ? 0.35 : 0.28);
                          } else {
                            bg = cardScheme.secondaryContainer.withValues(alpha: isDark ? 0.45 : 0.65);
                            fg = cardScheme.onSecondaryContainer;
                            chipBorder = cardScheme.outlineVariant.withValues(alpha: 0.35);
                          }
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 3.0),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                              border: Border.all(color: chipBorder, width: 0.8),
                            ),
                            child: Text(
                              tag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontFamily: AppTheme.fontGoogleSansFlex,
                                fontFamilyFallback: AppTheme.fontFallbacks,
                                fontSize: 11.5,
                                color: fg,
                                fontWeight: FontWeight.w600,
                                fontVariations: AppTheme.buildFontVariations(
                                  size: 11.5,
                                  brightness: theme.brightness,
                                  weight: 600,
                                  round: 50.0,
                                ),
                              ),
                            ),
                          );
                        }),
                        if (note.tags.length > 3)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 3.0),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.12)
                                  : cardScheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.80 : 0.90),
                              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                              border: Border.all(
                                color: isSelected
                                    ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.22)
                                    : cardScheme.outlineVariant.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              '+${note.tags.length - 3}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontFamily: AppTheme.fontGoogleSansFlex,
                                fontFamilyFallback: AppTheme.fontFallbacks,
                                fontSize: 11.5,
                                color: cardOnSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [FontFeature.tabularFigures()],
                                fontVariations: AppTheme.buildFontVariations(
                                  size: 11.5,
                                  brightness: theme.brightness,
                                  weight: 600,
                                  round: 50.0,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
              if (isSelected)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      shape: BoxShape.circle,
                      boxShadow: AppLayout.softShadow(context),
                    ),
                    child: Icon(
                      Icons.check_circle,
                      color: theme.colorScheme.primary,
                      size: 22,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildChecklistPreview(
    BuildContext context,
    ThemeData theme,
    ColorScheme cardScheme,
    String searchQuery,
    List<ChecklistItemData> items, {
    required Color cardOnSurface,
    required Color cardOnSurfaceVariant,
    required Color activeAccentColor,
  }) {
    try {
      if (items.isEmpty) {
        if ((note.previewText?.isNotEmpty ?? false) || note.content.isNotEmpty) {
          return [
            Flexible(
              child: HighlightedText(
                text: note.previewText ?? '...',
                query: searchQuery,
                style: theme.textTheme.bodyMedium?.copyWith(color: cardOnSurfaceVariant) ??
                    TextStyle(color: cardOnSurfaceVariant),
                highlightStyle: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: activeAccentColor,
                    ) ??
                    TextStyle(color: activeAccentColor),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ];
        }
        return const [];
      }

      // Exclude completed items from the card preview to keep focus on actionable tasks
      final pendingItems = items.where((i) => !i.isDone).toList();
      final completedItems = items.where((i) => i.isDone).toList();
      final isDark = theme.brightness == Brightness.dark;

      if (pendingItems.isEmpty) {
        if (completedItems.isNotEmpty) {
          final successColor = theme.extension<AppSemanticColors>()?.success ??
              (isDark ? AppSemanticColors.dark.success : AppSemanticColors.light.success);
          final badgeBg = isSelected
              ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.14)
              : successColor.withValues(alpha: isDark ? 0.16 : 0.11);
          final badgeBorder = isSelected
              ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.28)
              : successColor.withValues(alpha: isDark ? 0.34 : 0.26);
          final badgeFg = isSelected ? theme.colorScheme.onPrimaryContainer : successColor;

          return [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppLayout.spaceM,
                vertical: AppLayout.spaceS,
              ),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
                border: Border.all(color: badgeBorder, width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: badgeFg,
                  ),
                  const SizedBox(width: AppLayout.spaceS),
                  Flexible(
                    child: Text(
                      AppLocalizations.of(context)?.allTasksCompleted(completedItems.length) ??
                          (completedItems.length == 1
                              ? '1 task completed'
                              : 'All ${completedItems.length} tasks completed'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFamily: AppTheme.fontGoogleSansFlex,
                        fontFamilyFallback: AppTheme.fontFallbacks,
                        fontSize: 12.5,
                        color: badgeFg,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontVariations: AppTheme.buildFontVariations(
                          size: 12.5,
                          brightness: theme.brightness,
                          weight: 600,
                          round: 50.0,
                        ),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ];
        }
        return const [];
      }

      // Show up to 4 items in spacious list view, 3 in compact masonry grid
      final maxPreviewCount = isListView ? 4 : 3;
      final previewItems = pendingItems.take(maxPreviewCount).toList();
      final remainingCount = pendingItems.length - previewItems.length;

      return [
        for (int i = 0; i < previewItems.length; i++) ...[
          if (i > 0) const SizedBox(height: 3.0),
          _ChecklistPreviewRow(
            key: ValueKey('cl_${note.id}_${previewItems[i].lineIndex}_${previewItems[i].text.hashCode}'),
            item: previewItems[i],
            searchQuery: searchQuery,
            isFirst: i == 0,
            isLast: i == previewItems.length - 1,
            isListView: isListView,
            isSelected: isSelected,
            cardScheme: cardScheme,
            cardOnSurface: cardOnSurface,
            cardOnSurfaceVariant: cardOnSurfaceVariant,
            activeAccentColor: activeAccentColor,
            onToggle: onChecklistTap != null
                ? () => onChecklistTap!(previewItems[i].lineIndex, previewItems[i].text)
                : null,
            onFallbackTap: onTap,
          ),
        ],
        if (remainingCount > 0) ...[
          const SizedBox(height: AppLayout.spaceS),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppLayout.spaceS + 2,
              vertical: AppLayout.spaceXS,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.12)
                  : cardScheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.65 : 0.80),
              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
              border: Border.all(
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.22)
                    : cardScheme.outlineVariant.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.more_horiz_rounded,
                  size: 14,
                  color: cardOnSurfaceVariant,
                ),
                const SizedBox(width: AppLayout.spaceXS),
                Flexible(
                  child: Text(
                    AppLocalizations.of(context)?.moreItems(remainingCount) ??
                        '+$remainingCount more items',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontFamily: AppTheme.fontGoogleSansFlex,
                      fontFamilyFallback: AppTheme.fontFallbacks,
                      fontSize: 12.0,
                      color: cardOnSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontVariations: AppTheme.buildFontVariations(
                        size: 12.0,
                        brightness: theme.brightness,
                        weight: 600,
                        round: 50.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ];
    } catch (_) {
      return [
        if ((note.previewText?.isNotEmpty ?? false) || note.content.isNotEmpty)
          Flexible(
            child: HighlightedText(
              text: note.previewText ?? '...',
              query: searchQuery,
              style: theme.textTheme.bodyMedium?.copyWith(color: cardOnSurfaceVariant) ??
                  TextStyle(color: cardOnSurfaceVariant),
              highlightStyle: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: activeAccentColor,
                  ) ??
                  TextStyle(color: activeAccentColor),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ];
    }
  }
}

/// Compact M3 Expressive checklist progress header featuring a tonal count pill,
/// optional tabular completion percentage, and an animated rounded linear progress bar.
class _ChecklistProgressHeader extends StatelessWidget {
  final int checkedCount;
  final int totalCount;
  final ColorScheme cardScheme;
  final Color activeAccentColor;
  final bool isSelected;

  const _ChecklistProgressHeader({
    required this.checkedCount,
    required this.totalCount,
    required this.cardScheme,
    required this.activeAccentColor,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final doneLabel = AppLocalizations.of(context)?.done ?? 'Done';

    final progress = totalCount > 0 ? (checkedCount / totalCount).clamp(0.0, 1.0) : 0.0;
    final percent = (progress * 100).round();

    final pillBg = isSelected
        ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.12)
        : cardScheme.primaryContainer.withValues(alpha: isDark ? 0.42 : 0.60);
    final pillBorder = isSelected
        ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.24)
        : cardScheme.primary.withValues(alpha: isDark ? 0.30 : 0.24);
    final pillFg = isSelected
        ? theme.colorScheme.onPrimaryContainer
        : cardScheme.onPrimaryContainer;
    final percentFg = isSelected
        ? theme.colorScheme.onPrimaryContainer
        : activeAccentColor;
    final trackColor = isSelected
        ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.16)
        : cardScheme.onSurface.withValues(alpha: isDark ? 0.14 : 0.10);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceS,
                  vertical: 3.0,
                ),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                  border: Border.all(color: pillBorder, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      size: 14,
                      color: pillFg,
                    ),
                    const SizedBox(width: AppLayout.spaceXS),
                    Flexible(
                      child: Text(
                        '$checkedCount/$totalCount $doneLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontFamily: AppTheme.fontGoogleSansFlex,
                          fontFamilyFallback: AppTheme.fontFallbacks,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: pillFg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontVariations: AppTheme.buildFontVariations(
                            size: 11.5,
                            brightness: theme.brightness,
                            weight: 600,
                            round: 50.0,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (checkedCount > 0) ...[
              const SizedBox(width: AppLayout.spaceXS),
              Text(
                '$percent%',
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontFamily: AppTheme.fontGoogleSansFlex,
                  fontFamilyFallback: AppTheme.fontFallbacks,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: percentFg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontVariations: AppTheme.buildFontVariations(
                    size: 11.5,
                    brightness: theme.brightness,
                    weight: 700,
                    round: 50.0,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppLayout.spaceXS + 2),
        Semantics(
          label: '$percent%',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
            child: SizedBox(
              height: 5.0,
              width: double.infinity,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: progress, end: progress),
                duration: reduceMotion ? Duration.zero : AppLayout.animDefault,
                curve: AppLayout.curveEmphasizedDecelerate,
                builder: (context, animatedProgress, _) {
                  // Ensure tiny non-zero ratios (e.g. 1/50) remain perceptibly visible
                  final fillFactor =
                      animatedProgress > 0 ? animatedProgress.clamp(0.06, 1.0) : 0.0;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: trackColor),
                      if (fillFactor > 0)
                        FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: fillFactor,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: activeAccentColor,
                              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Interactive connected checklist preview row with >=48dp touch ergonomics,
/// 2-line readable label typography, M3 rounded checkbox visual, and instant
/// optimistic toggle feedback.
class _ChecklistPreviewRow extends StatefulWidget {
  final ChecklistItemData item;
  final String searchQuery;
  final bool isFirst;
  final bool isLast;
  final bool isListView;
  final bool isSelected;
  final ColorScheme cardScheme;
  final Color cardOnSurface;
  final Color cardOnSurfaceVariant;
  final Color activeAccentColor;
  final VoidCallback? onToggle;
  final VoidCallback onFallbackTap;

  const _ChecklistPreviewRow({
    super.key,
    required this.item,
    required this.searchQuery,
    required this.isFirst,
    required this.isLast,
    required this.isListView,
    required this.isSelected,
    required this.cardScheme,
    required this.cardOnSurface,
    required this.cardOnSurfaceVariant,
    required this.activeAccentColor,
    required this.onToggle,
    required this.onFallbackTap,
  });

  @override
  State<_ChecklistPreviewRow> createState() => _ChecklistPreviewRowState();
}

class _ChecklistPreviewRowState extends State<_ChecklistPreviewRow> {
  late bool _isChecked;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _isChecked = widget.item.isDone;
  }

  @override
  void didUpdateWidget(covariant _ChecklistPreviewRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.isDone != widget.item.isDone ||
        oldWidget.item.lineIndex != widget.item.lineIndex ||
        oldWidget.item.text != widget.item.text) {
      _isChecked = widget.item.isDone;
    }
  }

  void _handleTap() {
    AppHaptics.selectionClick();
    if (widget.onToggle != null) {
      setState(() {
        _isChecked = !_isChecked;
      });
      widget.onToggle!();
    } else {
      widget.onFallbackTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    // M3 Expressive Connected Corner Morphing across grouped checklist rows
    final topRadius = Radius.circular(widget.isFirst ? AppLayout.radiusM : AppLayout.radiusXS);
    final bottomRadius = Radius.circular(widget.isLast ? AppLayout.radiusM : AppLayout.radiusXS);
    final borderRadius = BorderRadius.vertical(top: topRadius, bottom: bottomRadius);

    final rowBg = widget.isSelected
        ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.08)
        : widget.cardScheme.onSurface.withValues(alpha: isDark ? 0.05 : 0.04);
    final checkFg = widget.isSelected
        ? theme.colorScheme.onPrimary
        : widget.cardScheme.onPrimary;
    final uncheckedBorderColor = widget.cardOnSurfaceVariant.withValues(
      alpha: isDark ? 0.72 : 0.65,
    );

    final labelFontSize = widget.isListView ? 14.0 : 13.5;
    final baseLabelStyle = (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: labelFontSize,
      height: 1.32,
      color: _isChecked
          ? widget.cardOnSurfaceVariant.withValues(alpha: 0.65)
          : widget.cardOnSurface,
      decoration: _isChecked ? TextDecoration.lineThrough : null,
      decorationColor: widget.cardOnSurfaceVariant.withValues(alpha: 0.65),
    );
    final highlightStyle = baseLabelStyle.copyWith(
      fontWeight: FontWeight.bold,
      color: widget.activeAccentColor,
    );

    return Semantics(
      button: true,
      checked: _isChecked,
      excludeSemantics: true,
      label: 'Toggle checklist item: ${widget.item.text}',
      onTap: _handleTap,
      child: Material(
        color: rowBg,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          splashFactory: InkSparkle.splashFactory,
          borderRadius: borderRadius,
          onTap: _handleTap,
          onHighlightChanged: (highlighted) {
            if (_isPressed != highlighted && mounted) {
              setState(() => _isPressed = highlighted);
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48.0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppLayout.spaceS,
                  vertical: AppLayout.spaceS,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedScale(
                      scale: _isPressed ? 0.90 : 1.0,
                      duration: reduceMotion ? Duration.zero : AppLayout.animMicro,
                      curve: AppLayout.curveExpressiveEffects,
                      child: AnimatedContainer(
                        duration: reduceMotion ? Duration.zero : AppLayout.animMicro,
                        curve: AppLayout.curveStrongEaseOut,
                        width: 18.0,
                        height: 18.0,
                        decoration: BoxDecoration(
                          color: _isChecked
                              ? widget.activeAccentColor
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppLayout.radiusXS + 2),
                          border: Border.all(
                            color: _isChecked
                                ? widget.activeAccentColor
                                : uncheckedBorderColor,
                            width: 1.8,
                          ),
                        ),
                        child: _isChecked
                            ? Icon(
                                Icons.check_rounded,
                                size: 13.0,
                                color: checkFg,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: AppLayout.spaceS),
                    Expanded(
                      child: HighlightedText(
                        text: widget.item.text,
                        query: widget.searchQuery,
                        style: baseLabelStyle,
                        highlightStyle: highlightStyle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

