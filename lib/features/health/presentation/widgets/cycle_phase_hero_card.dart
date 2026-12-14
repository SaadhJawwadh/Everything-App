import 'package:flutter/material.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../widgets/moon_phase_painter.dart';

/// Standardized Material 3 Tonal Hero Card rendering moon phase visualizer,
/// active cycle day metrics, and physiological guidance. Supports discreet privacy mode.
class CyclePhaseHeroCard extends StatefulWidget {
  final String phase;
  final String description;
  final int? cycleDay;
  final int avgCycleLength;
  final Color phaseColor;
  final String? predictionStatus;
  final bool isDiscreetMode;
  final bool? isRevealed;
  final VoidCallback? onToggleReveal;

  const CyclePhaseHeroCard({
    super.key,
    required this.phase,
    required this.description,
    required this.cycleDay,
    required this.avgCycleLength,
    required this.phaseColor,
    this.predictionStatus,
    this.isDiscreetMode = false,
    this.isRevealed,
    this.onToggleReveal,
  });

  @override
  State<CyclePhaseHeroCard> createState() => _CyclePhaseHeroCardState();
}

class _CyclePhaseHeroCardState extends State<CyclePhaseHeroCard> {
  bool _localRevealed = false;

  bool get _effectiveRevealed => widget.isRevealed ?? _localRevealed;

  void _handleToggleReveal() {
    AppHaptics.lightImpact();
    if (widget.onToggleReveal != null) {
      widget.onToggleReveal!();
    } else {
      setState(() => _localRevealed = !_localRevealed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final isHidden = widget.isDiscreetMode && !_effectiveRevealed;

    // Calculate lunar phase progression (0.0 to 1.0)
    double phaseValue = 0.0;
    if (widget.cycleDay != null && widget.avgCycleLength > 0) {
      phaseValue = ((widget.cycleDay! - 1) / widget.avgCycleLength).clamp(0.0, 1.0);
    }

    final activeColor = isHidden ? colorScheme.primary : widget.phaseColor;
    final harmonized = AppTheme.cachedSeedScheme(activeColor.toARGB32(), theme.brightness);
    final cardBg = harmonized.primaryContainer.withValues(alpha: isDark ? 0.24 : 0.62);
    final cardBorder = harmonized.primary.withValues(alpha: isDark ? 0.38 : 0.42);
    final titleFg = isDark ? harmonized.primary : harmonized.onPrimaryContainer;
    final moonDiscColor = isDark ? harmonized.primary : activeColor;
    final bodyFg = isDark
        ? colorScheme.onSurfaceVariant
        : Color.lerp(harmonized.onPrimaryContainer, colorScheme.onSurfaceVariant, 0.35)!;

    return Semantics(
      button: widget.isDiscreetMode,
      label: isHidden
          ? 'Discreet health mode active. Tap to reveal details.'
          : '${widget.phase}. ${widget.predictionStatus ?? ""}',
      child: AppCard.tonal(
        color: cardBg,
        borderColor: cardBorder,
        borderRadius: AppLayout.radiusXL,
        onTap: widget.isDiscreetMode ? _handleToggleReveal : null,
        padding: const EdgeInsets.all(AppLayout.spaceL),
        child: Row(
          children: [
            MoonPhaseWidget(
              phase: isHidden ? 0.5 : phaseValue,
              size: 82,
              moonColor: moonDiscColor,
            ),
            const SizedBox(width: AppLayout.spaceL),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isHidden ? 'Wellness Tracker' : widget.phase,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: titleFg,
                          ),
                        ),
                      ),
                      if (widget.isDiscreetMode)
                        Icon(
                          isHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 18,
                          color: titleFg.withValues(alpha: 0.8),
                        ),
                    ],
                  ),
                  if (widget.cycleDay != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      isHidden ? 'Cycle in Progress' : 'Day ${widget.cycleDay} of ${widget.avgCycleLength}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: bodyFg,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                  if (widget.predictionStatus != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: titleFg.withValues(alpha: isDark ? 0.14 : 0.10),
                        borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                      ),
                      child: Text(
                        isHidden ? 'Protected Mode • Tap to reveal' : widget.predictionStatus!,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: titleFg,
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    isHidden
                        ? 'Health details are hidden in public. Tap anywhere on this card to peek.'
                        : widget.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: bodyFg,
                      height: 1.35,
                    ),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
