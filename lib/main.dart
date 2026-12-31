import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'services/sms_service.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/app_lock_screen.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:intl/intl.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:workmanager/workmanager.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'features/sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/providers/split_bill_provider.dart';
import 'package:note_taking_app/features/finances/providers/savings_goal_provider.dart';
import 'package:note_taking_app/features/health/providers/period_tracker_provider.dart';
import 'package:note_taking_app/features/voice/providers/voice_dictation_provider.dart';
import 'l10n/app_localizations.dart';

import 'package:flutter/foundation.dart';
import 'services/notification_service.dart';
import 'services/backup_service.dart' as backup;

import 'services/local_ai_service.dart';
import 'services/hybrid_local_ai_service.dart';
import 'data/repositories/recurring_rule_repository.dart';
import 'utils/widget_helper.dart';
import 'utils/app_globals.dart';

Future<void> _unlockHighRefreshRate() async {
  if (!kIsWeb && Platform.isAndroid) {
    try {
      await FlutterDisplayMode.setHighRefreshRate();
    } catch (e) {
      debugPrint('DisplayMode error: $e');
    }
  }
}

Future<void> _initializeBackgroundServices() async {
  try {
    await _unlockHighRefreshRate();
    await Future.wait([
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS))
        Workmanager().initialize(backup.callbackDispatcher).catchError((e) => debugPrint('Workmanager error: $e')),
      SmsService.init().catchError((e) => debugPrint('SmsService init error: $e')),
      RecurringRuleRepository.instance.materializeDueRules().catchError((e) {
        debugPrint('Materialize rules error: $e');
        return 0;
      }),
      if (!kIsWeb)
        NotificationService.initialize().catchError((e) => debugPrint('NotificationService error: $e')),
    ]).timeout(const Duration(seconds: 10), onTimeout: () {
      debugPrint('Background startup init timed out');
      return const [];
    });

    // Keep the finance widget's TODAY figure fresh across midnight even when
    // the app isn't opened; the widget redraws from prefs on its own cycle.
    // initialDelay keeps the task's first run (which opens the encrypted DB in
    // a background isolate) from racing the main isolate's DB open at cold
    // start — without it the two opens can deadlock before the first frame.
    if (!kIsWeb && Platform.isAndroid) {
      unawaited(
        Workmanager()
            .registerPeriodicTask(
              kWidgetRefreshTaskName,
              kWidgetRefreshTaskName,
              frequency: const Duration(hours: 4),
              initialDelay: const Duration(hours: 1),
              constraints: Constraints(networkType: NetworkType.notRequired),
              existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
            )
            .catchError((e) => debugPrint('Widget refresh task error: $e')),
      );
    }
  } catch (e) {
    debugPrint('Background initialization error: $e');
  }
}

Future<void> main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();

    // Optimize image cache limits to prevent memory pressure & OOM pauses
    PaintingBinding.instance.imageCache.maximumSizeBytes = 100 * 1024 * 1024; // 100 MB
    PaintingBinding.instance.imageCache.maximumSize = 100;

    // Edge-to-edge: draw behind the system bars with a transparent nav bar
    // (also the enforced default on Android 15+; this keeps older versions
    // consistent).
    if (!kIsWeb && Platform.isAndroid) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          systemStatusBarContrastEnforced: false,
        ),
      );
    }
  } catch (e) {
    debugPrint('Critical initialization error: $e');
  }

  // Pre-load persisted preferences before the first frame so AppLockScreen,
  // HomeScreen, theme, and native widget config never observe uninitialized
  // default flags (prevents cold-start lock bypass and premature widget
  // "Finances disabled" poisoning).
  final settingsProvider = SettingsProvider();
  try {
    await settingsProvider.initialized.timeout(const Duration(seconds: 2));
  } catch (e) {
    debugPrint('Settings pre-load wait failed: $e');
  }

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeBackgroundServices());
  });

  runApp(
    MultiProvider(
      providers: [
        Provider<LocalAiService>(create: (_) => HybridLocalAiService()),
        ChangeNotifierProvider<SettingsProvider>(
          create: (context) {
            final aiService = Provider.of<LocalAiService>(context, listen: false);
            settingsProvider.checkAiCoreSupport(aiService);
            return settingsProvider;
          },
        ),
        ChangeNotifierProvider(create: (_) => NoteProvider()),
        ChangeNotifierProvider(create: (_) => FinancialManagerProvider()),
        ChangeNotifierProvider(create: (_) => SplitBillProvider()..loadSplitBills()),
        ChangeNotifierProvider(create: (_) => SavingsGoalProvider()..loadGoals()),
        ChangeNotifierProvider(create: (_) => PeriodTrackerProvider()),
        ChangeNotifierProvider(
          create: (_) => P2pSyncProvider(),
        ),
        ChangeNotifierProvider<VoiceDictationProvider>(
          create: (_) {
            final voiceProvider = VoiceDictationProvider();
            unawaited(voiceProvider.init(settingsProvider));
            return voiceProvider;
          },
        ),
      ],
      child: const NoteApp(),
    ),
  );
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    switch (getPlatform(context)) {
      case TargetPlatform.android:
        return StretchingOverscrollIndicator(
          axisDirection: details.direction,
          child: child,
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return child;
      default:
        return super.buildOverscrollIndicator(context, child, details);
    }
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    switch (getPlatform(context)) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return const BouncingScrollPhysics();
      case TargetPlatform.android:
      default:
        return const ClampingScrollPhysics();
    }
  }
}

class NoteApp extends StatelessWidget {
  const NoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appConfig = context.select<SettingsProvider,
        ({ThemeMode themeMode, bool useDynamicColor, bool oledDarkMode, Locale? currentLocale, double textSize})>(
      (s) => (
        themeMode: s.themeMode,
        useDynamicColor: s.useDynamicColor,
        oledDarkMode: s.oledDarkMode,
        currentLocale: s.currentLocale,
        textSize: s.textSize,
      ),
    );

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return MaterialApp(
          title: 'Everything App',
          debugShowCheckedModeBanner: false,
          navigatorKey: appNavigatorKey,
          scaffoldMessengerKey: appScaffoldMessengerKey,
          scrollBehavior: const AppScrollBehavior(),
          theme: AppTheme.createTheme(
              appConfig.useDynamicColor ? lightDynamic : null, Brightness.light),
          darkTheme: AppTheme.createTheme(
              appConfig.useDynamicColor ? darkDynamic : null,
              Brightness.dark,
              oledDarkMode: appConfig.oledDarkMode),
          themeMode: appConfig.themeMode,
          locale: appConfig.currentLocale,
          home: const HomeScreen(),
          builder: (context, child) {
            final mediaQueryData = MediaQuery.of(context);
            final double appFactor = appConfig.textSize / 16.0;
            final TextScaler effectiveScaler = (appFactor - 1.0).abs() < 0.005
                ? mediaQueryData.textScaler
                : _ScaledTextScaler(mediaQueryData.textScaler, appFactor);
            return MediaQuery(
              data: mediaQueryData.copyWith(textScaler: effectiveScaler),
              child: AppLockScreen(child: child!),
            );
          },
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          localeResolutionCallback: (deviceLocale, supportedLocales) {
            if (appConfig.currentLocale != null) {
              Intl.defaultLocale = appConfig.currentLocale!.languageCode;
              return appConfig.currentLocale;
            }
            if (deviceLocale != null) {
              for (final supported in supportedLocales) {
                if (supported.languageCode == deviceLocale.languageCode) {
                  Intl.defaultLocale = supported.languageCode;
                  return supported;
                }
              }
            }
            Intl.defaultLocale = 'en';
            return const Locale('en');
          },
        );
      },
    );
  }
}

/// Composes an app-level font multiplier over the OS [TextScaler] without
/// flattening Android 14+ nonlinear font scaling curves.
class _ScaledTextScaler extends TextScaler {
  final TextScaler base;
  final double factor;

  const _ScaledTextScaler(this.base, this.factor);

  @override
  double get textScaleFactor => base.scale(1.0) * factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  TextScaler clamp({
    double minScaleFactor = 0.0,
    double maxScaleFactor = double.infinity,
  }) {
    final double effective = textScaleFactor;
    final double clamped = effective.clamp(minScaleFactor, maxScaleFactor);
    if (clamped == effective) return this;
    return TextScaler.linear(clamped);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ScaledTextScaler &&
          other.base == base &&
          other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}
