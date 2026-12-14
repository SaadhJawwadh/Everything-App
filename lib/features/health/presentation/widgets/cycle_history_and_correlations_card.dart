import 'package:flutter/material.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../providers/period_tracker_provider.dart';

/// Displays past cycle history timeline and phase-to-symptom pattern correlations.
class CycleHistoryAndCorrelationsCard extends StatelessWidget {
  final PeriodTrackerProvider provider;
  final bool isDiscreetMode;

  const CycleHistoryAndCorrelationsCard({
    super.key,
    required this.provider,
    this.isDiscreetMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final history = provider.cycleHistory;
    final correlations = provider.phaseSymptomCorrelations;

    if (history.isEmpty && correlations.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (isDiscreetMode) {
      return AppCard(
        backgroundColor: colorScheme.surfaceContainerLow,
        border: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
        borderRadius: AppLayout.radiusXL,
        padding: const EdgeInsets.all(AppLayout.spaceL),
        child: Row(
          children: [
            Icon(Icons.history_rounded, color: colorScheme.onSurfaceVariant, size: 20),
            const SizedBox(width: AppLayout.spaceM),
            Expanded(
              child: Text(
                'History & symptom patterns are concealed in Discreet Privacy Mode.',
                style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      backgroundColor: colorScheme.surfaceContainerHigh,
      border: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
      borderRadius: AppLayout.radiusXL,
      padding: const EdgeInsets.all(AppLayout.spaceL),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (correlations.isNotEmpty) ...[
            Row(
              children: [
                Icon(Icons.insights_rounded, color: colorScheme.primary, size: 20),
                const SizedBox(width: AppLayout.spaceS),
                Text(
                  'Phase Symptom Patterns',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.spaceM),
            ...correlations.map((corr) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppLayout.spaceS),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 84,
                      child: Text(
                        corr.phaseName,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: corr.topSymptoms.map((entry) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                            ),
                            child: Text(
                              '${entry.key} (${entry.value})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (history.isNotEmpty) ...[
              const SizedBox(height: AppLayout.spaceM),
              Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.4)),
              const SizedBox(height: AppLayout.spaceM),
            ],
          ],
          if (history.isNotEmpty) ...[
            Row(
              children: [
                Icon(Icons.history_rounded, color: colorScheme.primary, size: 20),
                const SizedBox(width: AppLayout.spaceS),
                Text(
                  'Cycle History',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.spaceM),
            ...history.take(6).map((entry) {
              final log = entry.log;
              final range = log.endDate != null
                  ? '${AppFormatters.formatShortDate(context, log.startDate)} – ${AppFormatters.formatShortDate(context, log.endDate!)}'
                  : '${AppFormatters.formatShortDate(context, log.startDate)} · Ongoing';
              final metrics = <String>[
                '${entry.durationDays}d flow',
                if (entry.cycleLengthDays != null) '${entry.cycleLengthDays}d cycle',
                log.intensity,
              ].join(' · ');

              return Padding(
                padding: const EdgeInsets.only(bottom: AppLayout.spaceM),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            range,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          metrics,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    if (entry.dailySymptoms.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.dailySymptoms.join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
