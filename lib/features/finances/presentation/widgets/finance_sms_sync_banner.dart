import 'package:flutter/material.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../core/ui/expressive_wavy_progress.dart';
import '../../../../services/sms_service.dart';
import '../../../../widgets/bouncing_widget.dart';

/// Material 3 Expressive banner displaying active SMS sync progress
/// with a leading shape-morphing indicator, wavy progress bar, and instant cancel pill.
class FinanceSmsSyncBanner extends StatelessWidget {
  final SmsSyncProgress? progress;
  final VoidCallback? onCancel;

  const FinanceSmsSyncBanner({
    super.key,
    required this.progress,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final scanned = progress?.scanned ?? 0;
    final total = progress?.total ?? 0;
    final found = progress?.found ?? 0;
    final progressVal = total > 0 ? (scanned / total).clamp(0.0, 1.0) : null;
    final statusText = total > 0
        ? 'Scanning $scanned / $total messages • $found found'
        : (progress?.message != null && progress!.message!.trim().isNotEmpty
            ? progress!.message!
            : 'Scanning messages from the last 24h...');

    final tonalSurface = Color.alphaBlend(
      colorScheme.primaryContainer.withValues(alpha: isDark ? 0.24 : 0.45),
      colorScheme.surfaceContainerHigh,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.spaceL,
        AppLayout.spaceS,
        AppLayout.spaceL,
        AppLayout.spaceXS,
      ),
      child: AppCard.tonal(
        color: tonalSurface,
        borderColor: colorScheme.primary.withValues(alpha: isDark ? 0.32 : 0.28),
        borderRadius: AppLayout.radiusL,
        padding: const EdgeInsets.fromLTRB(
          AppLayout.spaceM,
          AppLayout.spaceS,
          AppLayout.spaceS,
          AppLayout.spaceM,
        ),
        boxShadow: AppLayout.softShadow(
          context,
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(
                      alpha: isDark ? 0.45 : 0.75,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: ExpressiveShapeMorphIndicator(
                      size: 18,
                      color: colorScheme.primary,
                      semanticLabel: 'Syncing SMS',
                    ),
                  ),
                ),
                const SizedBox(width: AppLayout.spaceM),
                Expanded(
                  child: Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: AppLayout.spaceXS),
                Semantics(
                  button: true,
                  label: 'Cancel sync',
                  excludeSemantics: true,
                  child: BouncingWidget(
                    passive: true,
                    scaleFactor: 0.94,
                    child: Material(
                      color: Colors.transparent,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          AppHaptics.selectionClick();
                          (onCancel ?? SmsService.cancelSync)();
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppLayout.spaceM,
                                vertical: AppLayout.spaceXS + 2,
                              ),
                              decoration: ShapeDecoration(
                                color: colorScheme.errorContainer.withValues(
                                  alpha: isDark ? 0.35 : 0.55,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                'Cancel',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppLayout.spaceS),
            ExpressiveWavyLinearProgress(
              value: progressVal,
              height: 4.5,
              color: colorScheme.primary,
              backgroundColor: colorScheme.primaryContainer.withValues(
                alpha: isDark ? 0.35 : 0.45,
              ),
              semanticLabel: 'SMS sync progress',
            ),
          ],
        ),
      ),
    );
  }
}
