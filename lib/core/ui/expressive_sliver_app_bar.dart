import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';

/// Material 3 Expressive borderless surface top app bar.
/// Uses 100% solid surfaceContainerLow fill with subtle tonal elevation and zero blur.
class ExpressiveSliverAppBar extends StatelessWidget {
  final Widget? title;
  final String? titleText;
  final Widget? leading;
  final bool showBackButton;
  final VoidCallback? onBackPressed;
  final List<Widget>? actions;
  final double height;

  const ExpressiveSliverAppBar({
    super.key,
    this.title,
    this.titleText,
    this.leading,
    this.showBackButton = false,
    this.onBackPressed,
    this.actions,
    this.height = 56.0,
  });

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final statusBarHeight = padding.top;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);
    final effectiveHeight = height * textScale;
    final totalHeight = statusBarHeight + effectiveHeight + 12.0;

    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    Widget? leadingWidget = leading;
    if (leadingWidget == null && showBackButton) {
      leadingWidget = IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        tooltip: l10n?.back ?? 'Back',
        onPressed: onBackPressed ?? () => Navigator.pop(context),
      );
    }

    Widget headerContent;
    if (title != null) {
      headerContent = title!;
    } else {
      headerContent = Text(
        titleText ?? '',
        style: theme.textTheme.titleLarge?.copyWith(
          fontFamily: AppTheme.fontGoogleSansFlex,
          fontFamilyFallback: AppTheme.fontFallbacks,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
        overflow: TextOverflow.ellipsis,
      );
    }

    return SliverAppBar(
      pinned: true,
      floating: false,
      snap: false,
      primary: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: totalHeight,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      flexibleSpace: Material(
        color: colorScheme.surfaceContainerLow,
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            top: statusBarHeight + 6,
            start: AppLayout.spaceL + padding.left,
            end: AppLayout.spaceL + padding.right,
            bottom: 6,
          ),
          child: Align(
            alignment: Alignment.center,
            child: SizedBox(
              height: effectiveHeight,
              child: Row(
                children: [
                  if (leadingWidget != null) ...[
                    leadingWidget,
                    const SizedBox(width: AppLayout.spaceXS),
                  ],
                  Expanded(child: headerContent),
                  if (actions != null) ...actions!,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Backward compatibility alias for migration continuity.
typedef FrostedGlassSliverAppBar = ExpressiveSliverAppBar;
