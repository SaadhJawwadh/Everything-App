import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/utils/app_formatters.dart';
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

  BorderRadiusGeometry _spanRadius({
    required bool hasPrev,
    required bool hasNext,
  }) {
    const r = Radius.circular(AppLayout.radiusMAX);
    const sharp = Radius.circular(4);
    if (!hasPrev && !hasNext) {
      return const BorderRadius.all(r);
    }
    return BorderRadiusDirectional.only(
      topStart: hasPrev ? sharp : r,
      bottomStart: hasPrev ? sharp : r,
      topEnd: hasNext ? sharp : r,
      bottomEnd: hasNext ? sharp : r,
    );
  }

  Widget _buildDayCell(
    BuildContext context,
    DateTime day, {
    required Color periodColor,
    required Color onPeriodColor,
    bool isSelected = false,
    bool isToday = false,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasDaily = !isDiscreetMode && provider.getDailyLogForDay(day) != null;

    final isLogged = !isDiscreetMode && provider.getLogForDay(day) != null;
    final isPredicted = !isDiscreetMode && !isLogged && provider.isPredictedDay(day);
    final isOvulation = !isDiscreetMode && !isLogged && !isPredicted && provider.isOvulationDay(day);
    final isFertile = !isDiscreetMode && !isLogged && !isPredicted && !isOvulation && provider.isFertileDay(day);

    final prevDay = day.subtract(const Duration(days: 1));
    final nextDay = day.add(const Duration(days: 1));
    final prevLogged = isLogged && provider.getLogForDay(prevDay) != null;
    final nextLogged = isLogged && provider.getLogForDay(nextDay) != null;
    final prevPredicted = isPredicted && provider.isPredictedDay(prevDay);
    final nextPredicted = isPredicted && provider.isPredictedDay(nextDay);

    Color? spanBg;
    Border? spanBorder;
    BorderRadiusGeometry? spanRadius;
    Color textColor = colorScheme.onSurface;
    Color? dotColor = hasDaily ? colorScheme.primary : null;

    if (isLogged) {
      spanBg = periodColor;
      textColor = onPeriodColor;
      dotColor = hasDaily ? onPeriodColor : null;
      spanRadius = _spanRadius(hasPrev: prevLogged, hasNext: nextLogged);
    } else if (isPredicted) {
      spanBg = periodColor.withValues(alpha: 0.16);
      spanBorder = Border.all(color: periodColor.withValues(alpha: 0.45), width: 1.0);
      spanRadius = _spanRadius(hasPrev: prevPredicted, hasNext: nextPredicted);
    } else if (isOvulation) {
      spanBg = colorScheme.tertiary;
      textColor = colorScheme.onTertiary;
      dotColor = hasDaily ? colorScheme.onTertiary : null;
      spanRadius = BorderRadius.circular(AppLayout.radiusMAX);
    } else if (isFertile) {
      spanBg = colorScheme.tertiaryContainer.withValues(alpha: 0.65);
      textColor = colorScheme.onTertiaryContainer;
      spanRadius = BorderRadius.circular(AppLayout.radiusMAX);
    } else if (isSelected) {
      spanBg = colorScheme.primaryContainer.withValues(alpha: 0.65);
      textColor = colorScheme.onPrimaryContainer;
      spanRadius = BorderRadius.circular(AppLayout.radiusMAX);
    } else if (isToday) {
      spanBg = colorScheme.surfaceContainerHighest;
      spanRadius = BorderRadius.circular(AppLayout.radiusMAX);
    }

    final statusParts = <String>[
      AppFormatters.formatDate(context, day),
      if (isToday) 'Today',
      if (isSelected) 'Selected',
      if (isLogged) 'Logged period',
      if (isPredicted) 'Predicted period',
      if (isOvulation) 'Ovulation',
      if (isFertile) 'Fertile window',
      if (hasDaily) 'Has wellness log',
    ];

    return Semantics(
      label: statusParts.join(', '),
      selected: isSelected,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (spanBg != null || spanBorder != null)
            Container(
              margin: EdgeInsetsDirectional.only(
                top: 6,
                bottom: 6,
                start: (isLogged && prevLogged) || (isPredicted && prevPredicted) ? 0 : 4,
                end: (isLogged && nextLogged) || (isPredicted && nextPredicted) ? 0 : 4,
              ),
              decoration: BoxDecoration(
                color: spanBg,
                border: spanBorder,
                borderRadius: spanRadius,
              ),
            ),
          Container(
            margin: const EdgeInsets.all(5),
            alignment: Alignment.center,
            decoration: (isSelected || isToday)
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(
                            color: isLogged
                                ? colorScheme.onSurface
                                : colorScheme.primary,
                            width: 2.2,
                          )
                        : Border.all(
                            color: isLogged
                                ? onPeriodColor.withValues(alpha: 0.85)
                                : colorScheme.primary.withValues(alpha: 0.75),
                            width: 1.5,
                          ),
                  )
                : null,
            child: Text(
              '${day.day}',
              style: TextStyle(
                color: textColor,
                fontWeight: isSelected || isToday || isLogged || isOvulation
                    ? FontWeight.bold
                    : FontWeight.normal,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (dotColor != null)
            Positioned(
              bottom: 3,
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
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
        daysOfWeekHeight: 22.0 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35),
        rowHeight: 48.0 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.25),
        availableCalendarFormats: const {
          CalendarFormat.month: 'Month',
        },
        headerStyle: HeaderStyle(
          titleCentered: true,
          formatButtonVisible: false,
          titleTextStyle: theme.textTheme.titleMedium!.copyWith(fontWeight: FontWeight.bold),
          leftChevronIcon: Semantics(
            button: true,
            label: 'Previous month',
            child: Icon(Icons.chevron_left_rounded, color: colorScheme.onSurfaceVariant),
          ),
          rightChevronIcon: Semantics(
            button: true,
            label: 'Next month',
            child: Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
          ),
        ),
        calendarBuilders: CalendarBuilders(
          headerTitleBuilder: (context, day) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: Text(
                DateFormat.yMMMM(Localizations.localeOf(context).toLanguageTag()).format(day),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          defaultBuilder: (context, day, focused) => _buildDayCell(
            context,
            day,
            periodColor: periodColor,
            onPeriodColor: onPeriodColor,
          ),
          selectedBuilder: (context, day, focused) => _buildDayCell(
            context,
            day,
            periodColor: periodColor,
            onPeriodColor: onPeriodColor,
            isSelected: true,
            isToday: isSameDay(day, DateTime.now()),
          ),
          todayBuilder: (context, day, focused) => _buildDayCell(
            context,
            day,
            periodColor: periodColor,
            onPeriodColor: onPeriodColor,
            isToday: true,
          ),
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
