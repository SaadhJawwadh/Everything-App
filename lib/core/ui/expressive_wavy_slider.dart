import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/app_haptics.dart';
import '../theme/app_layout.dart';

/// Material 3 Expressive Tactile Sinusoidal Wavy Slider.
/// Renders an oscillating sinusoidal wave along the active track with an M3
/// vertical pill handle and smooth amplitude damping on release.
class ExpressiveWavySlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final SemanticFormatterCallback? semanticFormatterCallback;
  final Color? activeColor;
  final Color? inactiveColor;

  const ExpressiveWavySlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.onChangeEnd,
    this.semanticFormatterCallback,
    this.activeColor,
    this.inactiveColor,
  });

  @override
  State<ExpressiveWavySlider> createState() => _ExpressiveWavySliderState();
}

class _ExpressiveWavySliderState extends State<ExpressiveWavySlider>
    with TickerProviderStateMixin {
  late AnimationController _waveController;
  late AnimationController _amplitudeController;
  int? _lastStepIndex;
  double? _lastBoundHit;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _amplitudeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 0.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && _waveController.isAnimating) {
          _waveController.stop();
        }
      });

    if (widget.divisions != null && widget.divisions! > 0) {
      _lastStepIndex = _computeStep(widget.value);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppLayout.shouldReduceMotion(context)) {
      if (_waveController.isAnimating) _waveController.stop();
      if (_amplitudeController.isAnimating || _amplitudeController.value != 0.0) {
        _amplitudeController.stop();
        _amplitudeController.value = 0.0;
      }
    }
  }

  int _computeStep(double val) {
    if (widget.divisions == null || widget.divisions! <= 0) return 0;
    final range = widget.max - widget.min;
    if (range <= 0) return 0;
    return ((val - widget.min) / range * widget.divisions!).round();
  }

  @override
  void dispose() {
    _amplitudeController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final active = widget.activeColor ?? colorScheme.primary;
    final inactive = widget.inactiveColor ?? colorScheme.surfaceContainerHighest;
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_waveController, _amplitudeController]),
        builder: (context, child) {
          final double ampFactor = reduceMotion ? 0.0 : _amplitudeController.value;
          return SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6.0,
              trackShape: _WavySliderTrackShape(
                waveAnimation: _waveController.value,
                amplitudeFactor: ampFactor,
                activeColor: active,
                inactiveColor: inactive,
                thumbGap: 6.0,
              ),
              thumbColor: active,
              thumbShape: const _ExpressiveCapsuleThumbShape(),
              overlayColor: active.withValues(alpha: 0.14),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 22.0),
            ),
            child: Slider(
              value: widget.value.clamp(widget.min, widget.max),
              min: widget.min,
              max: widget.max,
              divisions: widget.divisions,
              semanticFormatterCallback: widget.semanticFormatterCallback,
              onChangeStart: (_) {
                if (!reduceMotion) {
                  if (!_waveController.isAnimating) {
                    _waveController.repeat();
                  }
                  _amplitudeController.forward();
                }
              },
              onChanged: (val) {
                if (widget.divisions != null && widget.divisions! > 0) {
                  final currentStep = _computeStep(val);
                  if (_lastStepIndex != null && currentStep != _lastStepIndex) {
                    AppHaptics.selectionClick();
                  }
                  _lastStepIndex = currentStep;
                } else {
                  const double threshold = 1e-4;
                  final bool atMin = (val - widget.min).abs() <= threshold;
                  final bool atMax = (val - widget.max).abs() <= threshold;

                  if (atMin && _lastBoundHit != widget.min) {
                    AppHaptics.selectionClick();
                    _lastBoundHit = widget.min;
                  } else if (atMax && _lastBoundHit != widget.max) {
                    AppHaptics.selectionClick();
                    _lastBoundHit = widget.max;
                  } else if (!atMin && !atMax) {
                    _lastBoundHit = null;
                  }
                }
                widget.onChanged(val);
              },
              onChangeEnd: (val) {
                if (reduceMotion) {
                  _waveController.stop();
                  _amplitudeController.value = 0.0;
                } else {
                  _amplitudeController.reverse();
                }
                _lastStepIndex = widget.divisions != null && widget.divisions! > 0
                    ? _computeStep(val)
                    : null;
                _lastBoundHit = null;
                widget.onChangeEnd?.call(val);
              },
            ),
          );
        },
      ),
    );
  }
}

class _ExpressiveCapsuleThumbShape extends SliderComponentShape {
  const _ExpressiveCapsuleThumbShape();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(16, 36);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final double width = 4.0 + (2.0 * activationAnimation.value);
    final double height = 34.0 + (4.0 * activationAnimation.value);
    final RRect thumb = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: width, height: height),
      Radius.circular(width),
    );
    final Paint paint = Paint()
      ..color = sliderTheme.thumbColor ?? Colors.blue
      ..style = PaintingStyle.fill;
    context.canvas.drawRRect(thumb, paint);
  }
}

class _WavySliderTrackShape extends SliderTrackShape with BaseSliderTrackShape {
  final double waveAnimation;
  final double amplitudeFactor;
  final Color activeColor;
  final Color inactiveColor;
  final double thumbGap;

  _WavySliderTrackShape({
    required this.waveAnimation,
    required this.amplitudeFactor,
    required this.activeColor,
    required this.inactiveColor,
    required this.thumbGap,
  });

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    final Rect trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );

    final Paint inactivePaint = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round;

    final Paint activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round;

    final bool isRtl = textDirection == TextDirection.rtl;

    // Inactive flat track with M3 handle gap
    final double inactiveStartX = isRtl
        ? trackRect.left
        : math.min(trackRect.right, thumbCenter.dx + thumbGap);
    final double inactiveEndX = isRtl
        ? math.max(trackRect.left, thumbCenter.dx - thumbGap)
        : trackRect.right;
    if (inactiveEndX > inactiveStartX) {
      context.canvas.drawLine(
        Offset(inactiveStartX, trackRect.center.dy),
        Offset(inactiveEndX, trackRect.center.dy),
        inactivePaint,
      );
    }

    // Active track with M3 handle gap & smooth edge-tapered sinusoidal wave
    final double startX = isRtl
        ? math.min(trackRect.right, thumbCenter.dx + thumbGap)
        : trackRect.left;
    final double endX = isRtl
        ? trackRect.right
        : math.max(trackRect.left, thumbCenter.dx - thumbGap);

    if (endX <= startX) return;

    if (amplitudeFactor <= 0.01) {
      context.canvas.drawLine(
        Offset(startX, trackRect.center.dy),
        Offset(endX, trackRect.center.dy),
        activePaint,
      );
      return;
    }

    final Path wavePath = Path();
    const double wavelength = 18.0;
    final double maxAmplitude = 3.2 * amplitudeFactor;
    final double phase = waveAnimation * 2 * math.pi;
    final double span = endX - startX;

    double evalY(double x) {
      final double relativeX = isRtl ? (endX - x) : (x - startX);
      final double norm = (relativeX / span).clamp(0.0, 1.0);
      final double taper = math.sin(norm * math.pi);
      return trackRect.center.dy +
          (maxAmplitude * taper) *
              math.sin((relativeX / wavelength) * 2 * math.pi - phase);
    }

    wavePath.moveTo(startX, evalY(startX));
    for (double x = startX + 2.0; x < endX; x += 2.0) {
      wavePath.lineTo(x, evalY(x));
    }
    wavePath.lineTo(endX, evalY(endX));

    context.canvas.drawPath(wavePath, activePaint);
  }
}
