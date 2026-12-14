import 'package:flutter/material.dart';
import 'dart:math' as math;

class MoonPhaseWidget extends StatelessWidget {
  final double phase; // 0.0 (New Moon) -> 0.5 (Full Moon) -> 1.0 (New Moon)
  final double size;
  final Color? moonColor;
  final Color? shadowColor;

  const MoonPhaseWidget({
    super.key,
    required this.phase,
    this.size = 100,
    this.moonColor,
    this.shadowColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final resolvedMoonColor =
        moonColor ?? theme.colorScheme.primaryContainer.withValues(alpha: 0.9);
    final resolvedShadowColor = shadowColor ??
        (isDark
            ? theme.colorScheme.surfaceContainerHighest
            : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.16));

    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: resolvedMoonColor.withValues(alpha: isDark ? 0.28 : 0.18),
              blurRadius: 18,
              spreadRadius: 1,
            ),
          ],
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(size, size),
            painter: MoonPhasePainter(
              phase: phase.clamp(0.0, 1.0),
              moonColor: resolvedMoonColor,
              shadowColor: resolvedShadowColor,
              ringColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

class MoonPhasePainter extends CustomPainter {
  final double phase; // 0.0 to 1.0
  final Color moonColor;
  final Color shadowColor;
  final Color? ringColor;

  MoonPhasePainter({
    required this.phase,
    required this.moonColor,
    required this.shadowColor,
    this.ringColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2;
    final radius = outerRadius - 4.0;

    // 28-day cycle orbital track & progress arc outside the moon disc
    final orbitalRect = Rect.fromCircle(center: center, radius: outerRadius - 1.5);
    final orbitalTrackPaint = Paint()
      ..color = ringColor ?? moonColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, outerRadius - 1.5, orbitalTrackPaint);

    if (phase > 0.0) {
      final orbitalArcPaint = Paint()
        ..color = moonColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.2;
      canvas.drawArc(
        orbitalRect,
        -math.pi / 2,
        2 * math.pi * phase.clamp(0.02, 1.0),
        false,
        orbitalArcPaint,
      );
    }

    final paintShadow = Paint()
      ..color = shadowColor
      ..style = PaintingStyle.fill;

    final paintMoon = Paint()
      ..color = moonColor
      ..style = PaintingStyle.fill;

    final paintOutline = Paint()
      ..color = moonColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Draw unlit background (full circle) & subtle outline ring
    canvas.drawCircle(center, radius, paintShadow);
    canvas.drawCircle(center, radius, paintOutline);

    if (phase == 0.0 || phase == 1.0) {
      return;
    } else if (phase == 0.5) {
      canvas.drawCircle(center, radius, paintMoon);
      return;
    }

    final isWaxing = phase < 0.5;
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (isWaxing) {
      canvas.drawArc(rect, -math.pi / 2, math.pi, true, paintMoon);

      final double control = (phase - 0.25) / 0.25; // -1.0 to 1.0
      if (control < 0) {
        final ellipseWidth = radius * (-control);
        final ellipseRect = Rect.fromLTRB(center.dx - ellipseWidth, center.dy - radius, center.dx + ellipseWidth, center.dy + radius);
        canvas.drawArc(ellipseRect, -math.pi / 2, math.pi, true, paintShadow);
      } else {
        final ellipseWidth = radius * control;
        final ellipseRect = Rect.fromLTRB(center.dx - ellipseWidth, center.dy - radius, center.dx + ellipseWidth, center.dy + radius);
        canvas.drawArc(ellipseRect, math.pi / 2, math.pi, true, paintMoon);
      }
    } else {
      canvas.drawArc(rect, math.pi / 2, math.pi, true, paintMoon);

      final double control = (phase - 0.75) / 0.25; // -1.0 to 1.0
      if (control < 0) {
        final ellipseWidth = radius * (-control);
        final ellipseRect = Rect.fromLTRB(center.dx - ellipseWidth, center.dy - radius, center.dx + ellipseWidth, center.dy + radius);
        canvas.drawArc(ellipseRect, -math.pi / 2, math.pi, true, paintMoon);
      } else {
        final ellipseWidth = radius * control;
        final ellipseRect = Rect.fromLTRB(center.dx - ellipseWidth, center.dy - radius, center.dx + ellipseWidth, center.dy + radius);
        canvas.drawArc(ellipseRect, math.pi / 2, math.pi, true, paintShadow);
      }
    }
  }

  @override
  bool shouldRepaint(covariant MoonPhasePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.moonColor != moonColor ||
        oldDelegate.shadowColor != shadowColor ||
        oldDelegate.ringColor != ringColor;
  }
}
