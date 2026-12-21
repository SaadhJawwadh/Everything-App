import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_layout.dart';

class _BottomSheetKeyboardInsetScope extends InheritedWidget {
  final double keyboardInset;

  const _BottomSheetKeyboardInsetScope({
    required this.keyboardInset,
    required super.child,
  });

  @override
  bool updateShouldNotify(covariant _BottomSheetKeyboardInsetScope oldWidget) =>
      oldWidget.keyboardInset != keyboardInset;
}

/// Reusable Modal Bottom Sheet helper providing standardized layout, single drag handle,
/// keyboard inset lifting (without double-padding descendants), and width constraints.
class AppBottomSheet extends StatelessWidget {
  final Widget child;
  final String? title;
  final List<Widget>? actions;
  final EdgeInsetsGeometry? padding;
  final bool showDragHandle;

  const AppBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.actions,
    this.padding,
    this.showDragHandle = true,
  });

  /// Returns the soft-keyboard inset consumed by the enclosing [AppBottomSheet],
  /// or falls back to `MediaQuery.viewInsetsOf(context).bottom` when standalone.
  static double keyboardInsetOf(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<_BottomSheetKeyboardInsetScope>();
    return scope?.keyboardInset ?? MediaQuery.viewInsetsOf(context).bottom;
  }

  /// Displays [child] in a standardized Modal Bottom Sheet.
  static Future<T?> show<T>({
    required BuildContext context,
    required Widget child,
    String? title,
    List<Widget>? actions,
    EdgeInsetsGeometry? padding,
    bool isScrollControlled = true,
    bool showDragHandle = true,
  }) {
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useSafeArea: true,
      showDragHandle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: reduceMotion
          ? const AnimationStyle(
              duration: Duration(milliseconds: 120),
              reverseDuration: Duration(milliseconds: 100),
              curve: AppLayout.curveStrongEaseOut,
            )
          : const AnimationStyle(
              duration: AppLayout.animModal,
              reverseDuration: AppLayout.animFast,
              curve: AppLayout.curveSheet,
              reverseCurve: AppLayout.curveEmphasizedAccelerate,
            ),
      builder: (context) => AppBottomSheet(
        title: title,
        actions: actions,
        padding: padding,
        showDragHandle: showDragHandle,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomSafeArea = MediaQuery.viewPaddingOf(context).bottom;
    final viewportHeight = MediaQuery.sizeOf(context).height;

    final effectivePadding = padding ??
        EdgeInsets.fromLTRB(
          AppLayout.spaceL,
          AppLayout.spaceL,
          AppLayout.spaceL,
          AppLayout.spaceL + (bottomInset > 0 ? 0.0 : bottomSafeArea),
        );

    Widget bodyChild = Padding(
      padding: effectivePadding,
      child: child,
    );

    if (padding == null) {
      bodyChild = MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: bodyChild,
      );
    }

    bodyChild = _BottomSheetKeyboardInsetScope(
      keyboardInset: bottomInset,
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: bodyChild,
      ),
    );

    return DisplayFeatureSubScreen(
      anchorPoint: Offset.zero,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxSheetHeight = math.min(
              viewportHeight * 0.90,
              constraints.maxHeight * 0.94,
            );
            return Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppLayout.maxContentWidth,
                  maxHeight: math.max(120.0, maxSheetHeight),
                ),
                child: Material(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppLayout.radiusXXL),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showDragHandle)
                        Center(
                          child: Container(
                            margin: const EdgeInsets.only(
                              top: AppLayout.spaceM,
                              bottom: AppLayout.spaceS,
                            ),
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.4),
                              borderRadius:
                                  BorderRadius.circular(AppLayout.radiusS),
                            ),
                          ),
                        ),
                      if (title != null || actions != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppLayout.spaceL,
                            AppLayout.spaceS,
                            AppLayout.spaceL,
                            AppLayout.spaceS,
                          ),
                          child: Row(
                            children: [
                              if (title != null)
                                Expanded(
                                  child: Text(
                                    title!,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              if (actions != null) ...actions!,
                            ],
                          ),
                        ),
                      Flexible(child: bodyChild),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
