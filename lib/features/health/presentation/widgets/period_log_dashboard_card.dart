import 'package:flutter/material.dart';
import '../../../../core/services/app_haptics.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../providers/period_tracker_provider.dart';
import 'daily_health_log_sheet.dart';
import 'period_log_editor_sheet.dart';

/// Standardized Material 3 Card managing the active day's period log,
/// quick Start/Stop flow triggers, 4-tier intensity selection, and symptoms.
class PeriodLogDashboardCard extends StatefulWidget {
  final DateTime selectedDay;
  final PeriodTrackerProvider provider;
  final bool isDiscreetMode;

  const PeriodLogDashboardCard({
    super.key,
    required this.selectedDay,
    required this.provider,
    this.isDiscreetMode = false,
  });

  @override
  State<PeriodLogDashboardCard> createState() => _PeriodLogDashboardCardState();
}

class _PeriodLogDashboardCardState extends State<PeriodLogDashboardCard> {
  static const List<String> _predefinedSymptoms = [
    'Cramps',
    'Bloating',
    'Headache',
    'Fatigue',
    'Acne',
    'Mood Swings',
    'Nausea',
    'Backache',
  ];

  static const List<IconData> _intensityIcons = [
    Icons.water_drop_outlined, // Spotting
    Icons.water_drop,          // Light
    Icons.water,               // Medium
    Icons.flood,               // Heavy
  ];
  static const List<String> _intensityLabels = [
    'Spotting', 'Light', 'Medium', 'Heavy',
  ];

  bool _symptomsExpanded = false;

  Future<void> _handleToggleStatus() async {
    AppHaptics.mediumImpact();
    final ongoing = widget.provider.getCurrentOngoingPeriod();
    final bool success;
    if (ongoing != null) {
      final selectedUtc = DateTime.utc(
        widget.selectedDay.year,
        widget.selectedDay.month,
        widget.selectedDay.day,
      );
      success = await widget.provider.stopOngoingPeriodOn(selectedUtc);
    } else {
      success = await widget.provider.togglePeriodStatus();
    }
    if (!success && mounted) {
      await AppDialog.showConfirm(
        context: context,
        title: 'Overlap Detected',
        message: 'Starting or updating a period today would overlap with an existing logged period. Please edit the logs instead.',
        confirmLabel: 'OK',
      );
    }
  }

  Future<void> _handleDeleteLog(String id) async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete Period Log',
      message: 'Are you sure you want to delete this period log record?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );

    if (confirmed == true) {
      AppHaptics.mediumImpact();
      await widget.provider.deleteLog(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (widget.isDiscreetMode) {
      return AppCard(
        backgroundColor: colorScheme.surfaceContainerHigh,
        border: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
        borderRadius: AppLayout.radiusXL,
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(Icons.visibility_off_outlined, color: colorScheme.primary, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Private log details hidden. Tap the summary card above to reveal.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final selectedLog = widget.provider.getLogForDay(widget.selectedDay);
    final dailyLog = widget.provider.getDailyLogForDay(widget.selectedDay);
    final isPeriodActive = widget.provider.isPeriodActive;

    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final selectedUtc = DateTime.utc(
      widget.selectedDay.year,
      widget.selectedDay.month,
      widget.selectedDay.day,
    );
    final isSelectedToday = isSameDay(widget.selectedDay, today);
    final canStopFromSelectedDay = selectedLog != null &&
        selectedLog.endDate == null &&
        !selectedUtc.isBefore(DateTime.utc(
          selectedLog.startDate.year,
          selectedLog.startDate.month,
          selectedLog.startDate.day,
        ));

    return AppCard(
      backgroundColor: colorScheme.surfaceContainerHigh,
      border: BorderSide(
        color: isPeriodActive && isSelectedToday
            ? colorScheme.primary
            : colorScheme.outlineVariant.withValues(alpha: 0.3),
        width: isPeriodActive && isSelectedToday ? 1.5 : 1.0,
      ),
      borderRadius: AppLayout.radiusXL,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: title + action buttons
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedLog != null
                          ? 'Period Log'
                          : (isSelectedToday ? 'Start your period' : 'No log for this day'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (selectedLog != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        selectedLog.endDate != null
                            ? '${DateFormat.MMMd().format(selectedLog.startDate)} – ${DateFormat.MMMd().format(selectedLog.endDate!)}'
                            : '${DateFormat.MMMd().format(selectedLog.startDate)} · Ongoing',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (selectedLog != null) ...[
                IconButton(
                  onPressed: () {
                    PeriodLogEditorSheet.show(
                      context: context,
                      log: selectedLog,
                      provider: widget.provider,
                    );
                  },
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Icon(Icons.edit_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                  tooltip: 'Edit Dates',
                ),
                IconButton(
                  onPressed: () => _handleDeleteLog(selectedLog.id),
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Icon(Icons.delete_outline, size: 20, color: colorScheme.error),
                  tooltip: 'Delete Log',
                ),
              ],
            ],
          ),

          if (selectedLog == null && isSelectedToday) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _handleToggleStatus,
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                minimumSize: const Size(double.infinity, 52),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Period'),
            ),
          ],

          if (selectedLog == null && !isSelectedToday) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                PeriodLogEditorSheet.show(
                  context: context,
                  defaultStartDate: widget.selectedDay,
                  provider: widget.provider,
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                minimumSize: const Size(double.infinity, 52),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add Period Log'),
            ),
          ],

          if (selectedLog != null) ...[
            // Stop Period Button from any day >= startDate while ongoing
            if (canStopFromSelectedDay) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _handleToggleStatus,
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.errorContainer,
                  foregroundColor: colorScheme.onErrorContainer,
                  minimumSize: const Size(double.infinity, 52),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.stop_rounded),
                label: Text(
                  isSelectedToday
                      ? 'Stop Period'
                      : 'End Period on ${DateFormat.MMMd().format(widget.selectedDay)}',
                ),
              ),
            ],
            if (selectedLog.notes.trim().isNotEmpty) ...[
              const SizedBox(height: AppLayout.spaceM),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                ),
                child: Text(
                  selectedLog.notes.trim(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],

            const SizedBox(height: AppLayout.spaceL),

            // Flow Intensity
            Text(
              'Flow Intensity',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: List.generate(_intensityLabels.length, (i) {
                final label = _intensityLabels[i];
                final icon = _intensityIcons[i];
                final isChosen = selectedLog.intensity == label;
                return Expanded(
                  child: Semantics(
                    button: true,
                    label: '$label flow',
                    selected: isChosen,
                    child: GestureDetector(
                      onTap: () async {
                        AppHaptics.selectionClick();
                        await widget.provider.updateIntensity(selectedLog, label);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: AnimatedContainer(
                          duration: AppLayout.animFast,
                          curve: AppLayout.curveStrongEaseOut,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isChosen
                                ? colorScheme.primaryContainer
                                : colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppLayout.radiusM),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                icon,
                                size: 20,
                                color: isChosen ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isChosen ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant,
                                  fontWeight: isChosen ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: AppLayout.spaceM),

            // Collapsible Symptoms Section
            InkWell(
              onTap: () {
                setState(() => _symptomsExpanded = !_symptomsExpanded);
              },
              borderRadius: BorderRadius.circular(AppLayout.radiusS),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.mood_outlined,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Symptoms',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (selectedLog.symptoms.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                        ),
                        child: Text(
                          '${selectedLog.symptoms.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Icon(
                      _symptomsExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: AppLayout.animShort,
              curve: AppLayout.curveStrongEaseOut,
              alignment: Alignment.topCenter,
              child: _symptomsExpanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _predefinedSymptoms.map((symptom) {
                            final isSelected = selectedLog.symptoms.contains(symptom);
                            return Semantics(
                              button: true,
                              selected: isSelected,
                              label: symptom,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                                child: GestureDetector(
                                  onTap: () async {
                                    AppHaptics.selectionClick();
                                    await widget.provider.toggleSymptom(selectedLog, symptom);
                                  },
                                  child: AnimatedContainer(
                                    duration: AppLayout.animFast,
                                    curve: AppLayout.curveStrongEaseOut,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? colorScheme.primaryContainer
                                          : colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                                    ),
                                    child: Text(
                                      symptom,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: isSelected
                                            ? colorScheme.onPrimaryContainer
                                            : colorScheme.onSurfaceVariant,
                                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],

          const SizedBox(height: AppLayout.spaceM),
          Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.35)),
          const SizedBox(height: AppLayout.spaceM),

          Row(
            children: [
              Icon(Icons.self_improvement_rounded, size: 18, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Daily Wellness Check-in',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  DailyHealthLogSheet.show(
                    context: context,
                    day: widget.selectedDay,
                    existingLog: dailyLog,
                    provider: widget.provider,
                  );
                },
                icon: Icon(dailyLog != null ? Icons.edit_outlined : Icons.add_rounded, size: 18),
                label: Text(dailyLog != null ? 'Edit' : 'Check-in'),
              ),
            ],
          ),
          if (dailyLog != null && !dailyLog.isEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (dailyLog.mood != null && dailyLog.mood!.isNotEmpty)
                  _InfoTag(label: 'Mood: ${dailyLog.mood}', colorScheme: colorScheme),
                if (dailyLog.energyLevel != null)
                  _InfoTag(label: 'Energy: ${dailyLog.energyLevel}/5', colorScheme: colorScheme),
                if (dailyLog.flowIntensity != null && dailyLog.flowIntensity!.isNotEmpty)
                  _InfoTag(label: 'Flow: ${dailyLog.flowIntensity}', colorScheme: colorScheme),
                ...dailyLog.symptoms.map(
                  (s) => _InfoTag(label: s, colorScheme: colorScheme),
                ),
              ],
            ),
            if (dailyLog.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                dailyLog.notes.trim(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  final String label;
  final ColorScheme colorScheme;

  const _InfoTag({required this.label, required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}
