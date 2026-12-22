import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// A zero-field [TextStyle] subclass for `Google Sans Flex` that keeps
/// variable-font axes (`wght`, `opsz`, `GRAD`, `ROND`) synchronized whenever
/// widgets call `.copyWith(fontWeight: ...)`, `.copyWith(fontSize: ...)`,
/// `.apply(...)`, or `.merge(...)`.
///
/// Overrides [getTextStyle] and [getParagraphStyle] so the engine receives
/// `FontWeight.w400` alongside the explicit `wght` variation, eliminating
/// SkParagraph faux-bold compounding while preserving [TextStyle.fontWeight]
/// on the Dart object for tests and style merging.
class VariableFontTextStyle extends TextStyle {
  const VariableFontTextStyle({
    super.inherit = true,
    super.color,
    super.backgroundColor,
    super.fontSize,
    super.fontWeight,
    super.fontStyle,
    super.letterSpacing,
    super.wordSpacing,
    super.textBaseline,
    super.height,
    super.leadingDistribution,
    super.locale,
    super.foreground,
    super.background,
    super.shadows,
    super.fontFeatures,
    super.fontVariations,
    super.decoration,
    super.decorationColor,
    super.decorationStyle,
    super.decorationThickness,
    super.debugLabel,
    super.fontFamily,
    super.fontFamilyFallback,
    super.package,
    super.overflow,
  });

  static const String _variableFamily = 'Google Sans Flex';

  static List<FontVariation>? _syncVariations({
    required List<FontVariation>? base,
    required List<FontVariation>? override,
    required FontWeight? weight,
    required double? size,
  }) {
    final source = override ?? base;
    if (source == null) return null;

    final hasExplicitOverrideWght =
        override != null && override.any((v) => v.axis == 'wght');
    final hasExplicitOverrideOpsz =
        override != null && override.any((v) => v.axis == 'opsz');

    final out = <FontVariation>[];
    bool wroteWght = false;
    bool wroteOpsz = false;

    for (final v in source) {
      if (v.axis == 'wght') {
        out.add(
          hasExplicitOverrideWght || weight == null
              ? v
              : FontVariation('wght', weight.value.toDouble()),
        );
        wroteWght = true;
      } else if (v.axis == 'opsz') {
        out.add(
          hasExplicitOverrideOpsz || size == null
              ? v
              : FontVariation('opsz', size.clamp(8.0, 144.0)),
        );
        wroteOpsz = true;
      } else {
        out.add(v);
      }
    }

    if (!wroteWght && weight != null) {
      out.add(FontVariation('wght', weight.value.toDouble()));
    }
    if (!wroteOpsz && size != null) {
      out.add(FontVariation('opsz', size.clamp(8.0, 144.0)));
    }
    return out;
  }

  @override
  TextStyle copyWith({
    bool? inherit,
    Color? color,
    Color? backgroundColor,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? wordSpacing,
    TextBaseline? textBaseline,
    double? height,
    TextLeadingDistribution? leadingDistribution,
    Locale? locale,
    Paint? foreground,
    Paint? background,
    List<Shadow>? shadows,
    List<FontFeature>? fontFeatures,
    List<FontVariation>? fontVariations,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
    double? decorationThickness,
    String? debugLabel,
    String? fontFamily,
    List<String>? fontFamilyFallback,
    String? package,
    TextOverflow? overflow,
  }) {
    final String? nextFamily = fontFamily ?? this.fontFamily;
    final bool switchingAwayFromVariable =
        fontFamily != null && nextFamily != _variableFamily;

    if (switchingAwayFromVariable) {
      return TextStyle(
        inherit: inherit ?? this.inherit,
        color: this.foreground == null && foreground == null
            ? color ?? this.color
            : null,
        backgroundColor: this.background == null && background == null
            ? backgroundColor ?? this.backgroundColor
            : null,
        fontSize: fontSize ?? this.fontSize,
        fontWeight: fontWeight ?? this.fontWeight,
        fontStyle: fontStyle ?? this.fontStyle,
        letterSpacing: letterSpacing ?? this.letterSpacing,
        wordSpacing: wordSpacing ?? this.wordSpacing,
        textBaseline: textBaseline ?? this.textBaseline,
        height: height ?? this.height,
        leadingDistribution: leadingDistribution ?? this.leadingDistribution,
        locale: locale ?? this.locale,
        foreground: foreground ?? this.foreground,
        background: background ?? this.background,
        shadows: shadows ?? this.shadows,
        fontFeatures: fontFeatures ?? this.fontFeatures,
        fontVariations: fontVariations,
        decoration: decoration ?? this.decoration,
        decorationColor: decorationColor ?? this.decorationColor,
        decorationStyle: decorationStyle ?? this.decorationStyle,
        decorationThickness: decorationThickness ?? this.decorationThickness,
        debugLabel: debugLabel ?? this.debugLabel,
        fontFamily: nextFamily,
        fontFamilyFallback: fontFamilyFallback ?? this.fontFamilyFallback,
        package: package,
        overflow: overflow ?? this.overflow,
      );
    }

    final effectiveWeight = fontWeight ?? this.fontWeight;
    final effectiveSize = fontSize ?? this.fontSize;
    final syncedVariations = _syncVariations(
      base: this.fontVariations,
      override: fontVariations,
      weight: effectiveWeight,
      size: effectiveSize,
    );

    return VariableFontTextStyle(
      inherit: inherit ?? this.inherit,
      color: this.foreground == null && foreground == null
          ? color ?? this.color
          : null,
      backgroundColor: this.background == null && background == null
          ? backgroundColor ?? this.backgroundColor
          : null,
      fontSize: effectiveSize,
      fontWeight: effectiveWeight,
      fontStyle: fontStyle ?? this.fontStyle,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      wordSpacing: wordSpacing ?? this.wordSpacing,
      textBaseline: textBaseline ?? this.textBaseline,
      height: height ?? this.height,
      leadingDistribution: leadingDistribution ?? this.leadingDistribution,
      locale: locale ?? this.locale,
      foreground: foreground ?? this.foreground,
      background: background ?? this.background,
      shadows: shadows ?? this.shadows,
      fontFeatures: fontFeatures ?? this.fontFeatures,
      fontVariations: syncedVariations,
      decoration: decoration ?? this.decoration,
      decorationColor: decorationColor ?? this.decorationColor,
      decorationStyle: decorationStyle ?? this.decorationStyle,
      decorationThickness: decorationThickness ?? this.decorationThickness,
      debugLabel: debugLabel ?? this.debugLabel,
      fontFamily: nextFamily,
      fontFamilyFallback: fontFamilyFallback ?? this.fontFamilyFallback,
      package: package,
      overflow: overflow ?? this.overflow,
    );
  }

  @override
  TextStyle apply({
    Color? color,
    Color? backgroundColor,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
    double decorationThicknessFactor = 1.0,
    double decorationThicknessDelta = 0.0,
    String? fontFamily,
    List<String>? fontFamilyFallback,
    double fontSizeFactor = 1.0,
    double fontSizeDelta = 0.0,
    int fontWeightDelta = 0,
    FontStyle? fontStyle,
    double letterSpacingFactor = 1.0,
    double letterSpacingDelta = 0.0,
    double wordSpacingFactor = 1.0,
    double wordSpacingDelta = 0.0,
    double heightFactor = 1.0,
    double heightDelta = 0.0,
    TextBaseline? textBaseline,
    TextLeadingDistribution? leadingDistribution,
    Locale? locale,
    List<Shadow>? shadows,
    List<FontFeature>? fontFeatures,
    List<FontVariation>? fontVariations,
    String? package,
    TextOverflow? overflow,
  }) {
    final nextSize =
        fontSize == null ? null : fontSize! * fontSizeFactor + fontSizeDelta;
    final nextWeight = fontWeight == null
        ? null
        : FontWeight.values[(FontWeight.values.indexOf(fontWeight!) + fontWeightDelta)
            .clamp(0, FontWeight.values.length - 1)];
    final nextFamily = fontFamily ?? this.fontFamily;
    final switchingAwayFromVariable =
        fontFamily != null && nextFamily != _variableFamily;

    final nextVariations = switchingAwayFromVariable
        ? fontVariations
        : _syncVariations(
            base: this.fontVariations,
            override: fontVariations,
            weight: nextWeight,
            size: nextSize,
          );

    final baseApplied = super.apply(
      color: color,
      backgroundColor: backgroundColor,
      decoration: decoration,
      decorationColor: decorationColor,
      decorationStyle: decorationStyle,
      decorationThicknessFactor: decorationThicknessFactor,
      decorationThicknessDelta: decorationThicknessDelta,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSizeFactor: fontSizeFactor,
      fontSizeDelta: fontSizeDelta,
      fontWeightDelta: fontWeightDelta,
      fontStyle: fontStyle,
      letterSpacingFactor: letterSpacingFactor,
      letterSpacingDelta: letterSpacingDelta,
      wordSpacingFactor: wordSpacingFactor,
      wordSpacingDelta: wordSpacingDelta,
      heightFactor: heightFactor,
      heightDelta: heightDelta,
      textBaseline: textBaseline,
      leadingDistribution: leadingDistribution,
      locale: locale,
      shadows: shadows,
      fontFeatures: fontFeatures,
      fontVariations: nextVariations,
      package: package,
      overflow: overflow,
    );

    if (switchingAwayFromVariable) {
      return baseApplied;
    }

    return VariableFontTextStyle(
      inherit: baseApplied.inherit,
      color: baseApplied.color,
      backgroundColor: baseApplied.backgroundColor,
      fontSize: baseApplied.fontSize,
      fontWeight: baseApplied.fontWeight,
      fontStyle: baseApplied.fontStyle,
      letterSpacing: baseApplied.letterSpacing,
      wordSpacing: baseApplied.wordSpacing,
      textBaseline: baseApplied.textBaseline,
      height: baseApplied.height,
      leadingDistribution: baseApplied.leadingDistribution,
      locale: baseApplied.locale,
      foreground: baseApplied.foreground,
      background: baseApplied.background,
      shadows: baseApplied.shadows,
      fontFeatures: baseApplied.fontFeatures,
      fontVariations: baseApplied.fontVariations,
      decoration: baseApplied.decoration,
      decorationColor: baseApplied.decorationColor,
      decorationStyle: baseApplied.decorationStyle,
      decorationThickness: baseApplied.decorationThickness,
      debugLabel: baseApplied.debugLabel,
      fontFamily: baseApplied.fontFamily,
      fontFamilyFallback: baseApplied.fontFamilyFallback,
      overflow: baseApplied.overflow,
    );
  }

  bool get _hasExplicitWght =>
      fontFamily == _variableFamily &&
      fontVariations != null &&
      fontVariations!.any((v) => v.axis == 'wght');

  @override
  ui.TextStyle getTextStyle({
    @Deprecated(
      'Use textScaler instead. '
      'Use of textScaleFactor was deprecated in preparation for the upcoming nonlinear text scaling support. '
      'This feature was deprecated after v3.12.0-2.0.pre.',
    )
    double textScaleFactor = 1.0,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final TextScaler effectiveScaler =
        textScaler == TextScaler.noScaling && textScaleFactor != 1.0
            ? TextScaler.linear(textScaleFactor)
            : textScaler;
    if (!_hasExplicitWght) {
      return super.getTextStyle(textScaler: effectiveScaler);
    }
    return TextStyle(
      inherit: inherit,
      color: color,
      backgroundColor: backgroundColor,
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
      wordSpacing: wordSpacing,
      textBaseline: textBaseline,
      height: height,
      leadingDistribution: leadingDistribution,
      locale: locale,
      foreground: foreground,
      background: background,
      shadows: shadows,
      fontFeatures: fontFeatures,
      fontVariations: fontVariations,
      decoration: decoration,
      decorationColor: decorationColor,
      decorationStyle: decorationStyle,
      decorationThickness: decorationThickness,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      overflow: overflow,
    ).getTextStyle(textScaler: effectiveScaler);
  }

  @override
  ui.ParagraphStyle getParagraphStyle({
    TextAlign? textAlign,
    TextDirection? textDirection,
    TextScaler textScaler = TextScaler.noScaling,
    String? ellipsis,
    int? maxLines,
    TextHeightBehavior? textHeightBehavior,
    Locale? locale,
    String? fontFamily,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? height,
    StrutStyle? strutStyle,
    // Typed as Object? for Flutter 3.44.x (CI) / 3.50+ compatibility: valid
    // contravariant supertype of ui.Hyphens? on 3.50+ without referencing
    // ui.Hyphens or forwarding `hyphens:` to super.getParagraphStyle on 3.44.x.
    Object? hyphens,
  }) {
    final FontWeight? effectivePassWeight =
        _hasExplicitWght && fontWeight == null ? FontWeight.w400 : fontWeight;
    return super.getParagraphStyle(
      textAlign: textAlign,
      textDirection: textDirection,
      textScaler: textScaler,
      ellipsis: ellipsis,
      maxLines: maxLines,
      textHeightBehavior: textHeightBehavior,
      locale: locale,
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: effectivePassWeight,
      fontStyle: fontStyle,
      height: height,
      strutStyle: strutStyle,
    );
  }
}
