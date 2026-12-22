import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/finance_hero_summary_card.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/finance_top_bar.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_card.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_completed_checklist_card.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/appearance_settings_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:note_taking_app/widgets/settings_widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('UX Audit Fixes Verification', () {
    late SettingsProvider settingsProvider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'currency': '\$',
        'hasSeenOnboarding': true,
        'hasSeenOnboarding_v2': true,
        'showFinancialManager': true,
        'enableSavingsVault': true,
        'enableSmsImport': true,
        'appLockEnabled': true,
        'lockFinances': true,
        'account1Name': 'Daily',
        'account2Name': 'Savings',
      });
      settingsProvider = SettingsProvider();
      await settingsProvider.loadSettings();
    });

    testWidgets(
      'FinanceHeroSummaryCard formats amounts with grouping and updates Income/Expense in Running mode',
      (tester) async {
        final now = DateTime.now();
        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
            child: MaterialApp(
              home: Scaffold(
                body: FinanceHeroSummaryCard(
                  isLoading: false,
                  totalIncome: 687,
                  totalExpense: 14053,
                  allTimeIncome: 150000,
                  allTimeExpense: 78591,
                  dailyCashFlow: -62969,
                  savingsVaultCashFlow: 49603,
                  dailyBalance: -33571,
                  savingsVaultBalance: 104980,
                  selectedRange: DateTimeRange(
                    start: DateTime(now.year, now.month, 1),
                    end: now,
                  ),
                  transactions: const [],
                  currency: 'Rs.',
                  selectedAccount: 'all',
                  onAccountSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Period mode formatted figures
        expect(find.text('-Rs. 13,366'), findsOneWidget);
        expect(find.text('Rs. 687'), findsOneWidget);
        expect(find.text('Rs. 14,053'), findsOneWidget);
        expect(find.text('-Rs. 62,969'), findsOneWidget);
        expect(find.text('Rs. 49,603'), findsOneWidget);
        expect(find.text('Period'), findsOneWidget);

        // Toggle to Running mode
        await tester.tap(find.text('Period'));
        await tester.pumpAndSettle();

        expect(find.text('Running'), findsOneWidget);
        expect(find.text('All-Time Running Balance'), findsOneWidget);
        expect(find.text('Total account balance'), findsOneWidget);
        expect(find.text('+Rs. 71,409'), findsOneWidget);
        expect(find.text('Rs. 150,000'), findsOneWidget);
        expect(find.text('Rs. 78,591'), findsOneWidget);
        expect(find.text('-Rs. 33,571'), findsOneWidget);
        expect(find.text('Rs. 104,980'), findsOneWidget);
      },
    );

    testWidgets(
      'FinanceTopBar omits redundant lock button, uses sms icon for SMS sync, and omits redundant search icon in search mode',
      (tester) async {
        final finProvider = FinancialManagerProvider();
        final searchController = TextEditingController();
        addTearDown(() {
          finProvider.dispose();
          searchController.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
              ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: FinanceTopBar(
                  isSearching: false,
                  searchController: searchController,
                  currency: 'Rs.',
                  onExitSearch: () {},
                  onStartSearch: () {},
                  onSelectDateRange: () {},
                  onQuickImportRecentSms: () {},
                  onOpenSavingsGoals: () {},
                  onRefreshTransactions: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
        expect(find.byIcon(Icons.sync_rounded), findsNothing);
        expect(find.byIcon(Icons.search_rounded), findsOneWidget);

        // Verify search mode omits redundant trailing search icon
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
              ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: FinanceTopBar(
                  isSearching: true,
                  searchController: searchController,
                  currency: 'Rs.',
                  onExitSearch: () {},
                  onStartSearch: () {},
                  onSelectDateRange: () {},
                  onQuickImportRecentSms: () {},
                  onOpenSavingsGoals: () {},
                  onRefreshTransactions: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.search_rounded), findsNothing);
        expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'NoteCard renders single completed status line with singular grammar for 1 task',
      (tester) async {
        final noteProvider = NoteProvider();
        addTearDown(noteProvider.dispose);
        final singleDoneNote = Note(
          id: 'n1',
          title: 'IIT',
          content: '- [x] Submit thesis',
          dateCreated: DateTime.now(),
          dateModified: DateTime.now(),
        );
        final multiDoneNote = Note(
          id: 'n2',
          title: 'Errands',
          content: '- [x] Task 1\n- [x] Task 2',
          dateCreated: DateTime.now(),
          dateModified: DateTime.now(),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<NoteProvider>.value(
            value: noteProvider,
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Column(
                  children: [
                    NoteCard(note: singleDoneNote, onTap: () {}),
                    NoteCard(note: multiDoneNote, onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 task completed'), findsOneWidget);
        expect(find.text('All 1 task completed'), findsNothing);
        expect(find.text('1/1 Done'), findsNothing);
        expect(find.text('All 2 tasks completed'), findsOneWidget);
        expect(find.text('2/2 Done'), findsNothing);
      },
    );

    testWidgets(
      'NoteCompletedChecklistCard hides bulk actions when collapsed and reveals them when expanded',
      (tester) async {
        Widget buildCard(bool isCollapsed) => MaterialApp(
              home: Scaffold(
                body: NoteCompletedChecklistCard(
                  completedItems: const ['Done item'],
                  isCollapsed: isCollapsed,
                  onToggleCollapse: () {},
                  onUncheckAll: () {},
                  onDeleteAll: () {},
                  onRestoreItem: (_) {},
                  onDeleteItem: (_) {},
                  noteScheme: ColorScheme.fromSeed(seedColor: Colors.green),
                  textColor: Colors.black,
                ),
              ),
            );

        await tester.pumpWidget(buildCard(true));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.restart_alt_rounded), findsNothing);
        expect(find.byIcon(Icons.delete_sweep_outlined), findsNothing);

        await tester.pumpWidget(buildCard(false));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.restart_alt_rounded), findsOneWidget);
        expect(find.byIcon(Icons.delete_sweep_outlined), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsHeroCard omits duplicated theme toggle and AppearanceSettingsScreen uses SegmentedButton',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SettingsHeroCard(
                isAppLockEnabled: true,
                isFinancialManagerEnabled: true,
                isPeriodTrackerEnabled: false,
                isAiEnabled: false,
                autoBackupEnabled: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SegmentedButton<ThemeMode>), findsNothing);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: AppearanceSettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(SegmentedButton<ThemeMode>),
            matching: find.text('Auto'),
          ),
          findsOneWidget,
        );
        expect(find.text('Light'), findsOneWidget);
        expect(find.text('Dark'), findsOneWidget);
      },
    );
  });
}
