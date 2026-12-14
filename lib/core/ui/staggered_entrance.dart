import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import '../theme/app_layout.dart';

/// Enforces consistent sub-300ms staggered entrance animations and immediately
/// returns [child] unwrapped without animation tickers when OS Reduce Motion
/// is enabled.
class StaggeredEntrance extends StatelessWidget {
  final int position;
  final Widget child;
  final double verticalOffset;

  const StaggeredEntrance({
    super.key,
    required this.position,
    required this.child,
    this.verticalOffset = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    if (AppLayout.shouldReduceMotion(context)) {
      return child;
    }
    return AnimationConfiguration.staggeredList(
      position: position.clamp(0, 8),
      duration: AppLayout.animShort,
      child: SlideAnimation(
        verticalOffset: verticalOffset,
        curve: AppLayout.curveStrongEaseOut,
        child: FadeInAnimation(
          curve: AppLayout.curveStrongEaseOut,
          child: child,
        ),
      ),
    );
  }
}
