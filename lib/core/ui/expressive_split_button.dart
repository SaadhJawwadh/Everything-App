import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../services/app_haptics.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';

/// Material 3 Expressive Split Button.
/// Combines a primary constructive CTA on the left with an attached dropdown
/// anchor menu on the right featuring animated chevron rotation.
class ExpressiveSplitButton<T> extends StatefulWidget {
  final Widget icon;
  final String label;
  final VoidCallback? onPrimaryPressed;
  final List<PopupMenuEntry<T>> menuItems;
  final PopupMenuItemSelected<T> onSelected;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? primaryTooltip;
  final String? dropdownTooltip;

  const ExpressiveSplitButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPrimaryPressed,
    required this.menuItems,
    required this.onSelected,
    this.backgroundColor,
    this.foregroundColor,
    this.primaryTooltip,
    this.dropdownTooltip,
  });

  @override
  State<ExpressiveSplitButton<T>> createState() =>
      _ExpressiveSplitButtonState<T>();
}

class _ExpressiveSplitButtonState<T> extends State<ExpressiveSplitButton<T>> {
  bool _isMenuOpen = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final bg = widget.backgroundColor ?? colorScheme.primaryContainer;
    final fg = widget.foregroundColor ?? colorScheme.onPrimaryContainer;
    final isPrimaryEnabled = widget.onPrimaryPressed != null;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: Tooltip(
                    message: widget.primaryTooltip ?? widget.label,
                    child: InkWell(
                      onTap: isPrimaryEnabled
                          ? () {
                              AppHaptics.lightImpact();
                              widget.onPrimaryPressed!();
                            }
                          : null,
                      child: Opacity(
                        opacity: isPrimaryEnabled ? 1.0 : 0.5,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconTheme(
                                data: IconThemeData(color: fg, size: 20),
                                child: widget.icon,
                              ),
                              const SizedBox(width: AppLayout.spaceS),
                              Flexible(
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontFamily: AppTheme.fontGoogleSansFlex,
                                    fontFamilyFallback: AppTheme.fontFallbacks,
                                    color: fg,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 8,
                  endIndent: 8,
                  color: fg.withValues(alpha: 0.25),
                ),
                PopupMenuButton<T>(
                  popUpAnimationStyle: AppLayout.popupAnimationStyle(context),
                  tooltip:
                      widget.dropdownTooltip ?? l10n?.moreOptions ?? 'More options',
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: AnimatedRotation(
                    turns: _isMenuOpen ? 0.5 : 0.0,
                    duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                    curve: AppLayout.curveStrongEaseOut,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: fg,
                      size: 22,
                    ),
                  ),
                  onOpened: () {
                    if (mounted) setState(() => _isMenuOpen = true);
                  },
                  onCanceled: () {
                    if (mounted) setState(() => _isMenuOpen = false);
                  },
                  onSelected: (val) {
                    if (mounted) setState(() => _isMenuOpen = false);
                    AppHaptics.selectionClick();
                    widget.onSelected(val);
                  },
                  itemBuilder: (context) => widget.menuItems,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
