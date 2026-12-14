import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/services/app_haptics.dart';
import '../core/theme/app_layout.dart';
import '../core/ui/app_snack_bar.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../features/finances/providers/financial_manager_provider.dart';
import '../features/settings/providers/settings_provider.dart';

/// A calm, non-judgmental 14-day activity strip visualizing cumulative mindful engagement.
///
/// Follows Calm Interaction Psychology:
/// - Zero streaks, zero broken-chain shame, zero countdown anxiety.
/// - Cumulative volume of mindfulness (e.g. "9 active days in the last 2 weeks").
/// - Gated by [SettingsProvider.showClarityMosaic].
class ClarityMosaicStrip extends StatelessWidget {
  const ClarityMosaicStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    if (settings != null && !settings.showClarityMosaic) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final noteProvider = Provider.of<NoteProvider?>(context);
    final fmProvider = Provider.of<FinancialManagerProvider?>(context);

    // Build the set of active calendar day keys for the last 14 days
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);

    final days = List.generate(14, (i) {
      return todayMidnight.subtract(Duration(days: 13 - i));
    });

    final notes = noteProvider?.notes ?? [];
    final transactions = fmProvider?.transactions ?? [];

    final activeDaysMap = <String, int>{};

    for (final note in notes) {
      if (note.deletedAt != null) continue;
      final dMod = DateTime(note.dateModified.year, note.dateModified.month, note.dateModified.day);
      final key = _dayKey(dMod);
      activeDaysMap[key] = (activeDaysMap[key] ?? 0) + 1;
    }

    for (final tx in transactions) {
      final dTx = DateTime(tx.date.year, tx.date.month, tx.date.day);
      final key = _dayKey(dTx);
      activeDaysMap[key] = (activeDaysMap[key] ?? 0) + 1;
    }

    int activeCount = 0;
    for (final day in days) {
      if ((activeDaysMap[_dayKey(day)] ?? 0) > 0) {
        activeCount++;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM, vertical: AppLayout.spaceXS),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompactWidth = constraints.maxWidth < 375;
          final dotsRow = Row(
            mainAxisSize: MainAxisSize.min,
            children: days.map((day) {
              final key = _dayKey(day);
              final activityCount = activeDaysMap[key] ?? 0;
              final isActive = activityCount > 0;
              final isToday = day == todayMidnight;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.0),
                child: Tooltip(
                  message: '${_formatDayLabel(context, day)}: $activityCount action${activityCount == 1 ? '' : 's'}',
                  child: AnimatedContainer(
                    duration: AppLayout.shouldReduceMotion(context)
                        ? Duration.zero
                        : AppLayout.animModal,
                    width: isToday ? 12 : 9,
                    height: isToday ? 12 : 9,
                    decoration: BoxDecoration(
                      color: isActive
                          ? (isToday
                              ? colorScheme.primary
                              : colorScheme.primary.withValues(alpha: isDark ? 0.9 : 0.75))
                          : colorScheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.8 : 0.6),
                      borderRadius: BorderRadius.circular(isToday ? 4 : 3),
                      border: Border.all(
                        color: isToday
                            ? (isActive ? colorScheme.primary : colorScheme.outline)
                            : (isActive
                                ? colorScheme.primary
                                : colorScheme.outlineVariant.withValues(alpha: isDark ? 0.7 : 0.4)),
                        width: isToday ? 1.4 : 1.0,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          );

          final closeButton = IconButton(
            tooltip: 'Hide Days of Clarity',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.zero,
            onPressed: () {
              AppHaptics.lightImpact();
              settings?.setShowClarityMosaic(false);
              AppSnackBar.show(
                context,
                message: 'Days of Clarity hidden. Re-enable anytime in Settings.',
                type: SnackBarType.info,
                action: SnackBarAction(
                  label: 'UNDO',
                  onPressed: () {
                    settings?.setShowClarityMosaic(true);
                  },
                ),
              );
            },
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: colorScheme.onSurfaceVariant.withValues(alpha: isDark ? 0.85 : 0.6),
            ),
          );

          final labelWidget = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.wb_sunny_outlined,
                size: 15,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppLayout.spaceS),
              Flexible(
                child: Text(
                  '$activeCount of 14 mindful days',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          );

          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: isCompactWidth ? 6 : 2,
            ),
            decoration: BoxDecoration(
              color: isDark ? colorScheme.surfaceContainer : colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(
                isCompactWidth ? AppLayout.radiusL : AppLayout.radiusStadium,
              ),
              border: Border.all(
                color: isDark
                    ? colorScheme.primary.withValues(alpha: 0.28)
                    : colorScheme.outlineVariant.withValues(alpha: 0.4),
                width: 1.0,
              ),
            ),
            child: isCompactWidth
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: labelWidget),
                          closeButton,
                        ],
                      ),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: dotsRow,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: labelWidget),
                      const SizedBox(width: AppLayout.spaceS),
                      dotsRow,
                      const SizedBox(width: AppLayout.spaceXS),
                      closeButton,
                    ],
                  ),
          );
        },
      ),
    );
  }

  static String _dayKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  static String _formatDayLabel(BuildContext context, DateTime date) {
    final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
    return DateFormat.MMMd(locale).format(date);
  }
}
