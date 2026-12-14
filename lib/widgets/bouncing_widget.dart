import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_layout.dart';

/// Tactile spring-calibrated press scale wrapper.
///
/// Supports two non-conflicting roles:
/// - **Interactive Owner** (`onTap != null || onLongPress != null`, `passive: false`):
///   owns activation via `Material` + `InkWell` (providing `InkSparkle`, keyboard
///   `Enter`/`Space` focus, and Switch Access button semantics) paired with a
///   frame-1 `Listener` scale bounce (`0.97`).
/// - **Pure Decorator** (`passive: true` or no callbacks):
///   wraps existing interactive widgets (`AppMorphingFab`, `FilledButton`, `ListTile`)
///   with a non-competing translucent `Listener` so they keep native ripples,
///   semantics, and gesture-arena ownership while still gaining press scale.
class BouncingWidget extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleFactor;
  final bool passive;
  final bool enabled;
  final BorderRadius? borderRadius;
  final ShapeBorder? customBorder;

  const BouncingWidget({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleFactor = 0.97,
    this.passive = false,
    this.enabled = true,
    this.borderRadius,
    this.customBorder,
  }) : assert(
          !(passive && (onTap != null || onLongPress != null)),
          'BouncingWidget cannot be passive when onTap or onLongPress is set.',
        );

  @override
  State<BouncingWidget> createState() => _BouncingWidgetState();
}

class _BouncingWidgetState extends State<BouncingWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int? _activePointer;
  Offset? _downPosition;

  bool get _isPassive =>
      widget.passive || (widget.onTap == null && widget.onLongPress == null);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 160),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppLayout.shouldReduceMotion(context) && _controller.value != 0.0) {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled || _activePointer != null) return;
    _activePointer = event.pointer;
    _downPosition = event.position;
    _controller.forward();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer || _downPosition == null) return;
    if ((event.position - _downPosition!).distance > kTouchSlop) {
      _cancelPress();
    }
  }

  void _handlePointerUpOrCancel(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    _cancelPress();
  }

  void _cancelPress() {
    _activePointer = null;
    _downPosition = null;
    if (_controller.value > 0.0 || _controller.isAnimating) {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final shrinkDelta = (1.0 - widget.scaleFactor).clamp(0.01, 0.08);

    Widget content = widget.child;
    if (!_isPassive) {
      content = Semantics(
        button: true,
        enabled: widget.enabled,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: widget.borderRadius,
          clipBehavior:
              widget.borderRadius != null ? Clip.antiAlias : Clip.none,
          child: InkWell(
            onTap: widget.enabled ? widget.onTap : null,
            onLongPress: widget.enabled ? widget.onLongPress : null,
            borderRadius: widget.borderRadius,
            customBorder: widget.customBorder,
            child: content,
          ),
        ),
      );
    }

    if (reduceMotion || !widget.enabled) {
      return content;
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUpOrCancel,
      onPointerCancel: _handlePointerUpOrCancel,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final double scale;
          if (_controller.value == 0.0) {
            scale = 1.0;
          } else {
            final curved = _controller.status == AnimationStatus.reverse
                ? 1.0 -
                    AppLayout.curveStrongEaseOut
                        .transform(1.0 - _controller.value)
                : AppLayout.curveStrongEaseOut.transform(_controller.value);
            scale = 1.0 - (curved * shrinkDelta);
          }
          return Transform.scale(
            scale: scale,
            child: child,
          );
        },
        child: content,
      ),
    );
  }
}
