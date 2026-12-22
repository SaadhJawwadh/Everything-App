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
    final isDark = theme.brightness == Brightness.dark;
    final isOled = colorScheme.surface == Colors.black;
    final borderColor = isOled
        ? colorScheme.outlineVariant.withValues(alpha: 0.45)
        : isDark
            ? (foregroundColor != null
                ? fg.withValues(alpha: 0.35)
                : colorScheme.primary.withValues(alpha: 0.35))
            : colorScheme.outlineVariant.withValues(alpha: 0.30);

    final fabSurface = Material(
      elevation: isOled
          ? 0
          : (isDark
              ? AppLayout.floatingElevation + 2.0
              : AppLayout.floatingElevation),
      borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
      color: bg,
      shadowColor: colorScheme.shadow.withValues(alpha: isDark ? 0.42 : 0.20),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
          border: Border.all(
            color: borderColor,
            width: isDark ? 1.2 : 1.0,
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
                : ConstrainedBox(
                    key: const ValueKey('fab_expanded'),
                    constraints: const BoxConstraints(minHeight: 56),
                    child: IntrinsicHeight(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            button: true,
                            child: InkWell(
                              onTap: () {
                                AppHaptics.lightImpact();
                                onPressed();
                              },
                              splashColor: fg.withValues(alpha: 0.12),
                              highlightColor: fg.withValues(alpha: 0.08),
                              child: Padding(
                                padding: EdgeInsetsDirectional.only(
                                  start: 16,
                                  end: secondaryAction != null ? 14 : 18,
                                  top: 12,
                                  bottom: 12,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(icon, color: fg),
                                    const SizedBox(width: 8),
                                    Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge?.copyWith(
                                        color: fg,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (secondaryAction != null) ...[
                            VerticalDivider(
                              width: 1,
                              thickness: 1,
                              indent: 14,
                              endIndent: 14,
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
