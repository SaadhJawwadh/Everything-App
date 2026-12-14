import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/period_prediction_service.dart';

/// Standardized Material 3 Card presenting cycle statistical insights,
/// regularity score, period duration, and cycle variation.
class CycleInsightsCard extends StatelessWidget {
  final CycleStats stats;
  final bool isDiscreetMode;
  final List<int>? recentCycleLengths;

  const CycleInsightsCard({
    super.key,
    required this.stats,
    this.isDiscreetMode = false,
    this.recentCycleLengths,
  });

  Color _getRegularityColor(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    final successColor = semantic?.success ?? colorScheme.primary;

    if (stats.regularityScore >= 88.0) return successColor;
    if (stats.regularityScore >= 75.0) return colorScheme.tertiary;
    if (stats.regularityScore >= 60.0) return colorScheme.error.withValues(alpha: 0.85);
    return colorScheme.error;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    final regularityColor = _getRegularityColor(theme);

    return AppCard(
      backgroundColor: colorScheme.surfaceContainerHigh,
      border: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
      borderRadius: AppLayout.radiusXL,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title & Regularity Summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_graph_rounded, color: colorScheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    isDiscreetMode ? 'Wellness Insights' : 'Cycle Insights',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (isDiscreetMode)
                Text(
                  'Private Mode',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                )
              else if (stats.cycleCount > 0)
                Text(
                  '${stats.regularityScore.toStringAsFixed(0)}% · ${stats.regularityLabel}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: regularityColor,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              else
                Text(
                  'No data yet',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // 3-Metric Row separated by clean 1px vertical dividers (no nested tile boxes)
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: isDiscreetMode ? 'Interval' : 'Avg Cycle',
                  value: isDiscreetMode
                      ? '••'
                      : (stats.cycleCount > 0 ? '${stats.avgCycleLength}' : '—'),
                  unit: !isDiscreetMode && stats.cycleCount > 0 ? 'days' : '',
                  icon: Icons.repeat_rounded,
                  color: colorScheme.primary,
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              Expanded(
                child: _MetricTile(
                  label: isDiscreetMode ? 'Duration' : 'Avg Period',
                  value: isDiscreetMode
                      ? '••'
                      : (stats.cycleCount > 0 ? '${stats.avgPeriodDuration}' : '—'),
                  unit: !isDiscreetMode && stats.cycleCount > 0
                      ? (stats.avgPeriodDuration == 1 ? 'day' : 'days')
                      : '',
                  icon: isDiscreetMode ? Icons.shield_outlined : Icons.water_drop_outlined,
                  color: isDiscreetMode
                      ? colorScheme.primary
                      : (semantic?.phaseMenstrual ?? colorScheme.primary),
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              Expanded(
                child: _MetricTile(
                  label: 'Variation',
                  value: isDiscreetMode
                      ? '••'
                      : (stats.cycleCount > 0 ? '±${stats.variationDays}' : '—'),
                  unit: !isDiscreetMode && stats.cycleCount > 0
                      ? (stats.variationDays == 1 ? 'day' : 'days')
                      : '',
                  icon: Icons.swap_horiz_rounded,
                  color: colorScheme.tertiary,
                ),
              ),
            ],
          ),

          if (!isDiscreetMode && stats.cycleCount > 0) ...[
            const SizedBox(height: 12),
            if (recentCycleLengths != null && recentCycleLengths!.length >= 2) ...[
              SizedBox(
                height: 68,
                child: Semantics(
                  label: 'Cycle length rhythm across ${recentCycleLengths!.length} cycles',
                  child: RepaintBoundary(
                    child: LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipColor: (_) => colorScheme.surfaceContainerHighest,
                            tooltipRoundedRadius: AppLayout.radiusM,
                            tooltipBorder: BorderSide(
                              color: colorScheme.primary.withValues(alpha: 0.35),
                              width: 1.0,
                            ),
                            getTooltipItems: (spots) => spots
                                .map(
                                  (s) => LineTooltipItem(
                                    '${s.y.toInt()}d',
                                    theme.textTheme.labelSmall!.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                        minY: (recentCycleLengths!.reduce((a, b) => a < b ? a : b) - 2).toDouble(),
                        maxY: (recentCycleLengths!.reduce((a, b) => a > b ? a : b) + 2).toDouble(),
                        lineBarsData: [
                          LineChartBarData(
                            spots: List.generate(
                              recentCycleLengths!.length,
                              (i) => FlSpot(i.toDouble(), recentCycleLengths![i].toDouble()),
                            ),
                            isCurved: true,
                            curveSmoothness: 0.35,
                            color: colorScheme.primary,
                            barWidth: 2.5,
                            dotData: FlDotData(
                              show: true,
                              getDotPainter: (spot, p, bar, idx) => FlDotCirclePainter(
                                radius: 3.0,
                                color: colorScheme.primary,
                                strokeWidth: 1.5,
                                strokeColor: colorScheme.surface,
                              ),
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              color: colorScheme.primary.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text.rich(
              TextSpan(
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                children: [
                  TextSpan(
                    text: stats.cycleCount < 2
                        ? (AppLocalizations.of(context)?.cyclesLoggedProgress(stats.cycleCount, 2) ??
                            'Calculated across ${stats.cycleCount} recorded cycle.')
                        : 'Calculated across ',
                  ),
                  if (stats.cycleCount >= 2) ...[
                    TextSpan(
                      text: '${stats.cycleCount}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const TextSpan(text: ' recorded cycles.'),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
