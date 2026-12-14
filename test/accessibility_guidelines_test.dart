import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/data/period_log_model.dart';
import 'package:note_taking_app/data/transaction_model.dart';
import 'package:note_taking_app/features/finances/presentation/screens/financial_manager_screen.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/finance_hero_summary_card.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/providers/savings_goal_provider.dart';
import 'package:note_taking_app/features/finances/providers/split_bill_provider.dart';
import 'package:note_taking_app/features/health/presentation/screens/period_tracker_screen.dart';
import 'package:note_taking_app/features/health/presentation/widgets/cycle_phase_hero_card.dart';
import 'package:note_taking_app/features/health/providers/period_tracker_provider.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/presentation/screens/onboarding_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/settings_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:note_taking_app/screens/home_screen.dart';
import 'package:note_taking_app/services/hybrid_local_ai_service.dart';
import 'package:note_taking_app/services/local_ai_service.dart';
import 'package:note_taking_app/utils/app_globals.dart';
import 'package:note_taking_app/utils/widget_helper.dart';
import 'package:note_taking_app/widgets/calculator_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ThemeVariant {
  final String name;
  final ThemeData theme;

  const _ThemeVariant(this.name, this.theme);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.saadhjawwadh.notebook/widget'),
      (call) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('receive_sharing_intent/messages'),
      (call) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      const EventChannel('receive_sharing_intent/events-media'),
      MockStreamHandler.inline(
        onListen: (arguments, events) {},
        onCancel: (arguments) {},
      ),
    );
  });

  group('Accessibility & Responsive Matrix Verification', () {
    late Database db;
    late SettingsProvider settingsProvider;
    late NoteProvider noteProvider;
    late FinancialManagerProvider financialProvider;
    late SplitBillProvider splitBillProvider;
    late SavingsGoalProvider savingsGoalProvider;
    late PeriodTrackerProvider periodProvider;
    late P2pSyncProvider syncProvider;

    final themeVariants = <_ThemeVariant>[
      _ThemeVariant('Light', AppTheme.createTheme(null, Brightness.light)),
      _ThemeVariant('Dark', AppTheme.createTheme(null, Brightness.dark, oledDarkMode: false)),
      _ThemeVariant('OLED', AppTheme.createTheme(null, Brightness.dark, oledDarkMode: true)),
    ];

    setUp(() async {
      WidgetHelper.resetForTesting();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('com.saadhjawwadh.notebook/widget'),
        (call) async => null,
      );
      PackageInfo.setMockInitialValues(
        appName: 'Everything App',
        packageName: 'com.saadhjawwadh.notebook',
        version: '4.1.0',
        buildNumber: '40100',
        buildSignature: '',
      );
      SharedPreferences.setMockInitialValues({
        'hasSeenOnboarding': true,
        'hasSeenOnboarding_v1': true,
        'lastSeenVersion': '4.1.0',
        'showFinancialManager': true,
        'enableSavingsVault': true,
        'showSplitBills': true,
        'isPeriodTrackerEnabled': true,
        'useOnDeviceAi': false,
        'currency': 'Rs.',
      });
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);

      FinancialManagerScreen.tabRedirectNotifier.value = null;
      appTabNavigationRequest.value = null;

      settingsProvider = SettingsProvider();
      await settingsProvider.loadSettings();

      await NoteRepository().createNote(
        Note(
          id: 'a11y_note_1',
          title: 'Design Token Review',
          content: 'Verify high contrast surfaces and dynamic typography',
          previewText: 'Verify high contrast surfaces and dynamic typography',
          tags: ['ui', 'a11y'],
          dateCreated: DateTime(2026, 12, 10),
          dateModified: DateTime(2026, 12, 14),
        ),
      );
      noteProvider = NoteProvider();
      await noteProvider.refreshNotes();

      financialProvider = FinancialManagerProvider();
      await financialProvider.addTransaction(
        TransactionModel(
          amount: 4500,
          isExpense: true,
          category: 'Dining',
          description: 'Team Lunch',
          date: DateTime(2026, 12, 14),
          account: AccountType.daily,
        ),
      );
      await financialProvider.addTransaction(
        TransactionModel(
          amount: 12000,
          isExpense: false,
          category: 'Salary',
          description: 'Monthly Deposit',
          date: DateTime(2026, 12, 12),
          account: AccountType.savings,
        ),
      );

      splitBillProvider = SplitBillProvider();
      await splitBillProvider.loadSplitBills();
      savingsGoalProvider = SavingsGoalProvider();
      await savingsGoalProvider.loadGoals();

      periodProvider = PeriodTrackerProvider();
      await periodProvider.loadData();
      await periodProvider.createLog(
        PeriodLog(
          id: 'a11y_log_1',
          startDate: DateTime.utc(2026, 11, 20),
          endDate: DateTime.utc(2026, 11, 24),
          intensity: 'Medium',
        ),
      );

      syncProvider = P2pSyncProvider(autoStartServer: false);
    });

    tearDown(() async {
      settingsProvider.dispose();
      noteProvider.dispose();
      financialProvider.dispose();
      splitBillProvider.dispose();
      savingsGoalProvider.dispose();
      periodProvider.dispose();
      syncProvider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      WidgetHelper.resetForTesting();
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    Future<void> pumpMatrixSurface(
      WidgetTester tester, {
      required Widget child,
      required ThemeData theme,
      required double textScale,
      required TextDirection textDirection,
      Size viewportSize = const Size(412, 915),
    }) async {
      tester.view.physicalSize = viewportSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalAiService>(create: (_) => HybridLocalAiService()),
            ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
            ChangeNotifierProvider<FinancialManagerProvider>.value(value: financialProvider),
            ChangeNotifierProvider<SplitBillProvider>.value(value: splitBillProvider),
            ChangeNotifierProvider<SavingsGoalProvider>.value(value: savingsGoalProvider),
            ChangeNotifierProvider<PeriodTrackerProvider>.value(value: periodProvider),
            ChangeNotifierProvider<P2pSyncProvider>.value(value: syncProvider),
          ],
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              FlutterQuillLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, widgetChild) {
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: Directionality(
                  textDirection: textDirection,
                  child: widgetChild!,
                ),
              );
            },
            home: child,
          ),
        ),
      );

      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
    }

    Future<void> verifyGuidelines(
      WidgetTester tester, {
      bool checkContrast = true,
      bool checkLabeledTargets = true,
    }) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        if (checkLabeledTargets) {
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        }
        if (checkContrast) {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
      } finally {
        handle.dispose();
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(seconds: 11));
    }

    group('Theme Contrast & Semantics Across Light / Dark / OLED', () {
      for (final variant in themeVariants) {
        testWidgets('HomeScreen passes tap target & contrast guidelines in ${variant.name}', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const HomeScreen(),
            theme: variant.theme,
            textScale: 1.0,
            textDirection: TextDirection.ltr,
          );
          await verifyGuidelines(tester);
        });

        testWidgets('FinancialManagerScreen passes tap target & contrast guidelines in ${variant.name}', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const FinancialManagerScreen(),
            theme: variant.theme,
            textScale: 1.0,
            textDirection: TextDirection.ltr,
          );
          await verifyGuidelines(tester);
        });

        testWidgets('PeriodTrackerScreen passes tap target & contrast guidelines in ${variant.name}', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const PeriodTrackerScreen(),
            theme: variant.theme,
            textScale: 1.0,
            textDirection: TextDirection.ltr,
          );
          await verifyGuidelines(tester);
        });

        testWidgets('SettingsScreen passes tap target & contrast guidelines in ${variant.name}', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const SettingsScreen(),
            theme: variant.theme,
            textScale: 1.0,
            textDirection: TextDirection.ltr,
          );
          await verifyGuidelines(tester);
        });

        testWidgets('OnboardingScreen passes tap target & contrast guidelines in ${variant.name}', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const OnboardingScreen(),
            theme: variant.theme,
            textScale: 1.0,
            textDirection: TextDirection.ltr,
          );
          await verifyGuidelines(tester);
        });

        testWidgets('CalculatorDialog passes tap target & contrast guidelines in ${variant.name}', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const Scaffold(
              body: CalculatorDialog(initialValue: 42),
            ),
            theme: variant.theme,
            textScale: 1.0,
            textDirection: TextDirection.ltr,
          );
          await verifyGuidelines(tester);
        });
      }
    });

    group('Responsive 1.3x Text Scaling & RTL Layout Matrix', () {
      const combinations = <(double scale, TextDirection dir)>[
        (1.0, TextDirection.rtl),
        (1.3, TextDirection.ltr),
        (1.3, TextDirection.rtl),
      ];

      for (final combo in combinations) {
        final scale = combo.$1;
        final dir = combo.$2;
        final label = 'scale=${scale}x dir=${dir.name.toUpperCase()}';

        testWidgets('HomeScreen renders cleanly without overflow ($label)', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const HomeScreen(),
            theme: themeVariants.first.theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester, checkContrast: false);
        });

        testWidgets('FinancialManagerScreen renders cleanly without overflow ($label)', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const FinancialManagerScreen(),
            theme: themeVariants.first.theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester, checkContrast: false);
        });

        testWidgets('PeriodTrackerScreen renders cleanly without overflow ($label)', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const PeriodTrackerScreen(),
            theme: themeVariants.first.theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester, checkContrast: false);
        });

        testWidgets('SettingsScreen & OnboardingScreen & CalculatorDialog render cleanly ($label)', (tester) async {
          await pumpMatrixSurface(
            tester,
            child: const SettingsScreen(),
            theme: themeVariants.first.theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester, checkContrast: false);

          await pumpMatrixSurface(
            tester,
            child: const OnboardingScreen(),
            theme: themeVariants[1].theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester, checkContrast: false);

          await pumpMatrixSurface(
            tester,
            child: const Scaffold(
              body: CalculatorDialog(initialValue: 125.5),
            ),
            theme: themeVariants[2].theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester, checkContrast: false);
        });

        testWidgets('Hero summary cards pass contrast, tap target & RTL at 1.3x ($label)', (tester) async {
          final now = DateTime.now();
          await pumpMatrixSurface(
            tester,
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    FinanceHeroSummaryCard(
                      isLoading: false,
                      totalIncome: 15000,
                      totalExpense: 4500,
                      allTimeIncome: 45000,
                      allTimeExpense: 18500,
                      dailyCashFlow: 8000,
                      savingsVaultCashFlow: 2500,
                      dailyBalance: 16500,
                      savingsVaultBalance: 10000,
                      selectedRange: DateTimeRange(
                        start: DateTime(now.year, now.month, 1),
                        end: now,
                      ),
                      transactions: financialProvider.transactions,
                      currency: 'Rs.',
                      selectedAccount: 'all',
                      onAccountSelected: (_) {},
                    ),
                    const SizedBox(height: 16),
                    const CyclePhaseHeroCard(
                      phase: 'Luteal Phase',
                      description: 'Period expected on Dec 20',
                      cycleDay: 22,
                      avgCycleLength: 28,
                      phaseColor: Color(0xFF8B3A5E),
                      predictionStatus: 'Predicted',
                      isRevealed: true,
                    ),
                  ],
                ),
              ),
            ),
            theme: themeVariants[1].theme,
            textScale: scale,
            textDirection: dir,
          );
          await verifyGuidelines(tester);
        });
      }
    });
  });
}
