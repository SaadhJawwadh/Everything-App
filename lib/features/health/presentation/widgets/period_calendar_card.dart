import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../providers/period_tracker_provider.dart';

/// Standardized Material 3 Calendar card visualizing logged periods,
/// predicted next period windows, and estimated ovulation windows.
class PeriodCalendarCard extends StatelessWidget {
  final DateTime focusedDay;
  final DateTime? selectedDay;
  final PeriodTrackerProvider provider;
  final void Function(DateTime selectedDay, DateTime focusedDay) onDaySelected;
  final void Function(DateTime focusedDay) onPageChanged;
  final bool isDiscreetMode;

  const PeriodCalendarCard({
    super.key,
    required this.focusedDay,
    required this.selectedDay,
    required this.provider,
    required this.onDaySelected,
    required this.onPageChanged,
    this.isDiscreetMode = false,
  });

  Widget _buildMarker(
    BuildContext context,
    DateTime day,
    Color color,
    Color textColor, {
    required bool isFilled,
    bool isSelected = false,
    bool isToday = false,
    bool hasDailyLog = false,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          margin: const EdgeInsets.all(6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isFilled ? color : color.withValues(alpha: 0.22),
            shape: BoxShape.circle,
            border: isSelected
                ? Border.all(color: textColor, width: 2)
                : (isToday ? Border.all(color: color, width: 2) : null),
          ),
          child: Text(
            '${day.day}',
            style: TextStyle(
              color: isFilled ? textColor : onSurface,
              fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.normal,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (hasDailyLog)
          Positioned(
            bottom: 3,
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: isFilled
                    ? textColor
                    : Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();

    final periodColor = isDiscreetMode
        ? colorScheme.surfaceContainerHighest
        : (semantic?.phaseMenstrual ?? colorScheme.errorContainer);
    final onPeriodColor = isDiscreetMode
        ? colorScheme.onSurface
        : (ThemeData.estimateBrightnessForColor(periodColor) == Brightness.dark
            ? Colors.white
            : Colors.black);

    return AppCard(
      backgroundColor: colorScheme.surfaceContainerLow,
      border: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
      borderRadius: AppLayout.radiusXL,
      padding: const EdgeInsets.all(8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: TableCalendar(
        firstDay: DateTime.utc(2020, 1, 1),
        lastDay: DateTime.utc(2030, 12, 31),
        focusedDay: focusedDay,
        selectedDayPredicate: (day) => isSameDay(selectedDay, day),
        onDaySelected: onDaySelected,
        onPageChanged: onPageChanged,
        calendarFormat: CalendarFormat.month,
        availableCalendarFormats: const {
          CalendarFormat.month: 'Month',
        },
        headerStyle: HeaderStyle(
          titleCentered: true,
          formatButtonVisible: false,
          titleTextStyle: theme.textTheme.titleMedium!.copyWith(fontWeight: FontWeight.bold),
          leftChevronIcon: Icon(Icons.chevron_left_rounded, color: colorScheme.onSurfaceVariant),
          rightChevronIcon: Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
        ),
        calendarBuilders: CalendarBuilders(
          defaultBuilder: (context, day, focused) {
            if (isDiscreetMode) return null;
            final hasDaily = provider.getDailyLogForDay(day) != null;
            final log = provider.getLogForDay(day);
            if (log != null) {
              return _buildMarker(context, day, periodColor, onPeriodColor, isFilled: true, hasDailyLog: hasDaily);
            } else if (provider.isPredictedDay(day)) {
              return _buildMarker(context, day, periodColor, onPeriodColor, isFilled: false, hasDailyLog: hasDaily);
            } else if (provider.isOvulationDay(day)) {
              return _buildMarker(
                context,
                day,
                colorScheme.tertiary,
                colorScheme.onTertiary,
                isFilled: true,
                hasDailyLog: hasDaily,
              );
            } else if (provider.isFertileDay(day)) {
              return _buildMarker(
                context,
                day,
                colorScheme.tertiaryContainer,
                colorScheme.onTertiaryContainer,
                isFilled: false,
                hasDailyLog: hasDaily,
              );
            }
            if (hasDaily) {
              return _buildMarker(
                context,
                day,
                colorScheme.surfaceContainerHighest,
                colorScheme.onSurface,
                isFilled: false,
                hasDailyLog: true,
              );
            }
            return null;
          },
          selectedBuilder: (context, day, focused) {
            final hasDaily = !isDiscreetMode && provider.getDailyLogForDay(day) != null;
            if (!isDiscreetMode && provider.getLogForDay(day) != null) {
              return _buildMarker(context, day, periodColor, onPeriodColor, isFilled: true, isSelected: true, hasDailyLog: hasDaily);
            }
            return _buildMarker(context, day, colorScheme.primary, colorScheme.onPrimary, isFilled: true, isSelected: true, hasDailyLog: hasDaily);
          },
          todayBuilder: (context, day, focused) {
            final hasDaily = !isDiscreetMode && provider.getDailyLogForDay(day) != null;
            if (!isDiscreetMode) {
              final log = provider.getLogForDay(day);
              if (log != null) {
                return _buildMarker(context, day, periodColor, onPeriodColor, isFilled: true, isToday: true, hasDailyLog: hasDaily);
              }
              if (provider.isPredictedDay(day)) {
                return _buildMarker(context, day, periodColor, onPeriodColor, isFilled: false, isToday: true, hasDailyLog: hasDaily);
              }
              if (provider.isOvulationDay(day)) {
                return _buildMarker(
                  context,
                  day,
                  colorScheme.tertiary,
                  colorScheme.onTertiary,
                  isFilled: true,
                  isToday: true,
                  hasDailyLog: hasDaily,
                );
              }
              if (provider.isFertileDay(day)) {
                return _buildMarker(
                  context,
                  day,
                  colorScheme.tertiaryContainer,
                  colorScheme.onTertiaryContainer,
                  isFilled: false,
                  isToday: true,
                  hasDailyLog: hasDaily,
                );
              }
            }
            return _buildMarker(
              context,
              day,
              colorScheme.surfaceContainerHighest,
              colorScheme.onSurface,
              isFilled: true,
              isToday: true,
              hasDailyLog: hasDaily,
            );
          },
        ),
      ),
    ),
          if (!isDiscreetMode) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                _CalendarLegendItem(color: periodColor, label: 'Logged', isFilled: true),
                _CalendarLegendItem(color: periodColor, label: 'Predicted', isFilled: false),
                _CalendarLegendItem(color: colorScheme.tertiaryContainer, label: 'Fertile', isFilled: false),
                _CalendarLegendItem(color: colorScheme.tertiary, label: 'Ovulation', isFilled: true),
              ],
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

class _CalendarLegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool isFilled;

  const _CalendarLegendItem({
    required this.color,
    required this.label,
    required this.isFilled,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: isFilled ? color : color.withValues(alpha: 0.25),
            shape: BoxShape.circle,
            border: isFilled ? null : Border.all(color: color, width: 1.2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
