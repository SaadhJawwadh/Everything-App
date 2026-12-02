import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/database_constants.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/recurring_rule_model.dart';
import 'package:note_taking_app/data/repositories/recurring_rule_repository.dart';
import 'package:note_taking_app/data/transaction_model.dart';
import 'package:note_taking_app/features/finances/data/models/savings_goal_model.dart';
import 'package:note_taking_app/features/finances/data/models/split_bill_model.dart';
import 'package:note_taking_app/features/finances/data/repositories/savings_goal_repository.dart';
import 'package:note_taking_app/features/finances/data/repositories/split_bill_repository.dart';
import 'package:note_taking_app/features/finances/data/transaction_repository.dart';
import 'package:note_taking_app/services/backup_service.dart';
import 'package:note_taking_app/services/sync_merge_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Wave 1 Step 2: Schema v28 & Data Integrity Regression Tests', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('v27 -> v28 migration creates deleted_transaction_uuids and updatedAt/UUID columns with backfill', () async {
      final legacyDb = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await legacyDb.execute('''
        CREATE TABLE transactions (
          _id INTEGER PRIMARY KEY AUTOINCREMENT,
          amount REAL NOT NULL,
          description TEXT NOT NULL,
          date TEXT NOT NULL,
          isExpense INTEGER NOT NULL,
          category TEXT NOT NULL,
          smsId TEXT,
          deletedAt TEXT,
          account TEXT NOT NULL DEFAULT 'daily',
          isAiRefined INTEGER NOT NULL DEFAULT 0,
          dateModified TEXT,
          uuid TEXT
        )
      ''');
      await legacyDb.execute('''
        CREATE TABLE recurring_rules (
          id TEXT PRIMARY KEY,
          description TEXT NOT NULL,
          amount REAL NOT NULL,
          category TEXT NOT NULL,
          isExpense INTEGER NOT NULL,
          frequency TEXT NOT NULL,
          nextDue TEXT NOT NULL,
          account TEXT NOT NULL DEFAULT 'daily',
          anchorDay INTEGER
        )
      ''');
      await legacyDb.execute('''
        CREATE TABLE savings_goals (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          targetAmount REAL NOT NULL,
          currentAmount REAL NOT NULL DEFAULT 0.0,
          targetDate TEXT,
          targetMonths INTEGER NOT NULL DEFAULT 6,
          monthlyContribution REAL NOT NULL DEFAULT 0.0,
          category TEXT NOT NULL DEFAULT 'Savings',
          account TEXT NOT NULL DEFAULT 'savings',
          colorValue INTEGER NOT NULL DEFAULT 0,
          iconCodePoint INTEGER NOT NULL DEFAULT 0,
          isCompleted INTEGER NOT NULL DEFAULT 0,
          createdAt TEXT NOT NULL,
          completedAt TEXT,
          deletedAt TEXT
        )
      ''');
      await legacyDb.execute('''
        CREATE TABLE split_bills (
          id TEXT PRIMARY KEY,
          transactionId INTEGER,
          title TEXT NOT NULL,
          totalAmount REAL NOT NULL,
          payerName TEXT NOT NULL,
          isPayerUser INTEGER NOT NULL DEFAULT 1,
          splitMode TEXT NOT NULL DEFAULT 'equal',
          groupTag TEXT,
          date TEXT NOT NULL,
          notes TEXT,
          receiptImagePath TEXT,
          status TEXT NOT NULL DEFAULT 'unsettled',
          deletedAt TEXT
        )
      ''');
      await legacyDb.execute('''
        CREATE TABLE split_participants (
          id TEXT PRIMARY KEY,
          billId TEXT NOT NULL,
          contactName TEXT NOT NULL,
          shareAmount REAL NOT NULL,
          hasPaid INTEGER NOT NULL DEFAULT 0,
          paidAt TEXT,
          settlementTransactionId INTEGER
        )
      ''');

      await legacyDb.insert('transactions', {
        'amount': 120.0,
        'description': 'Group Dinner',
        'date': '2026-01-01T12:00:00.000',
        'isExpense': 1,
        'category': 'Food',
        'uuid': 'tx-uuid-120',
      });
      await legacyDb.insert('split_bills', {
        'id': 'bill_v27',
        'transactionId': 1,
        'title': 'Dinner',
        'totalAmount': 120.0,
        'payerName': 'You',
        'isPayerUser': 1,
        'date': '2026-01-01T12:00:00.000',
      });
      await legacyDb.insert('split_participants', {
        'id': 'part_v27',
        'billId': 'bill_v27',
        'contactName': 'Sam',
        'shareAmount': 60.0,
        'hasPaid': 1,
        'settlementTransactionId': 1,
      });

      await DatabaseHelper.instance.upgradeTestDatabase(legacyDb, 27, 28);

      final tombstoneTable = await legacyDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='deleted_transaction_uuids'",
      );
      expect(tombstoneTable, isNotEmpty);

      final upgradedBill = (await legacyDb.query('split_bills', where: 'id = ?', whereArgs: ['bill_v27'])).first;
      expect(upgradedBill[SplitBillFields.transactionUuid], 'tx-uuid-120');

      final upgradedPart =
          (await legacyDb.query('split_participants', where: 'id = ?', whereArgs: ['part_v27'])).first;
      expect(upgradedPart[SplitParticipantFields.settlementTransactionUuid], 'tx-uuid-120');

      final goalCols = (await legacyDb.rawQuery('PRAGMA table_info(savings_goals)'))
          .map((c) => c['name']?.toString())
          .toSet();
      expect(goalCols, contains(SavingsGoalFields.updatedAt));

      final ruleCols = (await legacyDb.rawQuery('PRAGMA table_info(recurring_rules)'))
          .map((c) => c['name']?.toString())
          .toSet();
      expect(ruleCols, contains(RecurringRuleFields.updatedAt));

      await legacyDb.close();
    });

    test('SplitBillRepository cascades single-bill settlement tx on soft delete without deleting shared batch settlements', () async {
      final singleTxId = await db.insert('transactions', {
        'amount': 50.0,
        'description': 'Settlement Single',
        'date': '2026-01-02T10:00:00.000',
        'isExpense': 0,
        'category': 'Other',
        'uuid': 'settle-single',
      });
      final batchTxId = await db.insert('transactions', {
        'amount': 90.0,
        'description': 'Settlement Batch',
        'date': '2026-01-03T10:00:00.000',
        'isExpense': 0,
        'category': 'Other',
        'uuid': 'settle-batch',
      });

      final repo = SplitBillRepository.instance;
      await repo.insertSplitBill(SplitBillModel(
        id: 'bill_a',
        title: 'Cafe A',
        totalAmount: 100.0,
        date: DateTime(2026, 1, 2),
        status: SplitStatus.settled,
        participants: [
          SplitParticipantModel(
            id: 'p_a',
            billId: 'bill_a',
            contactName: 'Alex',
            shareAmount: 50.0,
            hasPaid: true,
            settlementTransactionId: singleTxId,
          ),
        ],
      ));
      await repo.insertSplitBill(SplitBillModel(
        id: 'bill_b1',
        title: 'Cafe B1',
        totalAmount: 80.0,
        date: DateTime(2026, 1, 3),
        status: SplitStatus.settled,
        participants: [
          SplitParticipantModel(
            id: 'p_b1',
            billId: 'bill_b1',
            contactName: 'Maya',
            shareAmount: 40.0,
            hasPaid: true,
            settlementTransactionId: batchTxId,
          ),
        ],
      ));
      await repo.insertSplitBill(SplitBillModel(
        id: 'bill_b2',
        title: 'Cafe B2',
        totalAmount: 100.0,
        date: DateTime(2026, 1, 3),
        status: SplitStatus.settled,
        participants: [
          SplitParticipantModel(
            id: 'p_b2',
            billId: 'bill_b2',
            contactName: 'Maya',
            shareAmount: 50.0,
            hasPaid: true,
            settlementTransactionId: batchTxId,
          ),
        ],
      ));

      await repo.softDeleteSplitBill('bill_a');
      final singleRow = (await db.query('transactions', where: '_id = ?', whereArgs: [singleTxId])).first;
      expect(singleRow['deletedAt'], isNotNull);

      await repo.softDeleteSplitBill('bill_b1');
      final batchRowAfterOne = (await db.query('transactions', where: '_id = ?', whereArgs: [batchTxId])).first;
      expect(batchRowAfterOne['deletedAt'], isNull);

      await repo.restoreSplitBill('bill_a');
      final restoredSingle = (await db.query('transactions', where: '_id = ?', whereArgs: [singleTxId])).first;
      expect(restoredSingle['deletedAt'], isNull);
    });

    test('SplitBillRepository preserves already-paid friend shares, computes remainder fallback share, and preserves contact phone/color', () async {
      final repo = SplitBillRepository.instance;
      await repo.saveContact('Nadia', phoneNumber: '+15551234', colorValue: 0xFF123456);

      await repo.insertSplitBill(SplitBillModel(
        id: 'bill_exact',
        title: 'Bakery',
        totalAmount: 100.0,
        payerName: 'nadia',
        isPayerUser: false,
        splitMode: SplitMode.exact,
        date: DateTime(2026, 1, 4),
        participants: const [
          SplitParticipantModel(
            id: 'p_friend',
            billId: 'bill_exact',
            contactName: 'nadia',
            shareAmount: 30.0,
            hasPaid: true,
          ),
        ],
      ));

      // Saving a bill mentioning Nadia without phone/color must preserve +15551234 and colorValue
      final contacts = await repo.getRecentContacts();
      final nadia = contacts.firstWhere((c) => c.name.toLowerCase() == 'nadia');
      expect(nadia.phoneNumber, '+15551234');
      expect(nadia.colorValue, 0xFF123456);

      // toggleUserShareForBill fallback inserts 'You' with remainder (100 - 30 = 70), not 100/(1+1)=50
      await repo.toggleUserShareForBill('bill_exact', true, settlementTransactionId: 500);
      final bills = await repo.getSplitBills(includeSettled: true);
      final updated = bills.firstWhere((b) => b.id == 'bill_exact');
      expect(updated.userParticipant?.shareAmount, closeTo(70.0, 0.01));

      // Calling settleAllForContact must NOT overwrite already-paid You share
      await repo.settleAllForContact('nadia', settlementTransactionId: 999);
      final afterSettle = (await repo.getSplitBills(includeSettled: true))
          .firstWhere((b) => b.id == 'bill_exact');
      expect(afterSettle.userParticipant?.settlementTransactionId, 500);
    });

    test('SavingsGoalRepository.liquidateGoal deducts partial spend from currentAmount cleanly', () async {
      final repo = SavingsGoalRepository.instance;
      final goal = SavingsGoalModel(
        id: 'goal_laptop',
        title: 'Laptop',
        targetAmount: 1000.0,
        currentAmount: 800.0,
        createdAt: DateTime(2026, 1, 1),
      );
      await repo.createGoal(goal);

      await repo.liquidateGoal(
        goalId: 'goal_laptop',
        amount: 250.0,
        category: 'Tech',
        merchantTitle: 'Keyboard',
        recordLedgerTransaction: false,
      );

      final updated = (await repo.getGoals()).firstWhere((g) => g.id == 'goal_laptop');
      expect(updated.currentAmount, closeTo(550.0, 0.01));
    });

    test('RecurringRuleRepository.findMatchingRule rejects unrelated rule matching only amount and DST advance preserves wall hour', () async {
      final repo = RecurringRuleRepository.instance;
      await repo.createRule(RecurringRule(
        id: 'rule_gym',
        description: 'Gym Membership',
        amount: 25.0,
        category: 'Health',
        isExpense: true,
        frequency: RecurringFrequency.monthly,
        nextDue: DateTime(2026, 2, 1),
      ));

      final falseMatch = await repo.findMatchingRule(
        description: 'Random Coffee Cafe',
        category: 'Food',
        isExpense: true,
        amount: 25.0,
      );
      expect(falseMatch, isNull);

      final trueMatch = await repo.findMatchingRule(
        description: 'Monthly Gym Renewal',
        category: 'Health',
        isExpense: true,
        amount: 25.0,
      );
      expect(trueMatch?.id, 'rule_gym');

      final springRule = RecurringRule(
        id: 'rule_daily',
        description: 'Vitamin',
        amount: 5.0,
        category: 'Health',
        isExpense: true,
        frequency: RecurringFrequency.daily,
        nextDue: DateTime(2026, 3, 7, 9, 0),
      );
      final nextDay = springRule.advance(springRule.nextDue);
      expect(nextDay.month, 3);
      expect(nextDay.day, 8);
      expect(nextDay.hour, 9);
    });

    test('BackupService remaps split FK IDs and parses exported CSV headers without reading ID as amount', () async {
      await BackupService.restoreFromBackupData({
        'transactions': [
          {
            '_id': 42,
            'uuid': 'tx-master-42',
            'amount': 150.0,
            'description': 'Dinner',
            'date': '2026-01-10T18:00:00.000',
            'isExpense': 1,
            'category': 'Food',
            'account': 'daily',
          },
          {
            '_id': 99,
            'uuid': 'tx-settle-99',
            'amount': 75.0,
            'description': 'Settlement',
            'date': '2026-01-11T10:00:00.000',
            'isExpense': 0,
            'category': 'Other',
            'account': 'daily',
          },
        ],
        'splitBills': [
          {
            'id': 'bill_backup_1',
            'transactionId': 42,
            'transactionUuid': 'tx-master-42',
            'title': 'Dinner',
            'totalAmount': 150.0,
            'payerName': 'You',
            'isPayerUser': 1,
            'date': '2026-01-10T18:00:00.000',
            'status': 'settled',
          },
        ],
        'splitParticipants': [
          {
            'id': 'part_backup_1',
            'billId': 'bill_backup_1',
            'contactName': 'Sam',
            'shareAmount': 75.0,
            'hasPaid': 1,
            'settlementTransactionId': 99,
            'settlementTransactionUuid': 'tx-settle-99',
          },
        ],
      });

      final txRows = await db.query('transactions', orderBy: '_id ASC');
      final masterRow = txRows.firstWhere((r) => r['uuid'] == 'tx-master-42');
      final settleRow = txRows.firstWhere((r) => r['uuid'] == 'tx-settle-99');

      final billRow = (await db.query('split_bills', where: 'id = ?', whereArgs: ['bill_backup_1'])).first;
      expect(billRow['transactionId'], masterRow['_id']);

      final partRow =
          (await db.query('split_participants', where: 'id = ?', whereArgs: ['part_backup_1'])).first;
      expect(partRow['settlementTransactionId'], settleRow['_id']);

      const csv = 'ID,Date,Amount,Type,Category,Description,SMS ID\n'
          '12,2026-01-15T09:30:00.000,450.75,Expense,Food,"Joe""s Cafe, Tea",';
      final parsed = BackupService.parseCsvBufferForTest(csv, knownCategories: const ['Food', 'Other']);
      expect(parsed.length, 1);
      expect(parsed.first['amount'], 450.75);
      expect(parsed.first['description'], 'Joe"s Cafe, Tea');
      expect(parsed.first['category'], 'Food');
    });

    test('SyncMergeService enforces deletedTransactionUuids tombstones, replaces winning note tags atomically, and propagates participant unsettle', () async {
      final insertedTx = await TransactionRepository.instance.createTransaction(
        TransactionModel(
          amount: 40.0,
          description: 'Manual To Purge',
          date: DateTime(2026, 1, 5),
          isExpense: true,
          category: 'Other',
        ),
        updateWidgets: false,
      );
      final txId = insertedTx.id!;
      final txUuid = insertedTx.uuid!;
      await TransactionRepository.instance.permanentlyDeleteTransaction(txId);

      // Seed local note + tags and settled participant
      await db.insert('notes', {
        'id': 'note_tags_win',
        'title': 'Old',
        'content': 'Old',
        'dateCreated': '2026-01-01T10:00:00.000',
        'dateModified': '2026-01-01T10:00:00.000',
        'color': 0xFFFFFFFF,
        'isPinned': 0,
        'isArchived': 0,
        'isLocked': 0,
        'category': 'Notes',
      });
      await db.insert('tags', {'name': 'stale_tag', 'color': 0xFF607D8B});
      await db.insert('note_tags', {'note_id': 'note_tags_win', 'tag_name': 'stale_tag'});

      await db.insert('split_bills', {
        'id': 'bill_unsettle',
        'title': 'Lunch',
        'totalAmount': 60.0,
        'payerName': 'You',
        'isPayerUser': 1,
        'date': '2026-01-05T12:00:00.000',
        'status': 'settled',
        'updatedAt': '2026-01-05T12:00:00.000',
      });
      await db.insert('split_participants', {
        'id': 'part_unsettle',
        'billId': 'bill_unsettle',
        'contactName': 'Ben',
        'shareAmount': 30.0,
        'hasPaid': 1,
        'paidAt': '2026-01-05T12:05:00.000',
        'updatedAt': '2026-01-05T12:05:00.000',
      });

      await SyncMergeService.instance.mergeRemoteData({
        'transactions': [
          {
            'uuid': txUuid,
            'amount': 40.0,
            'description': 'Manual To Purge',
            'date': '2026-01-05T00:00:00.000',
            'isExpense': 1,
            'category': 'Other',
            'account': 'daily',
          },
        ],
        'notes': [
          {
            'id': 'note_tags_win',
            'title': 'Updated',
            'content': 'Updated',
            'dateCreated': '2026-01-01T10:00:00.000',
            'dateModified': '2026-01-02T10:00:00.000',
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
        'noteTags': [],
        'splitParticipants': [
          {
            'id': 'part_unsettle',
            'billId': 'bill_unsettle',
            'contactName': 'Ben',
            'shareAmount': 30.0,
            'hasPaid': 0,
            'paidAt': null,
            'settlementTransactionId': null,
            'updatedAt': '2026-01-06T09:00:00.000',
          },
        ],
      });

      expect(await db.query('transactions', where: 'uuid = ?', whereArgs: [txUuid]), isEmpty);
      expect(await db.query('note_tags', where: 'note_id = ?', whereArgs: ['note_tags_win']), isEmpty);
      final part = (await db.query('split_participants', where: 'id = ?', whereArgs: ['part_unsettle'])).first;
      expect(part['hasPaid'], 0);
    });
  });
}
