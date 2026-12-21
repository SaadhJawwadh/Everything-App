import 'package:flutter/material.dart';
import '../core/theme/app_layout.dart';

enum _SkeletonVariant { plain, noteGrid, noteList, searchRow, heroMetric, transactionRow }

class _SkeletonPulseInherited extends InheritedWidget {
  final Animation<double> opacity;

  const _SkeletonPulseInherited({
    required this.opacity,
    required super.child,
  });

  @override
  bool updateShouldNotify(_SkeletonPulseInherited oldWidget) =>
      oldWidget.opacity != opacity;
}

/// Shares a single pulsing [AnimationController] across multiple [SkeletonCard]
/// descendants so skeleton lists and grids only allocate one ticker.
///
/// Works safely around both box widgets and slivers because [InheritedWidget]
/// creates no [RenderObject].
class SkeletonPulseScope extends StatefulWidget {
  final Widget child;

  const SkeletonPulseScope({super.key, required this.child});

  /// Returns the shared pulse opacity animation, if enclosed in a scope.
  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_SkeletonPulseInherited>()
        ?.opacity;
  }

  @override
  State<SkeletonPulseScope> createState() => _SkeletonPulseScopeState();
}

class _SkeletonPulseScopeState extends State<SkeletonPulseScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
    upperBound: 1.0,
  );
  late final CurvedAnimation _curvedOpacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutSine,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppLayout.shouldReduceMotion(context)) {
      _controller.stop();
      _controller.value = 0.72;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _curvedOpacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SkeletonPulseInherited(
      opacity: _curvedOpacity,
      child: widget.child,
    );
  }
}

/// A softly pulsing placeholder card shown while content loads.
class SkeletonCard extends StatefulWidget {
  final double height;
  final _SkeletonVariant _variant;

  const SkeletonCard({super.key, required this.height})
      : _variant = _SkeletonVariant.plain;

  const SkeletonCard.noteGrid({super.key, this.height = 148})
      : _variant = _SkeletonVariant.noteGrid;

  const SkeletonCard.noteList({super.key, this.height = 92})
      : _variant = _SkeletonVariant.noteList;

  const SkeletonCard.searchRow({super.key, this.height = 68})
      : _variant = _SkeletonVariant.searchRow;

  const SkeletonCard.heroMetric({super.key, this.height = 176})
      : _variant = _SkeletonVariant.heroMetric;

  const SkeletonCard.transactionRow({super.key, this.height = 76})
      : _variant = _SkeletonVariant.transactionRow;

  @override
  State<SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<SkeletonCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  CurvedAnimation? _curvedOpacity;
  Animation<double>? _sharedOpacity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sharedOpacity = SkeletonPulseScope.maybeOf(context);
    if (_sharedOpacity != null) {
      _controller?.stop();
      return;
    }
    _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.45,
      upperBound: 1.0,
    );
    _curvedOpacity ??= CurvedAnimation(
      parent: _controller!,
      curve: Curves.easeInOutSine,
    );
    if (AppLayout.shouldReduceMotion(context)) {
      _controller!.stop();
      _controller!.value = 0.72;
    } else if (!_controller!.isAnimating) {
      _controller!.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _curvedOpacity?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Widget _bone(Color color, {double? width, double height = 12, double radius = 6}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final boneColor = scheme.surfaceContainerHighest;

    Widget? content;
    switch (widget._variant) {
      case _SkeletonVariant.plain:
        content = null;
        break;
      case _SkeletonVariant.noteGrid:
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bone(boneColor, width: 110, height: 15, radius: 8),
                const SizedBox(height: 10),
                _bone(boneColor, height: 11),
                const SizedBox(height: 6),
                _bone(boneColor, width: 96, height: 11),
              ],
            ),
            _bone(boneColor, width: 58, height: 18, radius: 9),
          ],
        );
        break;
      case _SkeletonVariant.noteList:
        content = Row(
          children: [
            _bone(boneColor, width: 40, height: 40, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bone(boneColor, width: 140, height: 14, radius: 7),
                  const SizedBox(height: 8),
                  _bone(boneColor, width: 96, height: 11, radius: 6),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _bone(boneColor, width: 64, height: 14, radius: 7),
          ],
        );
        break;
      case _SkeletonVariant.searchRow:
        content = Row(
          children: [
            _bone(boneColor, width: 32, height: 32, radius: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bone(boneColor, width: 160, height: 13),
                  const SizedBox(height: 6),
                  _bone(boneColor, width: 100, height: 10),
                ],
              ),
            ),
          ],
        );
        break;
      case _SkeletonVariant.heroMetric:
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _bone(boneColor, width: 110, height: 14),
                _bone(boneColor, width: 88, height: 28, radius: 14),
              ],
            ),
            _bone(boneColor, width: 170, height: 28, radius: 8),
            Row(
              children: [
                Expanded(child: _bone(boneColor, height: 36, radius: 12)),
                const SizedBox(width: 10),
                Expanded(child: _bone(boneColor, height: 36, radius: 12)),
              ],
            ),
          ],
        );
        break;
      case _SkeletonVariant.transactionRow:
        content = Row(
          children: [
            _bone(boneColor, width: 40, height: 40, radius: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bone(boneColor, width: 132, height: 13, radius: 6),
                  const SizedBox(height: 7),
                  _bone(boneColor, width: 88, height: 10, radius: 5),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _bone(boneColor, width: 68, height: 14, radius: 7),
          ],
        );
        break;
    }

    final effectiveOpacity = _sharedOpacity ?? _curvedOpacity!;
    return RepaintBoundary(
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: effectiveOpacity,
          child: Container(
            height: widget.height,
            padding: content != null ? AppLayout.paddingAllL : null,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppLayout.radiusL),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
