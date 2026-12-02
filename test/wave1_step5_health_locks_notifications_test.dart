import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/core/ui/expressive_split_button.dart';
import 'package:note_taking_app/core/ui/module_lock_gate.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/period_log_model.dart';
import 'package:note_taking_app/features/finances/presentation/screens/financial_manager_screen.dart';
import 'package:note_taking_app/features/health/presentation/screens/period_tracker_screen.dart';
import 'package:note_taking_app/features/health/presentation/widgets/cycle_insights_card.dart';
import 'package:note_taking_app/features/health/providers/period_tracker_provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/sync/presentation/widgets/qr_scanner_dialog.dart';
import 'package:note_taking_app/services/notification_service.dart';
import 'package:note_taking_app/services/period_prediction_service.dart';
import 'package:note_taking_app/utils/app_globals.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Wave 1 Step 5 - Health, AppLock, Notifications & Core UI Tests', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);
      FinancialManagerScreen.tabRedirectNotifier.value = null;
      appTabNavigationRequest.value = null;
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('PeriodLog.copyWith(clearEndDate: true) clears endDate back to ongoing', () {
      final completed = PeriodLog(
        id: 'log_1',
        startDate: DateTime.utc(2026, 10, 1),
        endDate: DateTime.utc(2026, 10, 5),
        intensity: 'Medium',
      );
      final reverted = completed.copyWith(clearEndDate: true);
      expect(reverted.endDate, isNull);
      expect(reverted.startDate, DateTime.utc(2026, 10, 1));
    });

    test('PeriodTrackerProvider.togglePeriodStatus clamps endDate >= startDate on future log', () async {
      final now = DateTime.now();
      final futureStart = DateTime.utc(now.year, now.month, now.day).add(const Duration(days: 3));
      final provider = PeriodTrackerProvider();
      await provider.loadData();
      await provider.createLog(PeriodLog(
        id: 'future_ongoing',
        startDate: futureStart,
        intensity: 'Light',
      ));

      final stopped = await provider.togglePeriodStatus();
      expect(stopped, isTrue);
      expect(provider.logs.first.endDate, futureStart);
    });

    test('NotificationService uses deterministic FNV-1a noteReminderId, neutral channel, and routes finance:budgets', () async {
      const noteId = 'note-uuid-1234';
      expect(
        NotificationService.noteReminderId(noteId),
        0x4E000000 | NotificationService.fnv1a24(noteId),
      );
      expect(NotificationService.channelName, 'Wellness Reminders');

      await NotificationService.handleNotificationTapForTest('finance:budgets');
      expect(FinancialManagerScreen.tabRedirectNotifier.value, 'Budgets');
      expect(appTabNavigationRequest.value, 'finances');
    });

    testWidgets('PeriodTrackerScreen renders Period expected today when daysUntilNext == 0 and no fake cycle defaults', (tester) async {
      final now = DateTime.now();
      final todayUtc = DateTime.utc(now.year, now.month, now.day);
      // 1 completed log started 28 days ago (ended 24 days ago): daysUntilNext == 0!
      late PeriodTrackerProvider periodProvider;
      late SettingsProvider settingsProvider;

      await tester.runAsync(() async {
        periodProvider = PeriodTrackerProvider();
        await periodProvider.loadData();
        await periodProvider.createLog(PeriodLog(
          id: 'due_today',
          startDate: todayUtc.subtract(const Duration(days: 28)),
          endDate: todayUtc.subtract(const Duration(days: 24)),
          intensity: 'Medium',
        ));
        settingsProvider = SettingsProvider();
        await settingsProvider.loadSettings();
      });

      expect(periodProvider.daysUntilNext, 0);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: periodProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
          ],
          child: const MaterialApp(
            home: PeriodTrackerScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Period expected today'), findsOneWidget);
      expect(find.text('Period overdue by 0 days'), findsNothing);
    });

    testWidgets('CycleInsightsCard shows em-dash placeholders when cycleCount == 0', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CycleInsightsCard(stats: CycleStats.initial()),
          ),
        ),
      );
      expect(find.text('—', findRichText: true), findsNWidgets(3));
      expect(find.text('±0', findRichText: true), findsNothing);
    });

    testWidgets('ExpressiveSplitButton constrains long labels cleanly in narrow containers without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 190,
                child: ExpressiveSplitButton<String>(
                  icon: const Icon(Icons.folder_open_rounded),
                  label: 'Select Very Long Takeout Archive Name',
                  onPrimaryPressed: () {},
                  menuItems: const [
                    PopupMenuItem(value: 'a', child: Text('Option A')),
                  ],
                  onSelected: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('QrScannerScreen places Positioned header above error fallback so manual button stays tappable', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: QrScannerScreen(),
        ),
      );
      await tester.pump();
      // Top Positioned header wraps the ExpressiveSliverAppBar cleanly inside Stack
      expect(find.byType(Positioned), findsOneWidget);
      expect(find.text('Scan Pair QR Code'), findsOneWidget);
    });

    test('ModuleLockGate reports Finances locked only when appLock disabled and lockFinances enabled', () async {
      SharedPreferences.setMockInitialValues({
        'appLockEnabled': false,
        'lockFinances': true,
      });
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances'), isTrue);
    });
  });
}
