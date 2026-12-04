import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/recurring_rule_model.dart';
import 'package:note_taking_app/data/repositories/recurring_rule_repository.dart';
import 'package:note_taking_app/data/transaction_model.dart';
import 'package:note_taking_app/features/finances/data/models/split_bill_model.dart';
import 'package:note_taking_app/features/finances/data/repositories/split_bill_repository.dart';
import 'package:note_taking_app/features/finances/data/transaction_repository.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/csv_statement_import_sheet.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/providers/split_bill_provider.dart';
import 'package:note_taking_app/features/finances/services/finance_anomaly_detector_service.dart';
import 'package:note_taking_app/features/finances/services/receipt_scanner_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 3 - Finances, Receipt Vault, Subscriptions & Splits Tests', () {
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
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('TransactionModel persists receiptImagePath and notes across SQLite round-trip', () async {
      final created = await TransactionRepository.instance.createTransaction(
        TransactionModel(
          amount: 1450.0,
          description: 'Bean Counter Cafe',
          date: DateTime(2026, 5, 10, 9, 30),
          isExpense: true,
          category: 'Food',
          receiptImagePath: '/app_docs/receipts/receipt_123.jpg',
          notes: 'Team coffee & croissants',
        ),
        updateWidgets: false,
      );

      final loaded = await TransactionRepository.instance.readTransaction(created.id!);
      expect(loaded, isNotNull);
      expect(loaded!.receiptImagePath, '/app_docs/receipts/receipt_123.jpg');
      expect(loaded.notes, 'Team coffee & croissants');
    });

    test('ReceiptScannerService extracts date, line items, total & copies image persistently', () async {
      final parsed = ReceiptScannerService.instance.parseReceiptText('''
FRESH MART SUPERMARKET
Date: 2026-06-14
Organic Coffee 850.00
Sourdough Bread 450.00
Subtotal 1300.00
Grand Total 1300.00
''');
      expect(parsed.merchantTitle, 'FRESH MART SUPERMARKET');
      expect(parsed.totalAmount, 1300.0);
      expect(parsed.date, DateTime(2026, 6, 14));
      expect(parsed.lineItems.length, 2);
      expect(parsed.lineItems[0].name, 'Organic Coffee');
      expect(parsed.lineItems[0].amount, 850.0);

      final tempRoot = await Directory.systemTemp.createTemp('receipt_vault_test_');
      try {
        final srcFile = File('${tempRoot.path}/cam_tmp.jpg');
        await srcFile.writeAsBytes([1, 2, 3, 4]);
        final docsDir = Directory('${tempRoot.path}/docs');
        final persisted = await ReceiptScannerService.instance.persistReceiptImage(
          srcFile.path,
          docsDirProvider: () async => docsDir,
        );
        expect(persisted, isNotNull);
        expect(persisted!, contains('${docsDir.path}/receipts/receipt_'));
        expect(await File(persisted).exists(), isTrue);
      } finally {
        await tempRoot.delete(recursive: true);
      }
    });

    test('RecurringRule supports biweekly/quarterly/yearly advances & paused rules are skipped', () async {
      final biweekly = RecurringRule(
        id: 'r_bw',
        description: 'Paycheck',
        amount: 2000,
        category: 'Deposit',
        isExpense: false,
        frequency: RecurringFrequency.biweekly,
        nextDue: DateTime(2026, 1, 1),
      );
      expect(biweekly.advance(DateTime(2026, 1, 1)), DateTime(2026, 1, 15));

      final quarterly = biweekly.copyWith(frequency: RecurringFrequency.quarterly, anchorDay: 31);
      expect(quarterly.advance(DateTime(2026, 1, 31)), DateTime(2026, 4, 30));

      final yearly = biweekly.copyWith(frequency: RecurringFrequency.yearly, anchorDay: 15);
      expect(yearly.advance(DateTime(2026, 3, 15)), DateTime(2027, 3, 15));

      final pausedRule = RecurringRule(
        id: 'r_paused',
        description: 'Gym Membership',
        amount: 5000,
        category: 'Health',
        isExpense: true,
        frequency: RecurringFrequency.monthly,
        nextDue: DateTime.now().subtract(const Duration(days: 5)),
        isPaused: true,
      );
      await RecurringRuleRepository.instance.createRule(pausedRule);
      final count = await RecurringRuleRepository.instance.materializeDueRules(force: true);
      expect(count, 0);
    });

    test('SplitBillProvider.recordPartialSettlement reduces share balance accurately', () async {
      final bill = SplitBillModel(
        id: 'sb_partial',
        title: 'Airbnb Stay',
        totalAmount: 2000,
        payerName: 'You',
        isPayerUser: true,
        splitMode: SplitMode.equal,
        date: DateTime(2026, 5, 1),
        participants: const [
          SplitParticipantModel(
            id: 'sp_you',
            billId: 'sb_partial',
            contactName: 'You',
            shareAmount: 1000,
            hasPaid: true,
          ),
          SplitParticipantModel(
            id: 'sp_alex',
            billId: 'sb_partial',
            contactName: 'Alex',
            shareAmount: 1000,
            hasPaid: false,
          ),
        ],
      );
      await SplitBillRepository.instance.insertSplitBill(bill);
      final provider = SplitBillProvider();
      await provider.loadSplitBills(showLoading: false);

      await provider.recordPartialSettlement(
        'Alex',
        400,
        specificBill: bill,
        specificParticipant: bill.participants[1],
      );

      expect(provider.contactBalances['Alex'], closeTo(600.0, 0.01));
    });

    test('FinancialManagerProvider supports numeric search and Search All Time toggle', () async {
      await TransactionRepository.instance.createTransaction(
        TransactionModel(
          amount: 1234.50,
          description: 'Old Hardware Store',
          date: DateTime(2025, 2, 10),
          isExpense: true,
          category: 'Shopping',
          notes: 'Kitchen faucet',
        ),
        updateWidgets: false,
      );
      final provider = FinancialManagerProvider();
      await provider.loadTransactions();

      provider.setSearchQuery('1234.50');
      expect(provider.transactions, isEmpty);

      provider.setSearchAllTime(true);
      expect(provider.transactions.length, 1);
      expect(provider.transactions.first.description, 'Old Hardware Store');
      provider.dispose();
    });

    test('FinanceAnomalyDetectorService detects duplicates, category spikes, and undetected subscriptions', () {
      final now = DateTime(2026, 6, 20, 12, 0);
      final txs = [
        // Duplicate charge within 24h
        TransactionModel(amount: 1990, description: 'Netflix.com', date: DateTime(2026, 6, 18, 10), isExpense: true, category: 'Subscriptions'),
        TransactionModel(amount: 1990, description: 'Netflix.com', date: DateTime(2026, 6, 19, 8), isExpense: true, category: 'Subscriptions'),
        // Prior consecutive subscription + undetected monthly Spotify
        TransactionModel(amount: 990, description: 'Spotify Premium', date: DateTime(2026, 4, 5), isExpense: true, category: 'Subscriptions'),
        TransactionModel(amount: 990, description: 'Spotify Premium', date: DateTime(2026, 5, 5), isExpense: true, category: 'Subscriptions'),
        TransactionModel(amount: 990, description: 'Spotify Premium', date: DateTime(2026, 6, 5), isExpense: true, category: 'Subscriptions'),
        // Category spike in Food (avg ~1000 over April/May -> 3500 in June)
        TransactionModel(amount: 1000, description: 'Lunch', date: DateTime(2026, 4, 12), isExpense: true, category: 'Food'),
        TransactionModel(amount: 1000, description: 'Lunch', date: DateTime(2026, 5, 12), isExpense: true, category: 'Food'),
        TransactionModel(amount: 3500, description: 'Dinner Party', date: DateTime(2026, 6, 15), isExpense: true, category: 'Food'),
      ];

      final insights = FinanceAnomalyDetectorService.analyze(
        transactions: txs,
        currency: 'Rs.',
        nowOverride: now,
      );
      final kinds = insights.map((i) => i.kind).toSet();
      expect(kinds, containsAll([
        FinanceInsightKind.duplicateCharge,
        FinanceInsightKind.categorySpike,
        FinanceInsightKind.undetectedSubscription,
      ]));
    });

    test('CsvStatementParser parses RFC-4180 CSV rows, dates, and amounts', () {
      const sample = 'Date,Description,Amount\n'
          '"2026-06-01","Keells Super, Colombo",-4250.50\n'
          '"15/06/2026","Salary Bonus",50000\n';
      final table = CsvStatementParser.parse(sample);
      expect(table.headers, ['Date', 'Description', 'Amount']);
      expect(table.rows.length, 2);
      expect(table.rows[0][1], 'Keells Super, Colombo');
      expect(CsvStatementParser.parseAmountCell(table.rows[0][2]), -4250.50);
      expect(CsvStatementParser.parseDateCell(table.rows[1][0]), DateTime(2026, 6, 15));
    });
  });
}
