import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/core/services/app_function_inbox_service.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/features/health/presentation/widgets/cycle_insights_card.dart';
import 'package:note_taking_app/features/health/presentation/widgets/period_calendar_card.dart';
import 'package:note_taking_app/features/health/presentation/widgets/period_log_dashboard_card.dart';
import 'package:note_taking_app/features/health/providers/period_tracker_provider.dart';
import 'package:note_taking_app/features/notes/services/note_migration_service.dart';
import 'package:note_taking_app/services/p2p_web_companion.dart';
import 'package:note_taking_app/services/period_prediction_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('P2pWebCompanion.sanitizeBackupForCompanion masks locked finances via camelCase prefs', () async {
    SharedPreferences.setMockInitialValues({'lockFinances': true});
    final sanitized = await P2pWebCompanion.sanitizeBackupForCompanion({
      'notes': [
        {'id': 'n1', 'title': 'Public', 'isLocked': 0},
        {'id': 'n2', 'title': 'Secret', 'isLocked': 1},
      ],
      'transactions': [
        {'id': 1, 'amount': 500}
      ],
      'splitBills': [
        {'id': 'sb1'}
      ],
      'savingsGoals': [
        {'id': 'sg1'}
      ],
    });

    expect((sanitized['notes'] as List).length, equals(1));
    expect(sanitized.containsKey('transactions'), isFalse);
    expect(sanitized.containsKey('splitBills'), isFalse);
    expect(sanitized.containsKey('savingsGoals'), isFalse);
  });

  test('iOS AppIntents & WidgetCacheStore use matching action/id schema and atomic clear', () {
    final appIntents = File('ios/EverythingWidgetsExtension/EverythingAppIntents.swift').readAsStringSync();
    expect(appIntents, contains('"action": "log_expense"'));
    expect(appIntents, contains('"action": "parse_bank_message"'));
    expect(appIntents, contains('"action": "create_note"'));
    expect(appIntents, contains('"id": UUID().uuidString'));

    final cacheStore = File('ios/Shared/WidgetCacheStore.swift').readAsStringSync();
    expect(cacheStore, contains('d.set("[]", forKey: keyPendingAppFunctions)'));
  });

  testWidgets('AppFunctionInboxService drains parse_bank_message into SQLite', (tester) async {
    late Database db;
    await tester.runAsync(() async {
      db = await openDatabase(
        inMemoryDatabasePath,
        version: 28,
        onCreate: (db, version) async => DatabaseHelper.instance.createTestDatabase(db),
      );
      DatabaseHelper.setMockDatabase(db);
    });
    addTearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    SharedPreferences.setMockInitialValues({
      AppFunctionInboxService.queueKey: jsonEncode([
        {
          'id': 'ios-bank-1',
          'action': 'parse_bank_message',
          'rawBankMessage': 'Your card ending 4242 spent LKR 1,250.00 at Keells Super today.',
          'sender': 'BANK',
        }
      ]),
    });

    late BuildContext capturedContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final rows = await tester.runAsync(() async {
      await AppFunctionInboxService.drainPendingQueue(capturedContext);
      return db.query('transactions');
    });
    expect(rows!.length, equals(1));
    expect(rows.first['amount'], equals(1250.0));
  });

  testWidgets('Health discreet mode masks insights/dashboard/calendar and calendar shows legend', (tester) async {
    const stats = CycleStats(
      avgCycleLength: 28,
      avgPeriodDuration: 5,
      regularityScore: 95,
      variationDays: 1,
      cycleCount: 3,
      regularityLabel: 'Very Regular',
    );
    final provider = PeriodTrackerProvider();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const CycleInsightsCard(stats: stats, isDiscreetMode: true),
                PeriodLogDashboardCard(
                  selectedDay: DateTime.utc(2026, 12, 3),
                  provider: provider,
                  isDiscreetMode: true,
                ),
                PeriodCalendarCard(
                  focusedDay: DateTime.utc(2026, 12, 3),
                  selectedDay: DateTime.utc(2026, 12, 3),
                  provider: provider,
                  onDaySelected: (_, __) {},
                  onPageChanged: (_) {},
                  isDiscreetMode: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Avg Period'), findsNothing);
    expect(find.text('Private Mode'), findsOneWidget);
    expect(find.text('Start Period'), findsNothing);
    expect(find.text('Logged'), findsOneWidget);
    expect(find.text('Predicted'), findsOneWidget);
    expect(find.text('Fertile'), findsOneWidget);
  });

  test('NoteMigrationService defaults markdown color to 0', () async {
    final tempDir = await Directory.systemTemp.createTemp('keep_migration_test');
    addTearDown(() => tempDir.delete(recursive: true));
    final mdFile = File('${tempDir.path}/sample_note.md')
      ..writeAsStringSync('# Sample Note\nHello world');

    final note = await NoteMigrationService.parseMarkdownFileForTest(mdFile);
    expect(note, isNotNull);
    expect(note!.color, equals(0));
  });
}
