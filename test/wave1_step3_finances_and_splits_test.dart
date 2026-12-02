import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/transaction_model.dart';
import 'package:note_taking_app/features/finances/data/models/split_bill_model.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/financial_analytics_tab.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/minimal_chart_deck.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/providers/split_bill_provider.dart';
import 'package:note_taking_app/features/finances/services/spending_forecast_service.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Wave 1 Step 3B/3C: Finances & Split Bills Regression Tests', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('SpendingForecastService scopes pace strictly to budgeted categories and avoids negative projectedOver', () {
      final forecast = SpendingForecastService.calculateMonthlyForecast(
        transactions: [
          TransactionModel(
            id: 1,
            amount: 2000.0,
            description: 'Lunch',
            date: DateTime(2026, 4, 15),
            category: 'Food',
            isExpense: true,
          ),
          TransactionModel(
            id: 2,
            amount: 50000.0,
            description: 'Rent',
            date: DateTime(2026, 4, 2),
            category: 'Housing',
            isExpense: true,
          ),
        ],
        categoryBudgets: const {'Food': 10000.0},
        referenceDate: DateTime(2026, 4, 15),
      );

      expect(forecast.status, SpendingPaceStatus.underPace);
      expect(forecast.currentMonthSpent, 2000.0);
      expect(forecast.remainingBudget, 8000.0);

      // Early month smoothing where prior month had tiny spend -> projectedMonthEndSpend < budget
      final earlyOverPace = SpendingForecastService.calculateMonthlyForecast(
        transactions: [
          TransactionModel(
            id: 3,
            amount: 1000.0,
            description: 'Groceries',
            date: DateTime(2026, 4, 2),
            category: 'Food',
            isExpense: true,
          ),
          TransactionModel(
            id: 4,
            amount: 300.0,
            description: 'Groceries',
            date: DateTime(2026, 3, 10),
            category: 'Food',
            isExpense: true,
          ),
        ],
        categoryBudgets: const {'Food': 10000.0},
        referenceDate: DateTime(2026, 4, 2),
      );

      expect(earlyOverPace.status, SpendingPaceStatus.overPace);
      expect(earlyOverPace.paceMessage.contains('by -'), isFalse);
    });

    test('FinancialManagerProvider computes all-time dailyBalance and savingsVaultBalance across narrow date filters', () async {
      await db.insert('transactions', {
        'amount': 5000.0,
        'description': 'Prior Vault Deposit',
        'date': '2025-01-10T10:00:00.000',
        'isExpense': 0,
        'category': 'Deposit',
        'account': 'savings',
      });
      await db.insert('transactions', {
        'amount': 1200.0,
        'description': 'Prior Daily Income',
        'date': '2025-01-10T10:00:00.000',
        'isExpense': 0,
        'category': 'Deposit',
        'account': 'daily',
      });

      final provider = FinancialManagerProvider();
      addTearDown(provider.dispose);
      provider.setSelectedRange(
        DateTimeRange(
          start: DateTime(2026, 1, 1),
          end: DateTime(2026, 1, 31),
        ),
      );
      await provider.loadTransactions();

      expect(provider.transactions, isEmpty);
      expect(provider.dailyBalance, 1200.0);
      expect(provider.savingsVaultBalance, 5000.0);
    });

    test('SettingsProvider migrates and cleans up budgets & routing on category rename/delete', () async {
      final settings = SettingsProvider();
      await settings.initialized;
      await settings.setCategoryBudget('Coffee', 3000.0);
      await settings.setCategoryAccountRouting('Coffee', 'savings');

      await settings.renameCategorySettings('Coffee', 'Cafe');
      expect(settings.categoryBudgets.containsKey('Coffee'), isFalse);
      expect(settings.categoryBudgets['Cafe'], 3000.0);
      expect(settings.categoryAccountRouting['Cafe'], 'savings');

      await settings.removeCategorySettings('Cafe');
      expect(settings.categoryBudgets.containsKey('Cafe'), isFalse);
      expect(settings.categoryAccountRouting.containsKey('Cafe'), isFalse);
    });

    test('SplitBillProvider invalidates filteredBills & availableGroupTags caches immediately on mutations', () async {
      final provider = SplitBillProvider();
      expect(provider.filteredBills, isEmpty);
      expect(provider.availableGroupTags, isEmpty);

      final bill = SplitBillModel(
        id: 'bill_cache_1',
        title: 'Road Trip',
        totalAmount: 100.0,
        payerName: 'You',
        isPayerUser: true,
        groupTag: 'GoaTrip',
        date: DateTime(2026, 5, 1),
        participants: const [
          SplitParticipantModel(
            id: 'p_cache_1',
            billId: 'bill_cache_1',
            contactName: 'Sam',
            shareAmount: 50.0,
          ),
        ],
      );
      await provider.createBill(bill);
      expect(provider.availableGroupTags, contains('GoaTrip'));
      expect(provider.filteredBills.length, 1);

      await provider.toggleParticipantPaid('p_cache_1', true);
      provider.setFilter('unsettled');
      expect(provider.filteredBills, isEmpty);
    });

    testWidgets('FinancialAnalyticsTab keeps Budgets & Savings tabs usable when transactions are empty', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final settings = SettingsProvider();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                FinancialAnalyticsTab(
                  transactions: const [],
                  monthlyData: const [],
                  currency: 'Rs.',
                  settings: settings,
                  onRefresh: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No financial data yet'), findsOneWidget);
      expect(find.text('Budgets'), findsOneWidget);

      await tester.tap(find.text('Budgets'));
      await tester.pumpAndSettle();
      expect(find.text('Set Monthly Budgets'), findsOneWidget);
    });

    testWidgets('MinimalChartDeck forwards page-specific details callback without overwriting via generic onTapDetails', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      int? tappedPage;
      bool genericCalled = false;
      const forecast = MonthlySpendingForecast(
        totalBudget: 10000.0,
        currentMonthSpent: 4000.0,
        remainingBudget: 6000.0,
        dailyBurnRate: 300.0,
        projectedMonthEndSpend: 9000.0,
        dailySafeToSpend: 400.0,
        elapsedFraction: 0.4,
        budgetSpentFraction: 0.4,
        currentDay: 12,
        totalDaysInMonth: 30,
        remainingDays: 19,
        status: SpendingPaceStatus.onTrack,
        paceMessage: 'On track',
        categoryPaces: {},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MinimalChartDeck(
              monthlyData: const [
                {'month': 'Jan', 'expense': 4000.0},
              ],
              categoryExpenses: const {'Food': 4000.0},
              totalExpense: 4000.0,
              currency: 'Rs.',
              forecast: forecast,
              onTapDetailsWithPage: (p) => tappedPage = p,
              onTapDetails: () => genericCalled = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Budget Pacing'), findsOneWidget);
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(tappedPage, 2);
      expect(genericCalled, isFalse);
    });
  });
}
