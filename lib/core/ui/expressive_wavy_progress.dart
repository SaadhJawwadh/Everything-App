import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_layout.dart';

/// Material 3 Expressive Animated Sinusoidal Wavy Linear Progress Indicator.
class ExpressiveWavyLinearProgress extends StatefulWidget {
  final double? value;
  final Color? color;
  final Color? backgroundColor;
  final double height;
  final String? semanticLabel;

  const ExpressiveWavyLinearProgress({
    super.key,
    this.value,
    this.color,
    this.backgroundColor,
    this.height = 6.0,
    this.semanticLabel,
  });

  @override
  State<ExpressiveWavyLinearProgress> createState() =>
      _ExpressiveWavyLinearProgressState();
}

class _ExpressiveWavyLinearProgressState
    extends State<ExpressiveWavyLinearProgress>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  void _syncTicker(BuildContext context) {
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final double? val = widget.value;
    final bool shouldAnimate = !reduceMotion &&
        (val == null || (val > 0.0 && val < 1.0));
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      if (reduceMotion) {
        _controller.value = 0.0;
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker(context);
  }

  @override
  void didUpdateWidget(covariant ExpressiveWavyLinearProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _syncTicker(context);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primary = widget.color ?? colorScheme.primary;
    final bg = widget.backgroundColor ?? colorScheme.surfaceContainerHighest;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final textDirection = Directionality.of(context);

    final int? percent = widget.value != null
        ? (widget.value!.clamp(0.0, 1.0) * 100).round()
        : null;

    return Semantics(
      label: widget.semanticLabel ?? 'Progress indicator',
      value: percent != null ? '$percent%' : 'In progress',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height + 6.0),
          painter: _WavyProgressPainter(
            progress: widget.value,
            animation: _controller,
            color: primary,
            backgroundColor: bg,
            strokeWidth: widget.height,
            textDirection: textDirection,
            reduceMotion: reduceMotion,
          ),
        ),
      ),
    );
  }
}

class _WavyProgressPainter extends CustomPainter {
  final double? progress;
  final Animation<double> animation;
  final Color color;
  final Color backgroundColor;
  final double strokeWidth;
  final TextDirection textDirection;
  final bool reduceMotion;

  _WavyProgressPainter({
    required this.progress,
    required this.animation,
    required this.color,
    required this.backgroundColor,
    required this.strokeWidth,
    required this.textDirection,
    required this.reduceMotion,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= strokeWidth) return;
    final double midY = size.height / 2;
    final double minX = strokeWidth / 2;
    final double maxX = size.width - strokeWidth / 2;
    final double usableWidth = maxX - minX;
    final bool isRtl = textDirection == TextDirection.rtl;

    // Background track
    final Paint bgPaint = Paint()
      ..color = backgroundColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(minX, midY),
      Offset(maxX, midY),
      bgPaint,
    );

    final Paint activePaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    double segStart;
    double segEnd;

    if (progress != null) {
      final double clamped = progress!.clamp(0.0, 1.0);
      if (clamped <= 0.0) return;
      final double span = usableWidth * clamped;
      if (isRtl) {
        segEnd = maxX;
        segStart = (maxX - span).clamp(minX, maxX);
      } else {
        segStart = minX;
        segEnd = (minX + span).clamp(minX, maxX);
      }
    } else if (reduceMotion) {
      // Static calm centered indicator bar when OS reduce motion is active.
      final double span = usableWidth * 0.38;
      segStart = minX + (usableWidth - span) * 0.5;
      segEnd = segStart + span;
    } else {
      // Traveling segment across the track for indeterminate progress.
      final double t = animation.value;
      final double head = (-0.35 + t * 1.35).clamp(0.0, 1.0);
      final double tail = (head - 0.35).clamp(0.0, 1.0);
      if (isRtl) {
        segStart = maxX - usableWidth * head;
        segEnd = maxX - usableWidth * tail;
      } else {
        segStart = minX + usableWidth * tail;
        segEnd = minX + usableWidth * head;
      }
    }

    if ((segEnd - segStart) < 1.0) {
      canvas.drawCircle(
        Offset(isRtl ? segEnd : segStart, midY),
        strokeWidth / 2,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
      return;
    }

    if (reduceMotion) {
      canvas.drawLine(Offset(segStart, midY), Offset(segEnd, midY), activePaint);
      return;
    }

    const double wavelength = 20.0;
    const double amplitude = 3.0;
    final double phase = animation.value * 2 * math.pi;

    double evalY(double x) {
      final double relX = isRtl ? (maxX - x) : (x - minX);
      return midY +
          amplitude * math.sin((relX / wavelength) * 2 * math.pi - phase);
    }

    final Path wavePath = Path()..moveTo(segStart, evalY(segStart));
    for (double x = segStart + 2.0; x < segEnd; x += 2.0) {
      wavePath.lineTo(x, evalY(x));
    }
    wavePath.lineTo(segEnd, evalY(segEnd));

    canvas.drawPath(wavePath, activePaint);
  }

  @override
  bool shouldRepaint(covariant _WavyProgressPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}
