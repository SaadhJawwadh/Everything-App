import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'package:note_taking_app/core/services/app_function_inbox_service.dart';
import 'package:note_taking_app/core/services/app_intent_dispatcher.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/finances/data/transaction_repository.dart';
import 'package:note_taking_app/features/finances/presentation/screens/financial_manager_screen.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/finances_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/security_settings_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:note_taking_app/utils/widget_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  final List<MethodCall> widgetCalls = [];

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    widgetCalls.clear();
    FinancialManagerScreen.tabRedirectNotifier.value = null;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.saadhjawwadh.notebook/widget'),
      (MethodCall methodCall) async {
        widgetCalls.add(methodCall);
        return null;
      },
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.saadhjawwadh.notebook/device_lock'),
      (MethodCall methodCall) async => null,
    );

    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await DatabaseHelper.instance.createTestDatabase(db);
    DatabaseHelper.setMockDatabase(db);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await db.close();
    DatabaseHelper.setMockDatabase(null);
  });

  group('Wave 2: Cross-Engine Sync & Midnight Rollover', () {
    test('Synthetic __pending_new_tasks__ quick-add rewrites pending toggle noteId and checks item in SQLite', () async {
      String quickAddsChannel = jsonEncode([
        {
          'id': 'qa_1',
          'noteId': '__pending_new_tasks__',
          'targetNoteTitle': 'Weekend Errands',
          'text': 'Buy lightbulbs',
          'timestamp': 1000,
        },
      ]);
      String togglesChannel = jsonEncode([
        {
          'noteId': '__pending_new_tasks__',
          'lineIndex': -1,
          'text': 'Buy lightbulbs',
          'isDone': true,
          'timestamp': 2000,
        },
      ]);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('com.saadhjawwadh.notebook/widget'),
        (MethodCall methodCall) async {
          widgetCalls.add(methodCall);
          if (methodCall.method == 'getPendingTodoQuickAdds') {
            return quickAddsChannel;
          }
          if (methodCall.method == 'setPendingTodoQuickAdds') {
            quickAddsChannel = methodCall.arguments as String? ?? '[]';
            return true;
          }
          if (methodCall.method == 'getPendingTodoToggles') {
            return togglesChannel;
          }
          if (methodCall.method == 'setPendingTodoToggles') {
            togglesChannel = methodCall.arguments as String? ?? '[]';
            return true;
          }
          return null;
        },
      );

      await WidgetHelper.syncPendingTodoToggles();

      final notes = await NoteRepository.instance.readAllNotes();
      final created = notes.firstWhere((n) => n.title == 'Weekend Errands');
      expect(created.content, contains('Buy lightbulbs'));
      expect(created.content, contains('"list":"checked"'));
      expect(quickAddsChannel, '[]');
      expect(togglesChannel, '[]');
    });

    test('WidgetHelper.updateWidgetData emits snapshotDate, snapshotMonth, and monthLabel', () async {
      await WidgetHelper.updateWidgetData();

      final syncCall = widgetCalls.lastWhere(
        (c) => c.method == 'syncFinanceSnapshot',
      );
      final snapshot = jsonDecode(syncCall.arguments as String) as Map<String, dynamic>;
      final now = DateTime.now();
      final expectedDate =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final expectedMonth =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';

      expect(snapshot['snapshotDate'], expectedDate);
      expect(snapshot['snapshotMonth'], expectedMonth);
      expect((snapshot['monthLabel'] as String?)?.isNotEmpty, isTrue);
    });
  });

  group('Wave 2: AppFunctions Inbox targetNoteTitle & Real Undo', () {
    testWidgets('add_task resolves targetNoteTitle and Undo restores pre-mutation note content', (tester) async {
      final existingId = const Uuid().v4();
      final now = DateTime.now();
      final initialContent = jsonEncode([
        {'insert': 'Existing task'},
        {'insert': '\n', 'attributes': {'list': 'unchecked'}},
      ]);
      await tester.runAsync(() async {
        await NoteRepository.instance.createNote(
          Note(
            id: existingId,
            title: 'Groceries',
            content: initialContent,
            dateCreated: now,
            dateModified: now,
            category: 'Notes',
          ),
        );
      });

      final queue = [
        {
          'action': 'add_task',
          'id': 'af_task_1',
          'title': 'Oat milk',
          'targetNoteTitle': 'Groceries',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
      ];
      SharedPreferences.setMockInitialValues({
        AppFunctionInboxService.queueKey: jsonEncode(queue),
      });

      final finProvider = FinancialManagerProvider();
      final noteProvider = await tester.runAsync(() async {
        final np = NoteProvider();
        await Future.delayed(const Duration(milliseconds: 50));
        return np;
      });
      final settings = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: finProvider),
            ChangeNotifierProvider.value(value: noteProvider!),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AppFunctionInboxService.drainPendingQueue(context),
                  child: const Text('Drain'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.runAsync(() async {
        await tester.tap(find.text('Drain'));
        for (int i = 0; i < 100; i++) {
          await Future.delayed(const Duration(milliseconds: 25));
          if (!AppFunctionInboxService.isDraining) break;
        }
      });
      await tester.pump();

      await tester.runAsync(() async {
        final note = await NoteRepository.instance.readNote(existingId);
        expect(note, isNotNull);
        expect(note!.content, contains('Oat milk'));
      });

      expect(find.text('Undo'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));

      await tester.runAsync(() async {
        await tester.tap(find.text('Undo'));
        await Future.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump(const Duration(seconds: 5));

      await tester.runAsync(() async {
        final reverted = await NoteRepository.instance.readNote(existingId);
        expect(reverted, isNotNull);
        expect(reverted!.content, initialContent);
      });
    });

    testWidgets('drains pending_appfunctions_undo to revert already-drained log_expense', (tester) async {
      final queue = [
        {
          'action': 'log_expense',
          'id': 'af_tx_undo_1',
          'amount': 320.0,
          'description': 'Train ticket',
          'category': 'Transport',
          'accountType': 'daily',
          'isExpense': true,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
      ];
      SharedPreferences.setMockInitialValues({
        AppFunctionInboxService.queueKey: jsonEncode(queue),
      });

      final finProvider = FinancialManagerProvider();
      final noteProvider = await tester.runAsync(() async {
        final np = NoteProvider();
        await Future.delayed(const Duration(milliseconds: 50));
        return np;
      });
      final settings = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: finProvider),
            ChangeNotifierProvider.value(value: noteProvider!),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AppFunctionInboxService.drainPendingQueue(context),
                  child: const Text('Drain'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.runAsync(() async {
        await tester.tap(find.text('Drain'));
        for (int i = 0; i < 100; i++) {
          await Future.delayed(const Duration(milliseconds: 25));
          if (!AppFunctionInboxService.isDraining) break;
        }
        final txsBefore = await TransactionRepository.instance.readAllTransactions();
        expect(txsBefore.length, 1);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          AppFunctionInboxService.undoQueueKey,
          jsonEncode(['af_tx_undo_1']),
        );

        await tester.tap(find.text('Drain'));
        for (int i = 0; i < 100; i++) {
          await Future.delayed(const Duration(milliseconds: 25));
          if (!AppFunctionInboxService.isDraining) break;
        }
        final txsAfter = await TransactionRepository.instance.readAllTransactions();
        expect(txsAfter, isEmpty);
      });
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('Wave 2: Intent Dispatch & Opt-In Widget Privacy Toggle', () {
    testWidgets('AppIntentDispatcher routes view_split_bills and open_finance_settings', (tester) async {
      SharedPreferences.setMockInitialValues({
        'showFinancialManager': true,
      });
      final settings = SettingsProvider();
      await tester.runAsync(() => settings.loadSettings());
      final finProvider = FinancialManagerProvider();
      final noteProvider = await tester.runAsync(() async {
        final np = NoteProvider();
        await Future.delayed(const Duration(milliseconds: 50));
        return np;
      });

      int switchedTab = -1;
      String? pendingAction = 'view_split_bills';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('com.saadhjawwadh.notebook/widget'),
        (MethodCall methodCall) async {
          if (methodCall.method == 'peekPendingAction') {
            return null;
          }
          if (methodCall.method == 'getPendingAction') {
            final act = pendingAction;
            pendingAction = null;
            return act;
          }
          if (methodCall.method == 'getPendingIntentExtras') {
            return <String, String>{};
          }
          return null;
        },
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: finProvider),
            ChangeNotifierProvider.value(value: noteProvider!),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AppIntentDispatcher.processPendingIntents(
                    context: context,
                    onSwitchTab: (idx) => switchedTab = idx,
                    destinations: const [
                      SizedBox.shrink(),
                      FinancialManagerScreen(),
                    ],
                  ),
                  child: const Text('Dispatch'),
                ),
              ),
            ),
          ),
        ),
      );

        await tester.tap(find.text('Dispatch'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(switchedTab, 1);
        expect(FinancialManagerScreen.tabRedirectNotifier.value, 'Split Bills');

        pendingAction = 'open_finance_settings';
        await tester.tap(find.text('Dispatch'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(FinancesSettingsScreen), findsOneWidget);
    });

    testWidgets('SecuritySettingsScreen exposes Hide Widget Content When Locked when locked on Android', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        SharedPreferences.setMockInitialValues({
          'appLockEnabled': true,
          'hideWidgetDataWhenLocked': false,
        });
        final settings = SettingsProvider();
        await tester.runAsync(() => settings.loadSettings());

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settings,
            child: const MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: SecuritySettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tileFinder = find.text('Hide Widget Content When Locked');
        expect(tileFinder, findsOneWidget);

        await tester.ensureVisible(tileFinder);
        await tester.tap(tileFinder);
        await tester.pumpAndSettle();

        expect(settings.hideWidgetDataWhenLocked, isTrue);
        final syncCalls = widgetCalls.where((c) => c.method == 'syncWidgetConfig').toList();
        expect(syncCalls, isNotEmpty);
        final args = Map<String, dynamic>.from(syncCalls.last.arguments as Map);
        expect(args['hideWidgetDataWhenLocked'], isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
