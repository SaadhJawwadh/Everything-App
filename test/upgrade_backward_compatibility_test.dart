import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/database_constants.dart';
import 'package:note_taking_app/features/finances/data/models/split_bill_model.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/widgets/whats_new_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Backward Compatibility & Schema Upgrade Tests', () {
    test('Simulate upgrading an old database from v1 directly to v19', () async {
      const dbPath = 'upgrade_migration_test.db';
      if (await databaseFactory.databaseExists(dbPath)) {
        await databaseFactory.deleteDatabase(dbPath);
      }

      // 1. Create a raw SQLite database at version 1 with only the initial notes table
      final db = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE notes (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              content TEXT NOT NULL,
              dateCreated TEXT NOT NULL,
              dateModified TEXT NOT NULL,
              color INTEGER NOT NULL,
              isPinned INTEGER NOT NULL,
              category TEXT
            )
          ''');
          // Insert a legacy note from v1
          await db.insert('notes', {
            'id': 'legacy_v1_note_1',
            'title': 'My Old Note',
            'content': '[{"insert":"Hello from v1\\n"}]',
            'dateCreated': '2025-01-01T00:00:00.000',
            'dateModified': '2025-01-01T00:00:00.000',
            'color': 0,
            'isPinned': 0,
            'category': 'Personal',
          });
        },
      );

      // Verify the legacy note is in the DB
      final v1Notes = await db.query('notes');
      expect(v1Notes.length, 1);
      expect(v1Notes.first['title'], 'My Old Note');
      await db.close();

      // 2. Open the same database at version 29 with _upgradeDB
      final upgradedDb = await openDatabase(
        dbPath,
        version: 29,
        onUpgrade: (db, oldVersion, newVersion) async {
          await DatabaseHelper.instance.upgradeTestDatabase(db, oldVersion, newVersion);
        },
      );

      // Verify all new tables exist in upgraded DB
      final tables = await upgradedDb.rawQuery("SELECT name FROM sqlite_master WHERE type='table';");
      final tableNames = tables.map((t) => t['name'] as String).toSet();

      expect(tableNames.contains('notes'), isTrue);
      expect(tableNames.contains('tags'), isTrue);
      expect(tableNames.contains('note_tags'), isTrue);
      expect(tableNames.contains('transactions'), isTrue);
      expect(tableNames.contains('category_definitions'), isTrue);
      expect(tableNames.contains('sms_contacts'), isTrue);
      expect(tableNames.contains('period_logs'), isTrue);
      expect(tableNames.contains('recurring_rules'), isTrue);
      expect(tableNames.contains('deleted_notes'), isTrue);
      expect(tableNames.contains('deleted_transaction_sms_ids'), isTrue);
      expect(tableNames.contains('split_bills'), isTrue);
      expect(tableNames.contains('split_participants'), isTrue);
      expect(tableNames.contains('split_contacts'), isTrue);
      expect(tableNames.contains('savings_goals'), isTrue);
      expect(tableNames.contains('deleted_period_logs'), isTrue);
      expect(tableNames.contains('folders'), isTrue);
      expect(tableNames.contains('note_templates'), isTrue);
      expect(tableNames.contains('note_versions'), isTrue);
      expect(tableNames.contains('daily_health_logs'), isTrue);

      // Verify v29 columns and folder backfill
      final txCols = (await upgradedDb.rawQuery('PRAGMA table_info(transactions)'))
          .map((c) => c['name'] as String)
          .toList();
      expect(txCols, containsAll(['receiptImagePath', 'notes']));
      final rrCols = (await upgradedDb.rawQuery('PRAGMA table_info(recurring_rules)'))
          .map((c) => c['name'] as String)
          .toList();
      expect(rrCols, contains('isPaused'));
      final folderRows = await upgradedDb.query('folders');
      expect(folderRows.any((r) => r['name'] == 'Personal'), isTrue);

      // Verify legacy note was preserved and new columns were defaulted safely
      final upgradedNotes = await upgradedDb.query('notes', where: 'id = ?', whereArgs: ['legacy_v1_note_1']);
      expect(upgradedNotes.length, 1);
      expect(upgradedNotes.first['title'], 'My Old Note');
      expect(upgradedNotes.first['isArchived'], 0);
      expect(upgradedNotes.first['isLocked'], 0);
      expect(upgradedNotes.first['deletedAt'], isNull);

      await upgradedDb.close();
      if (await databaseFactory.databaseExists(dbPath)) {
        await databaseFactory.deleteDatabase(dbPath);
      }
    });

    test('Simulate upgrading an old database from v24 directly to v25 for split bill settlement tracking', () async {
      const dbPath = 'upgrade_v24_to_v25_test.db';
      if (await databaseFactory.databaseExists(dbPath)) {
        await databaseFactory.deleteDatabase(dbPath);
      }

      // 1. Create a database at version 24 with split_participants lacking settlementTransactionId
      final db = await openDatabase(
        dbPath,
        version: 24,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE ${TableNames.splitBills} (
              ${SplitBillFields.id} TEXT PRIMARY KEY,
              ${SplitBillFields.transactionId} INTEGER,
              ${SplitBillFields.title} TEXT NOT NULL,
              ${SplitBillFields.totalAmount} REAL NOT NULL,
              ${SplitBillFields.payerName} TEXT NOT NULL,
              ${SplitBillFields.isPayerUser} INTEGER NOT NULL,
              ${SplitBillFields.splitMode} TEXT NOT NULL,
              ${SplitBillFields.groupTag} TEXT,
              ${SplitBillFields.date} TEXT NOT NULL,
              ${SplitBillFields.notes} TEXT,
              ${SplitBillFields.receiptImagePath} TEXT,
              ${SplitBillFields.status} TEXT NOT NULL,
              ${SplitBillFields.deletedAt} TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE ${TableNames.splitParticipants} (
              ${SplitParticipantFields.id} TEXT PRIMARY KEY,
              ${SplitParticipantFields.billId} TEXT NOT NULL,
              ${SplitParticipantFields.contactName} TEXT NOT NULL,
              ${SplitParticipantFields.shareAmount} REAL NOT NULL,
              ${SplitParticipantFields.hasPaid} INTEGER NOT NULL,
              ${SplitParticipantFields.paidAt} TEXT
            )
          ''');

          // Insert legacy bill and participant
          await db.insert(TableNames.splitBills, {
            SplitBillFields.id: 'legacy_bill_1',
            SplitBillFields.title: 'Legacy Team Dinner',
            SplitBillFields.totalAmount: 100.0,
            SplitBillFields.payerName: 'You',
            SplitBillFields.isPayerUser: 1,
            SplitBillFields.splitMode: 'equal',
            SplitBillFields.date: '2026-08-01T00:00:00.000',
            SplitBillFields.status: 'settled',
          });

          await db.insert(TableNames.splitParticipants, {
            SplitParticipantFields.id: 'legacy_p_1',
            SplitParticipantFields.billId: 'legacy_bill_1',
            SplitParticipantFields.contactName: 'Alex',
            SplitParticipantFields.shareAmount: 50.0,
            SplitParticipantFields.hasPaid: 1,
            SplitParticipantFields.paidAt: '2026-08-01T00:00:00.000',
          });
        },
      );
      await db.close();

      // 2. Open at version 25 and trigger onUpgrade
      final upgradedDb = await openDatabase(
        dbPath,
        version: 25,
        onUpgrade: (db, oldVersion, newVersion) async {
          await DatabaseHelper.instance.upgradeTestDatabase(db, oldVersion, newVersion);
        },
      );

      // Verify settlementTransactionId column exists
      final tableInfo = await upgradedDb.rawQuery('PRAGMA table_info(${TableNames.splitParticipants})');
      final colNames = tableInfo.map((row) => row['name'] as String).toList();
      expect(colNames, contains(SplitParticipantFields.settlementTransactionId));

      // Verify legacy participant is preserved with null settlementTransactionId
      final pRows = await upgradedDb.query(TableNames.splitParticipants, where: 'id = ?', whereArgs: ['legacy_p_1']);
      expect(pRows.length, 1);
      expect(pRows.first[SplitParticipantFields.contactName], 'Alex');
      expect(pRows.first[SplitParticipantFields.settlementTransactionId], isNull);

      // Verify deserializing through SplitParticipantModel works flawlessly
      final participantModel = SplitParticipantModel.fromMap(pRows.first);
      expect(participantModel.contactName, 'Alex');
      expect(participantModel.settlementTransactionId, isNull);
      expect(participantModel.hasPaid, isTrue);

      await upgradedDb.close();
      if (await databaseFactory.databaseExists(dbPath)) {
        await databaseFactory.deleteDatabase(dbPath);
      }
    });

    test('Simulate upgrading an old database from v25 directly to v26 for transaction uuid and dateModified tracking', () async {
      const dbPath = 'upgrade_v25_to_v26_test.db';
      if (await databaseFactory.databaseExists(dbPath)) {
        await databaseFactory.deleteDatabase(dbPath);
      }

      // 1. Create a database at version 25 lacking dateModified and uuid columns
      final db = await openDatabase(
        dbPath,
        version: 25,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE ${TableNames.transactions} (
              _id INTEGER PRIMARY KEY AUTOINCREMENT,
              amount REAL NOT NULL,
              description TEXT NOT NULL,
              date TEXT NOT NULL,
              isExpense INTEGER NOT NULL,
              category TEXT NOT NULL DEFAULT 'Other',
              smsId TEXT,
              deletedAt TEXT,
              account TEXT NOT NULL DEFAULT 'daily',
              isAiRefined INTEGER NOT NULL DEFAULT 0
            )
          ''');

          // Insert legacy manual transaction
          await db.insert(TableNames.transactions, {
            'amount': 45.0,
            'description': 'Legacy Grocery',
            'date': '2026-09-01T10:00:00.000',
            'isExpense': 1,
            'category': 'Groceries',
            'account': 'daily',
            'isAiRefined': 0,
          });
        },
      );
      await db.close();

      // 2. Open at version 26 and trigger onUpgrade
      final upgradedDb = await openDatabase(
        dbPath,
        version: 26,
        onUpgrade: (db, oldVersion, newVersion) async {
          await DatabaseHelper.instance.upgradeTestDatabase(db, oldVersion, newVersion);
        },
      );

      // Verify dateModified and uuid columns exist
      final tableInfo = await upgradedDb.rawQuery('PRAGMA table_info(${TableNames.transactions})');
      final colNames = tableInfo.map((row) => row['name'] as String).toList();
      expect(colNames, contains('dateModified'));
      expect(colNames, contains('uuid'));

      // Verify existing transactions had dateModified populated from date
      final txRows = await upgradedDb.query(TableNames.transactions);
      expect(txRows.length, 1);
      expect(txRows.first['description'], 'Legacy Grocery');
      expect(txRows.first['dateModified'], '2026-09-01T10:00:00.000');

      await upgradedDb.close();
      if (await databaseFactory.databaseExists(dbPath)) {
        await databaseFactory.deleteDatabase(dbPath);
      }
    });

    test('SettingsProvider loads gracefully with empty or legacy SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'hasSeenOnboarding_v1': true,
        'lastSeenVersion': '2.19.0',
        'isGridView': true, // Legacy boolean key
        // No showFinancialManager, isPeriodTrackerEnabled, categoryBudgets, or showProTips
      });

      final settings = SettingsProvider();
      await settings.loadSettings();

      // Verify graceful fallback defaults
      expect(settings.hasSeenOnboarding, isTrue); // Should NOT re-trigger onboarding
      expect(settings.lastSeenVersion, '2.19.0');
      expect(settings.isGridView, isTrue);
      expect(settings.showFinancialManager, isFalse);
      expect(settings.isPeriodTrackerEnabled, isFalse);
      expect(settings.showProTips, isTrue);
      expect(settings.categoryBudgets, isEmpty);
      expect(settings.trashAutoPurgeDays, 30);
    });

    testWidgets('WhatsNewSheet renders v4.2.1 cards and records version on dismiss', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'lastSeenVersion': '4.2.0',
      });
      final settings = SettingsProvider();
      await settings.loadSettings();

      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settings,
          child: const MaterialApp(
            home: Scaffold(
              body: WhatsNewSheet(currentVersion: '4.2.1'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check categories
      expect(find.text("New features"), findsOneWidget);
      expect(find.text("Improvements"), findsOneWidget);
      expect(find.text("Fixes"), findsOneWidget);

      // Check marquee items for v4.2.1
      expect(find.text("Streamlined 4-step welcome & Split Bills bar"), findsOneWidget);
      expect(find.text("Redesigned Note Editor dock & OLED contrast"), findsOneWidget);
      expect(find.text("Unified card themes, contrast & readability"), findsOneWidget);
      expect(find.text("Larger touch targets, RTL & safer prompts"), findsOneWidget);
      expect(find.text("Instant single-tap response & polish"), findsOneWidget);

      // Tap "Awesome, Got It!" to finish
      await tester.runAsync(() async {
        await tester.tap(find.text('Awesome, Got It!'));
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(settings.lastSeenVersion, '4.2.1');
    });
  });
}
