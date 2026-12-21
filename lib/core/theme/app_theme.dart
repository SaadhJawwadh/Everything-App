import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/cupertino.dart';
import 'package:animations/animations.dart';
import 'app_layout.dart';
import 'variable_font_text_style.dart';

/// Semantic color roles not covered by [ColorScheme] (success/income,
/// cycle phases; destructive already maps to [ColorScheme.error]).
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color success;
  final Color phaseMenstrual;
  final Color phaseFollicular;
  final Color phaseOvulatory;
  final Color phaseLuteal;

  const AppSemanticColors({
    required this.success,
    required this.phaseMenstrual,
    required this.phaseFollicular,
    required this.phaseOvulatory,
    required this.phaseLuteal,
  });

  static const light = AppSemanticColors(
    success: Color(0xFF146C32),
    phaseMenstrual: Color(0xFFD32F2F),
    phaseFollicular: Color(0xFF1976D2),
    phaseOvulatory: Color(0xFFC65100),
    phaseLuteal: Color(0xFF7B1FA2),
  );
  static const dark = AppSemanticColors(
    success: Color(0xFF4CAF50), // M3 Harmonized Success Green
    phaseMenstrual: Color(0xFFEF9A9A),
    phaseFollicular: Color(0xFF90CAF9),
    phaseOvulatory: Color(0xFFFFCC80),
    phaseLuteal: Color(0xFFCE93D8),
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? phaseMenstrual,
    Color? phaseFollicular,
    Color? phaseOvulatory,
    Color? phaseLuteal,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      phaseMenstrual: phaseMenstrual ?? this.phaseMenstrual,
      phaseFollicular: phaseFollicular ?? this.phaseFollicular,
      phaseOvulatory: phaseOvulatory ?? this.phaseOvulatory,
      phaseLuteal: phaseLuteal ?? this.phaseLuteal,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      phaseMenstrual: Color.lerp(phaseMenstrual, other.phaseMenstrual, t)!,
      phaseFollicular: Color.lerp(phaseFollicular, other.phaseFollicular, t)!,
      phaseOvulatory: Color.lerp(phaseOvulatory, other.phaseOvulatory, t)!,
      phaseLuteal: Color.lerp(phaseLuteal, other.phaseLuteal, t)!,
    );
  }
}

class AppTheme {
  // Font Family Single Source of Truth Constants
  static const String fontGoogleSansFlex = 'Google Sans Flex';
  static const String fontInter = 'Inter';
  static const String fontNotoSansTamil = 'Noto Sans Tamil';
  static const String fontNotoSerifTamil = 'Noto Serif Tamil';

  static const List<String> fontFallbacks = [
    fontNotoSansTamil,
    fontInter,
    'Roboto',
    'sans-serif',
  ];

  static List<FontVariation> buildFontVariations({
    required double size,
    required Brightness brightness,
    double? weight,
    double? grade,
    double? round,
  }) {
    return [
      if (weight != null) FontVariation('wght', weight),
      FontVariation('opsz', size.clamp(8.0, 144.0)),
      FontVariation('GRAD', grade ?? (brightness == Brightness.dark ? 15.0 : 0.0)),
      if (round != null) FontVariation('ROND', round),
    ];
  }

  static List<FontVariation> _buildFontVariations({
    required double size,
    required Brightness brightness,
    double? weight,
    double? grade,
    double? round,
  }) =>
      buildFontVariations(
        size: size,
        brightness: brightness,
        weight: weight,
        grade: grade,
        round: round,
      );

  // Note Color Seeds (Material 3 Expressive Curated Palette)
  static const List<Color> noteColors = [
    Color(0x00000000), // System Default (0)
    Color(0xFFE06D53), // Coral Dusk
    Color(0xFFD9779B), // Soft Rose
    Color(0xFF9E7BB5), // Lavender Dusk
    Color(0xFF6A7EC0), // Indigo Dusk
    Color(0xFF5194B6), // Sky Blue
    Color(0xFF4E9F90), // Sage Teal
    Color(0xFF5A9E75), // Emerald
    Color(0xFF86A148), // Olive Green
    Color(0xFFD49339), // Amber Harvest
    Color(0xFFC86F4B), // Terracotta
    Color(0xFF917265), // Warm Brown
    Color(0xFF758596), // Slate Blue
  ];

  static final Map<(int, Brightness), ColorScheme> _seedSchemeCache = {};
  static final Map<(ColorScheme?, Brightness, bool), ThemeData> _themeCache = {};

  /// Returns a memoized [ColorScheme.fromSeed] for [colorValue] and [brightness]
  /// so scrolling note cards and tag chips avoid repeated HCT palette generation.
  static ColorScheme cachedSeedScheme(int colorValue, Brightness brightness) {
    final key = (colorValue, brightness);
    final cached = _seedSchemeCache[key];
    if (cached != null) return cached;
    if (_seedSchemeCache.length >= 64) {
      _seedSchemeCache.remove(_seedSchemeCache.keys.first);
    }
    final scheme = ColorScheme.fromSeed(
      seedColor: Color(colorValue),
      brightness: brightness,
    );
    _seedSchemeCache[key] = scheme;
    return scheme;
  }

  static ThemeData createTheme(
    ColorScheme? dynamicColorScheme,
    Brightness brightness, {
    bool oledDarkMode = false,
  }) {
    final isOled = brightness == Brightness.dark && oledDarkMode;
    final cacheKey = (dynamicColorScheme, brightness, isOled);
    final cachedTheme = _themeCache[cacheKey];
    if (cachedTheme != null) return cachedTheme;

    ColorScheme scheme;

    if (dynamicColorScheme != null) {
      final hasFlatSurfaceTiers =
          dynamicColorScheme.surfaceContainerLow == dynamicColorScheme.surface ||
          dynamicColorScheme.surfaceContainer == dynamicColorScheme.surface ||
          dynamicColorScheme.surfaceContainerHigh == dynamicColorScheme.surfaceContainer ||
          dynamicColorScheme.surfaceContainerHighest == dynamicColorScheme.surfaceContainerHigh;
      if (hasFlatSurfaceTiers) {
        final seeded = ColorScheme.fromSeed(
          seedColor: dynamicColorScheme.primary,
          brightness: brightness,
        );
        scheme = dynamicColorScheme.copyWith(
          surface: seeded.surface,
          surfaceContainerLowest: seeded.surfaceContainerLowest,
          surfaceContainerLow: seeded.surfaceContainerLow,
          surfaceContainer: seeded.surfaceContainer,
          surfaceContainerHigh: seeded.surfaceContainerHigh,
          surfaceContainerHighest: seeded.surfaceContainerHighest,
        );
      } else {
        scheme = dynamicColorScheme;
      }
    } else {
      // Fallback Schemes
      if (brightness == Brightness.dark) {
        scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF6750A4), // M3 Violet Dusk Seed
          brightness: Brightness.dark,
        ).copyWith(
          surface: const Color(0xFF141318), // Soft Charcoal Dark Slate
          surfaceContainerLow: const Color(0xFF1C1A22),
          surfaceContainer: const Color(0xFF211F28),
          surfaceContainerHigh: const Color(0xFF2B2834),
          surfaceContainerHighest: const Color(0xFF363442),
          onSurface: const Color(0xFFE6E1E5),
          onSurfaceVariant: const Color(0xFFCAC4D0),
        );
      } else {
        scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF6750A4),
          brightness: brightness,
        );
      }
    }

    if (isOled) {
      scheme = scheme.copyWith(
        surface: Colors.black,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: const Color(0xFF0E0E13),
        surfaceContainer: const Color(0xFF121218),
        surfaceContainerHigh: const Color(0xFF191920),
        surfaceContainerHighest: const Color(0xFF22222B),
        outlineVariant: const Color(0xFF3A3944),
      );
    }

    final rawBaseTextTheme = (brightness == Brightness.dark
            ? ThemeData.dark()
            : ThemeData.light())
        .textTheme;

    // Body prose defaults to bundled Inter Regular (400) without faux-bold synthesis.
    final baseTextTheme = rawBaseTextTheme.apply(
      fontFamily: fontInter,
      fontFamilyFallback: fontFallbacks,
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    double displayTracking(TextStyle? style, double fallbackSize) {
      return (style?.fontSize ?? fallbackSize) * -0.02;
    }

    TextStyle variableRole(
      TextStyle? base, {
      required double size,
      required FontWeight weight,
      double? letterSpacing,
      double? round,
    }) {
      return VariableFontTextStyle(
        color: base?.color ?? scheme.onSurface,
        fontSize: base?.fontSize ?? size,
        fontWeight: weight,
        fontStyle: base?.fontStyle,
        letterSpacing: letterSpacing ?? base?.letterSpacing,
        wordSpacing: base?.wordSpacing,
        textBaseline: base?.textBaseline,
        height: base?.height,
        leadingDistribution: base?.leadingDistribution,
        fontFamily: fontGoogleSansFlex,
        fontFamilyFallback: fontFallbacks,
        fontVariations: _buildFontVariations(
          size: size,
          brightness: brightness,
          weight: weight.value.toDouble(),
          round: round,
        ),
      );
    }

    // UI chrome & display/headings standardize onto the full variable Google Sans Flex font.
    final textTheme = baseTextTheme.copyWith(
      displayLarge: variableRole(
        baseTextTheme.displayLarge,
        size: 57.0,
        weight: FontWeight.w400,
        letterSpacing: displayTracking(baseTextTheme.displayLarge, 57.0),
      ),
      displayMedium: variableRole(
        baseTextTheme.displayMedium,
        size: 45.0,
        weight: FontWeight.w400,
        letterSpacing: displayTracking(baseTextTheme.displayMedium, 45.0),
      ),
      displaySmall: variableRole(
        baseTextTheme.displaySmall,
        size: 36.0,
        weight: FontWeight.w400,
        letterSpacing: displayTracking(baseTextTheme.displaySmall, 36.0),
      ),
      headlineLarge: variableRole(
        baseTextTheme.headlineLarge,
        size: 32.0,
        weight: FontWeight.w600,
        letterSpacing: displayTracking(baseTextTheme.headlineLarge, 32.0),
      ),
      headlineMedium: variableRole(
        baseTextTheme.headlineMedium,
        size: 28.0,
        weight: FontWeight.w600,
        letterSpacing: displayTracking(baseTextTheme.headlineMedium, 28.0),
      ),
      headlineSmall: variableRole(
        baseTextTheme.headlineSmall,
        size: 24.0,
        weight: FontWeight.w600,
        letterSpacing: displayTracking(baseTextTheme.headlineSmall, 24.0),
      ),
      titleLarge: variableRole(
        baseTextTheme.titleLarge,
        size: 22.0,
        weight: FontWeight.w600,
      ),
      titleMedium: variableRole(
        baseTextTheme.titleMedium,
        size: 16.0,
        weight: FontWeight.w500,
      ),
      titleSmall: variableRole(
        baseTextTheme.titleSmall,
        size: 14.0,
        weight: FontWeight.w500,
        round: 50.0,
      ),
      labelLarge: variableRole(
        baseTextTheme.labelLarge,
        size: 14.0,
        weight: FontWeight.w500,
        round: 50.0,
      ),
      labelMedium: variableRole(
        baseTextTheme.labelMedium,
        size: 12.0,
        weight: FontWeight.w500,
        round: 50.0,
      ),
      labelSmall: variableRole(
        baseTextTheme.labelSmall,
        size: 11.0,
        weight: FontWeight.w500,
        round: 50.0,
      ),
    );

    final builtTheme = ThemeData(
      useMaterial3: true,
      splashFactory: InkSparkle.splashFactory,
      splashColor: scheme.primary.withValues(alpha: 0.12),
      highlightColor: scheme.primary.withValues(alpha: 0.08),
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surface,
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: const CircleBorder(),
          minimumSize: const Size(48, 48),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarBrightness: brightness,
          statusBarIconBrightness: brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
          systemStatusBarContrastEnforced: false,
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontFamily: fontGoogleSansFlex,
          fontFamilyFallback: fontFallbacks,
          fontWeight: FontWeight.bold,
          fontVariations: _buildFontVariations(size: 22.0, brightness: brightness, weight: 700),
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerHigh,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusL),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: brightness == Brightness.dark ? 0.35 : 0.50,
            ),
            width: 1.0,
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        elevation: 3,
        shadowColor: scheme.shadow.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusXL),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        labelTextStyle: WidgetStateProperty.all(
          textTheme.bodyMedium?.copyWith(
            fontFamily: fontGoogleSansFlex,
            fontFamilyFallback: fontFallbacks,
            fontWeight: FontWeight.w500,
            fontVariations: _buildFontVariations(size: 14.0, brightness: brightness, weight: 500),
            color: scheme.onSurface,
          ),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStateProperty.all(scheme.surfaceContainerHigh),
          elevation: WidgetStateProperty.all(3),
          shadowColor: WidgetStateProperty.all(scheme.shadow.withValues(alpha: 0.15)),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppLayout.radiusXL),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.35),
                width: 1,
              ),
            ),
          ),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 8, horizontal: 4)),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(scheme.surfaceContainerHigh),
          elevation: WidgetStateProperty.all(3),
          shadowColor: WidgetStateProperty.all(scheme.shadow.withValues(alpha: 0.15)),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppLayout.radiusXL),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.35),
                width: 1,
              ),
            ),
          ),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 8, horizontal: 4)),
        ),
        textStyle: textTheme.bodyMedium?.copyWith(
          fontFamily: fontGoogleSansFlex,
          fontFamilyFallback: fontFallbacks,
          fontWeight: FontWeight.w500,
          fontVariations: _buildFontVariations(size: 14.0, brightness: brightness, weight: 500),
          color: scheme.onSurface,
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size(0, 48)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        elevation: 4,
        shape: const StadiumBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size(0, 48)),
          shape: WidgetStateProperty.all(const StadiumBorder()),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
          borderSide: BorderSide(color: scheme.primary, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
          borderSide: BorderSide(color: scheme.error, width: 2.0),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        hintStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Icon(Icons.check_rounded);
          }
          return const Icon(Icons.close_rounded);
        }),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: scheme.onSecondaryContainer, size: 24);
          }
          return IconThemeData(color: scheme.onSurfaceVariant, size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return (textTheme.labelMedium ?? const TextStyle()).copyWith(
            fontFamily: fontGoogleSansFlex,
            fontFamilyFallback: fontFallbacks,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontVariations: [
              FontVariation('wght', isSelected ? 700.0 : 500.0),
              const FontVariation('opsz', 12.0),
              FontVariation('GRAD', isSelected ? 40.0 : (brightness == Brightness.dark ? 15.0 : 0.0)),
              const FontVariation('ROND', 50.0),
            ],
            color: isSelected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(color: scheme.onSecondaryContainer, size: 24),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 24),
        selectedLabelTextStyle: (textTheme.labelMedium ?? const TextStyle()).copyWith(
          fontFamily: fontGoogleSansFlex,
          fontFamilyFallback: fontFallbacks,
          fontWeight: FontWeight.bold,
          fontVariations: [
            const FontVariation('wght', 700.0),
            const FontVariation('opsz', 12.0),
            const FontVariation('GRAD', 40.0),
            const FontVariation('ROND', 50.0),
          ],
          color: scheme.onSurface,
        ),
        unselectedLabelTextStyle: (textTheme.labelMedium ?? const TextStyle()).copyWith(
          fontFamily: fontGoogleSansFlex,
          fontFamilyFallback: fontFallbacks,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        labelStyle: textTheme.labelLarge,
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        elevation: 1,
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        dragHandleSize: const Size(36, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppLayout.radiusXXL),
          ),
        ),
        constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
            width: 1.0,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.35),
        thickness: 1.0,
        space: 1.0,
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: scheme.primary.withValues(alpha: 0.3),
        selectionHandleColor: scheme.primary,
        cursorColor: scheme.primary,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        contentTextStyle: (textTheme.bodyMedium ?? const TextStyle()).copyWith(
          fontFamily: fontGoogleSansFlex,
          fontFamilyFallback: fontFallbacks,
          color: scheme.onInverseSurface,
          fontWeight: FontWeight.w500,
          fontVariations: _buildFontVariations(size: 14.0, brightness: brightness, weight: 500),
        ),
        actionTextColor: scheme.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppLayout.radiusM),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        linearMinHeight: 6.0,
        borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
        strokeCap: StrokeCap.round,
        stopIndicatorColor: scheme.primary,
        stopIndicatorRadius: 3.0,
        trackGap: 4.0,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        showDuration: const Duration(milliseconds: 1500),
        textStyle: textTheme.labelSmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(AppLayout.radiusS),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeThroughPageTransitionsBuilder(),
          TargetPlatform.windows: FadeThroughPageTransitionsBuilder(),
        },
      ),
      extensions: [
        brightness == Brightness.dark ? AppSemanticColors.dark : AppSemanticColors.light,
      ],
    );
    if (_themeCache.length >= 8) {
      _themeCache.remove(_themeCache.keys.first);
    }
    _themeCache[cacheKey] = builtTheme;
    return builtTheme;
  }
}
