import 'package:flutter/material.dart';

/// Direction along which [EdgeFadeMask] feathers overflowing scroll content.
enum EdgeFadeAxis {
  /// Feathers the bottom edge of a vertical scroll container.
  verticalBottom,

  /// Feathers the trailing edge of a horizontal scroll container (RTL-aware).
  horizontalRight,
}

/// Applies a subtle edge fade to scrollable content so clipped cards
/// or chips signal scrollability cleanly.
///
/// When [fadeColor] is provided (matching the solid surface behind the scroll
/// view), renders a zero-`saveLayer` gradient overlay instead of [ShaderMask].
class EdgeFadeMask extends StatelessWidget {
  final Widget child;
  final EdgeFadeAxis axis;
  final double fadeStop;
  final Color? fadeColor;
  final double fadeExtent;
  final bool fadeLeading;

  const EdgeFadeMask({
    super.key,
    required this.child,
    this.axis = EdgeFadeAxis.horizontalRight,
    this.fadeStop = 0.94,
    this.fadeColor,
    this.fadeExtent = 28.0,
    this.fadeLeading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isVertical = axis == EdgeFadeAxis.verticalBottom;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    if (fadeColor != null) {
      final trailingGradient = LinearGradient(
        begin: isVertical
            ? Alignment.topCenter
            : AlignmentDirectional.centerStart,
        end: isVertical
            ? Alignment.bottomCenter
            : AlignmentDirectional.centerEnd,
        colors: [fadeColor!.withValues(alpha: 0.0), fadeColor!],
      );
      final leadingGradient = LinearGradient(
        begin: isVertical
            ? Alignment.bottomCenter
            : AlignmentDirectional.centerEnd,
        end: isVertical
            ? Alignment.topCenter
            : AlignmentDirectional.centerStart,
        colors: [fadeColor!.withValues(alpha: 0.0), fadeColor!],
      );

      return Stack(
        children: [
          child,
          if (fadeLeading)
            PositionedDirectional(
              start: 0,
              end: isVertical ? 0 : null,
              top: 0,
              bottom: isVertical ? null : 0,
              width: isVertical ? null : fadeExtent,
              height: isVertical ? fadeExtent : null,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: leadingGradient),
                ),
              ),
            ),
          PositionedDirectional(
            start: isVertical ? 0 : null,
            end: 0,
            top: isVertical ? null : 0,
            bottom: 0,
            width: isVertical ? null : fadeExtent,
            height: isVertical ? fadeExtent : null,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: trailingGradient),
              ),
            ),
          ),
        ],
      );
    }

    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        if (isVertical) {
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: fadeLeading
                ? const [
                    Colors.transparent,
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ]
                : const [Colors.white, Colors.white, Colors.transparent],
            stops: fadeLeading
                ? [0.0, 1.0 - fadeStop, fadeStop, 1.0]
                : [0.0, fadeStop, 1.0],
          ).createShader(bounds);
        }
        return LinearGradient(
          begin: isRtl ? Alignment.centerRight : Alignment.centerLeft,
          end: isRtl ? Alignment.centerLeft : Alignment.centerRight,
          colors: fadeLeading
              ? const [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ]
              : const [Colors.white, Colors.white, Colors.transparent],
          stops: fadeLeading
              ? [0.0, 1.0 - fadeStop, fadeStop, 1.0]
              : [0.0, fadeStop, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
