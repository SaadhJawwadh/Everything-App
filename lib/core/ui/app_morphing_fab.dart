import 'package:flutter/material.dart';
import '../../widgets/bouncing_widget.dart';
import '../services/app_haptics.dart';
import '../theme/app_layout.dart';

/// Standardized M3 Expressive Morphing Floating Action Button.
///
/// Automatically morphs between an expanded stadium button (icon + label + optional secondary action)
/// and a compact circular 56x56dp icon button based on scroll state.
class AppMorphingFab extends StatelessWidget {
  final bool isExpanded;
  final VoidCallback onPressed;
  final IconData icon;
  final String label;
  final IconData? collapsedIcon;
  final String? tooltip;
  final Widget? secondaryAction;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const AppMorphingFab({
    super.key,
    required this.isExpanded,
    required this.onPressed,
    required this.icon,
    required this.label,
    this.collapsedIcon,
    this.tooltip,
    this.secondaryAction,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bg = backgroundColor ?? colorScheme.primaryContainer;
    final fg = foregroundColor ?? colorScheme.onPrimaryContainer;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final isOled = colorScheme.surface == Colors.black;

    final fabSurface = Material(
      elevation: isOled ? 0 : AppLayout.floatingElevation,
      borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
      color: bg,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.2),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: isOled ? 0.45 : 0.30),
            width: 1,
          ),
        ),
        child: AnimatedSize(
          duration: reduceMotion ? Duration.zero : AppLayout.animFast,
          curve: AppLayout.curveEmphasizedDecelerate,
          alignment: AlignmentDirectional.centerEnd,
          clipBehavior: Clip.hardEdge,
          child: AnimatedSwitcher(
            duration: reduceMotion ? Duration.zero : AppLayout.animFast,
            switchInCurve: AppLayout.curveEmphasizedDecelerate,
            switchOutCurve: AppLayout.curveEmphasizedAccelerate,
            layoutBuilder: (currentChild, previousChildren) {
              return Stack(
                alignment: AlignmentDirectional.centerEnd,
                children: <Widget>[
                  ...previousChildren,
                  if (currentChild != null) currentChild,
                ],
              );
            },
            child: !isExpanded
                ? SizedBox(
                    key: const ValueKey('fab_collapsed'),
                    width: 56,
                    height: 56,
                    child: IconButton(
                      icon: Icon(collapsedIcon ?? icon, color: fg),
                      tooltip: tooltip ?? label,
                      onPressed: () {
                        AppHaptics.lightImpact();
                        onPressed();
                      },
                    ),
                  )
                : Row(
                    key: const ValueKey('fab_expanded'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: fg,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () {
                          AppHaptics.lightImpact();
                          onPressed();
                        },
                        icon: Icon(icon, color: fg),
                        label: Text(
                          label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: fg,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (secondaryAction != null) ...[
                        Container(
                          height: 24,
                          width: 1,
                          color: fg.withValues(alpha: 0.25),
                        ),
                        secondaryAction!,
                        const SizedBox(width: 4),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
    return BouncingWidget(
      passive: true,
      scaleFactor: 0.97,
      child: fabSurface,
    );
  }
}
