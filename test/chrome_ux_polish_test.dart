import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/core/ui/app_chip.dart';
import 'package:note_taking_app/core/ui/app_morphing_fab.dart';
import 'package:note_taking_app/core/ui/expressive_shape_morph_indicator.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/settle_up_sheet.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/providers/savings_goal_provider.dart';
import 'package:note_taking_app/features/finances/providers/split_bill_provider.dart';
import 'package:note_taking_app/features/health/presentation/screens/period_tracker_screen.dart';
import 'package:note_taking_app/features/health/providers/period_tracker_provider.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/sync/data/p2p_pairing_model.dart';
import 'package:note_taking_app/features/sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:note_taking_app/screens/home_screen.dart';
import 'package:note_taking_app/services/hybrid_local_ai_service.dart';
import 'package:note_taking_app/services/local_ai_service.dart';
import 'package:note_taking_app/utils/widget_helper.dart';
import 'package:note_taking_app/widgets/home/home_app_bar.dart';
import 'package:note_taking_app/widgets/tag_filter_bar.dart';

class _FakeP2pSyncProvider extends P2pSyncProvider {
  _FakeP2pSyncProvider() : super(autoStartServer: false);

  final List<PairedDevice> _fakeDevices = [
    PairedDevice(
      deviceId: 'peer-1',
      deviceName: 'Pixel Tablet',
      ipAddress: '192.168.1.42',
      pairCode: '123456',
      lastSyncedAt: DateTime(2026, 12, 22),
    ),
  ];

  SyncStatus _fakeStatus = SyncStatus.idle;

  @override
  List<PairedDevice> get pairedDevices => _fakeDevices;

  @override
  SyncStatus get status => _fakeStatus;

  void setFakeStatus(SyncStatus status) {
    _fakeStatus = status;
    notifyListeners();
  }
}

class _ControlledSplitBillProvider extends SplitBillProvider {
  final Completer<void> settleCompleter = Completer<void>();

  @override
  Future<void> settleAllForContact(
    String contactName, {
    int? settlementTransactionId,
  }) {
    return settleCompleter.future;
  }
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

  group('AppChip visual pill sizing & 48dp outer touch target', () {
    testWidgets(
      'keeps visual pill sleek (~34dp compact / ~38dp regular) inside >=48dp tappable wrapper',
      (tester) async {
        int compactTaps = 0;
        int regularTaps = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.createTheme(null, Brightness.light),
            home: Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppChip(
                    key: const ValueKey('compact_chip'),
                    label: 'A',
                    isCompact: true,
                    onTap: () => compactTaps++,
                  ),
                  AppChip(
                    key: const ValueKey('regular_chip'),
                    label: 'Regular Filter',
                    isCompact: false,
                    onTap: () => regularTaps++,
                  ),
                  const AppChip(
                    key: ValueKey('badge_chip'),
                    label: 'Static',
                    isCompact: true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final compactOuterSize = tester.getSize(find.byKey(const ValueKey('compact_chip')));
        expect(compactOuterSize.height, greaterThanOrEqualTo(48.0));
        expect(compactOuterSize.width, greaterThanOrEqualTo(48.0));

        final compactPillFinder = find.descendant(
          of: find.byKey(const ValueKey('compact_chip')),
          matching: find.byType(AnimatedContainer),
        );
        final compactPillSize = tester.getSize(compactPillFinder);
        expect(compactPillSize.height, inInclusiveRange(32.0, 38.0));

        final regularOuterSize = tester.getSize(find.byKey(const ValueKey('regular_chip')));
        expect(regularOuterSize.height, greaterThanOrEqualTo(48.0));

        final regularPillFinder = find.descendant(
          of: find.byKey(const ValueKey('regular_chip')),
          matching: find.byType(AnimatedContainer),
        );
        final regularPillSize = tester.getSize(regularPillFinder);
        expect(regularPillSize.height, inInclusiveRange(36.0, 42.0));

        // Non-interactive badge should stay sleek without 48dp outer bloat.
        final badgeSize = tester.getSize(find.byKey(const ValueKey('badge_chip')));
        expect(badgeSize.height, inInclusiveRange(32.0, 38.0));

        // Tap inside the outer 48dp touch halo (top edge outside visual pill)
        final compactRect = tester.getRect(find.byKey(const ValueKey('compact_chip')));
        await tester.tapAt(Offset(compactRect.center.dx, compactRect.top + 1.5));
        await tester.pump();
        expect(compactTaps, 1);

        // Tap directly inside visual pill — must fire once, not twice
        await tester.tap(find.text('A'));
        await tester.pump();
        expect(compactTaps, 2);

        await tester.tap(find.text('Regular Filter'));
        await tester.pump();
        expect(regularTaps, 1);

        // Verify Android 48x48dp accessibility tap target guideline passes
        final handle = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets('deletable AppChip keeps sleek pill while exposing 48dp tap targets', (tester) async {
      int mainTaps = 0;
      int deleteTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.createTheme(null, Brightness.light),
          home: Scaffold(
            body: Center(
              child: AppChip(
                key: const ValueKey('deletable_chip'),
                label: 'Project Alpha',
                isCompact: true,
                onTap: () => mainTaps++,
                onDelete: () => deleteTaps++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pillFinder = find.descendant(
        of: find.byKey(const ValueKey('deletable_chip')),
        matching: find.byType(AnimatedContainer),
      );
      expect(tester.getSize(pillFinder).height, inInclusiveRange(32.0, 38.0));

      await tester.tap(find.text('Project Alpha'));
      await tester.pump();
      expect(mainTaps, 1);
      expect(deleteTaps, 0);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(deleteTaps, 1);

      final handle = tester.ensureSemantics();
      try {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        handle.dispose();
      }
    });
  });

  group('TagFilterBar scroll-aware fades & folder-scoped All count', () {
    late Database db;
    late NoteProvider noteProvider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);

      final repo = NoteRepository();
      // 2 notes in default 'Notes' folder, 1 note in 'Work' folder (3 total).
      await repo.createNote(Note(
        id: 'n1',
        title: 'Note One',
        content: 'Alpha',
        category: 'Notes',
        tags: ['alpha', 'beta', 'gamma', 'delta'],
        dateCreated: DateTime(2026, 12, 1),
        dateModified: DateTime(2026, 12, 1),
      ));
      await repo.createNote(Note(
        id: 'n2',
        title: 'Note Two',
        content: 'Beta',
        category: 'Notes',
        tags: ['epsilon', 'zeta', 'eta', 'theta'],
        dateCreated: DateTime(2026, 12, 2),
        dateModified: DateTime(2026, 12, 2),
      ));
      await repo.createNote(Note(
        id: 'n3',
        title: 'Work Note',
        content: 'Gamma',
        category: 'Work',
        tags: ['worktag'],
        dateCreated: DateTime(2026, 12, 3),
        dateModified: DateTime(2026, 12, 3),
      ));

      noteProvider = NoteProvider();
      await noteProvider.refreshNotes();
    });

    tearDown(() async {
      noteProvider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    testWidgets(
      'shows active-folder count on All chip, uses top:6/bottom:2 margin, and toggles fades dynamically with scroll',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ChangeNotifierProvider<NoteProvider>.value(
            value: noteProvider,
            child: MaterialApp(
              theme: AppTheme.createTheme(null, Brightness.light),
              home: Scaffold(
                body: TagFilterBar(onTagLongPress: (_) {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Active folder is 'Notes' (2 notes), while global count is 3.
        expect(find.text('All · 2'), findsOneWidget);
        expect(find.text('All · 3'), findsNothing);

        // Margin breathing room: top 6, bottom 2.
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(TagFilterBar),
            matching: find.byType(Container),
          ).first,
        );
        expect(container.margin, equals(const EdgeInsets.only(top: 6, bottom: 2)));

        // At scroll start: leading fade hidden, trailing fade visible.
        expect(find.byKey(const ValueKey('tag_filter_leading_fade')), findsNothing);
        expect(find.byKey(const ValueKey('tag_filter_trailing_fade')), findsOneWidget);

        // Scroll mid-way: both leading and trailing fades visible.
        final scrollable = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(TagFilterBar),
            matching: find.byType(Scrollable),
          ),
        );
        final maxScroll = scrollable.position.maxScrollExtent;
        expect(maxScroll, greaterThan(40));

        scrollable.position.jumpTo(maxScroll / 2);
        await tester.pump();
        expect(find.byKey(const ValueKey('tag_filter_leading_fade')), findsOneWidget);
        expect(find.byKey(const ValueKey('tag_filter_trailing_fade')), findsOneWidget);

        // Scroll to true end of lazy ListView.builder: leading fade visible, trailing fade hidden.
        for (int i = 0; i < 6 && scrollable.position.extentAfter > 0.5; i++) {
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
          await tester.pumpAndSettle();
        }
        expect(scrollable.position.extentAfter, lessThanOrEqualTo(0.5));
        expect(find.byKey(const ValueKey('tag_filter_leading_fade')), findsOneWidget);
        expect(find.byKey(const ValueKey('tag_filter_trailing_fade')), findsNothing);

        // Scroll back to start so index 0 ('All') is visible, then switch folders.
        scrollable.position.jumpTo(0);
        await tester.pumpAndSettle();

        await tester.runAsync(() async {
          noteProvider.setFolder('Work');
          await noteProvider.refreshNotes();
        });
        await tester.pumpAndSettle();
        expect(find.text('All · 1'), findsOneWidget);

        await tester.runAsync(() async {
          noteProvider.setFolder('All Notes');
          await noteProvider.refreshNotes();
        });
        await tester.pumpAndSettle();
        expect(find.text('All · 3'), findsOneWidget);
      },
    );

    testWidgets('hides both leading and trailing fades when all chips fit within viewport', (tester) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<NoteProvider>.value(
          value: noteProvider,
          child: MaterialApp(
            theme: AppTheme.createTheme(null, Brightness.light),
            home: Scaffold(
              body: TagFilterBar(onTagLongPress: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('tag_filter_leading_fade')), findsNothing);
      expect(find.byKey(const ValueKey('tag_filter_trailing_fade')), findsNothing);
    });
  });

  group('AppMorphingFab flush split geometry & dark/OLED contrast', () {
    testWidgets('uses IntrinsicHeight + full-height InkWell with zero top/bottom dead bands', (tester) async {
      int primaryTaps = 0;
      int secondaryTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.createTheme(null, Brightness.dark, oledDarkMode: false),
          home: Scaffold(
            floatingActionButton: AppMorphingFab(
              isExpanded: true,
              icon: Icons.add,
              label: 'New Note',
              onPressed: () => primaryTaps++,
              secondaryAction: IconButton(
                tooltip: 'Templates',
                icon: const Icon(Icons.style_outlined),
                onPressed: () => secondaryTaps++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Uses IntrinsicHeight + VerticalDivider + InkWell (no legacy TextButton).
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(IntrinsicHeight), findsOneWidget);
      expect(find.byType(VerticalDivider), findsOneWidget);

      final fabRect = tester.getRect(find.byType(AppMorphingFab));
      expect(fabRect.height, greaterThanOrEqualTo(56.0));

      // Verify full-height primary segment taps succeed near top and bottom edges.
      final labelCenterX = tester.getCenter(find.text('New Note')).dx;
      await tester.tapAt(Offset(labelCenterX, fabRect.top + 2.0));
      await tester.pump();
      expect(primaryTaps, 1);

      await tester.tapAt(Offset(labelCenterX, fabRect.bottom - 2.0));
      await tester.pump();
      expect(primaryTaps, 2);

      await tester.tap(find.byIcon(Icons.style_outlined));
      await tester.pump();
      expect(secondaryTaps, 1);

      // Verify strengthened dark-mode elevation & shadow contrast.
      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppMorphingFab),
          matching: find.byType(Material),
        ).first,
      );
      expect(material.elevation, equals(AppLayout.floatingElevation + 2.0));
      expect(material.shadowColor!.a, closeTo(0.42, 0.02));
    });

    testWidgets('uses zero elevation and 0.45 outlineVariant specular border in OLED mode', (tester) async {
      final oledTheme = AppTheme.createTheme(null, Brightness.dark, oledDarkMode: true);
      await tester.pumpWidget(
        MaterialApp(
          theme: oledTheme,
          home: Scaffold(
            floatingActionButton: AppMorphingFab(
              isExpanded: true,
              icon: Icons.add,
              label: 'New Note',
              onPressed: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppMorphingFab),
          matching: find.byType(Material),
        ).first,
      );
      expect(material.elevation, equals(0.0));

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(AppMorphingFab),
          matching: find.byType(Container),
        ).first,
      );
      final decoration = container.decoration as BoxDecoration;
      final border = decoration.border as Border;
      expect(border.top.width, equals(1.2));
      expect(border.top.color.a, closeTo(0.45, 0.02));
    });
  });

  group('HomeAppBar sync AnimatedSwitcher, safe truncation & rounded search icon', () {
    late Database db;
    late NoteProvider noteProvider;
    late SettingsProvider settingsProvider;
    late _FakeP2pSyncProvider syncProvider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);

      await NoteRepository().createNote(Note(
        id: 'h1',
        title: 'Long Folder Note',
        content: 'Body',
        category: 'Super Long Folder Name That Needs Ellipsis',
        dateCreated: DateTime(2026, 12, 1),
        dateModified: DateTime(2026, 12, 1),
      ));

      settingsProvider = SettingsProvider();
      await settingsProvider.loadSettings();
      noteProvider = NoteProvider();
      await noteProvider.refreshNotes();
      noteProvider.setFolder('Super Long Folder Name That Needs Ellipsis');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      syncProvider = _FakeP2pSyncProvider();
    });

    tearDown(() async {
      noteProvider.dispose();
      settingsProvider.dispose();
      syncProvider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    testWidgets(
      'uses middle-dot separator, Icons.search_rounded, ellipsis truncation without SingleChildScrollView, and AnimatedSwitcher for P2P sync',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
              ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
              ChangeNotifierProvider<P2pSyncProvider>.value(value: syncProvider),
            ],
            child: MaterialApp(
              theme: AppTheme.createTheme(null, Brightness.light),
              home: Scaffold(
                body: CustomScrollView(
                  slivers: [
                    HomeAppBar(
                      onClearSelection: () {},
                      onBulkArchive: () {},
                      onBulkDelete: () {},
                      onBulkTag: () {},
                      onBulkMoveToFolder: () {},
                      onCycleViewMode: () {},
                      onRefresh: () async {},
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 200)),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Rounded search icon
        expect(find.byIcon(Icons.search_rounded), findsOneWidget);
        expect(find.byIcon(Icons.search), findsNothing);

        // No inner SingleChildScrollView inside HomeAppBar
        expect(
          find.descendant(
            of: find.byType(HomeAppBar),
            matching: find.byType(SingleChildScrollView),
          ),
          findsNothing,
        );

        // Scope pill uses unified middle-dot separator with safe ellipsis
        final scopeTextFinder = find.text('Super Long Folder Name That Needs Ellipsis · 1');
        expect(scopeTextFinder, findsOneWidget);
        final scopeText = tester.widget<Text>(scopeTextFinder);
        expect(scopeText.maxLines, equals(1));
        expect(scopeText.overflow, equals(TextOverflow.ellipsis));

        // P2P sync button uses AnimatedSwitcher transitioning smoothly to ExpressiveShapeMorphIndicator
        expect(find.byKey(const ValueKey('home_p2p_icon_idle')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_p2p_syncing')), findsNothing);

        final syncSwitcherFinder = find.ancestor(
          of: find.byKey(const ValueKey('home_p2p_icon_idle')),
          matching: find.byType(AnimatedSwitcher),
        );
        expect(syncSwitcherFinder, findsWidgets);
        final syncSwitcher = tester.widget<AnimatedSwitcher>(syncSwitcherFinder.first);
        expect(syncSwitcher.duration, equals(AppLayout.animFast));

        syncProvider.setFakeStatus(SyncStatus.syncing);
        await tester.pump(const Duration(milliseconds: 90));
        expect(find.byKey(const ValueKey('home_p2p_syncing')), findsOneWidget);
        expect(find.byType(ExpressiveShapeMorphIndicator), findsOneWidget);

        syncProvider.setFakeStatus(SyncStatus.completed);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('home_p2p_icon_completed')), findsOneWidget);
      },
    );

    testWidgets('HomeAppBar P2P sync AnimatedSwitcher honors reduced motion', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
            ChangeNotifierProvider<P2pSyncProvider>.value(value: syncProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.createTheme(null, Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  HomeAppBar(
                    onClearSelection: () {},
                    onBulkArchive: () {},
                    onBulkDelete: () {},
                    onBulkTag: () {},
                    onBulkMoveToFolder: () {},
                    onCycleViewMode: () {},
                    onRefresh: () async {},
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 200)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final syncSwitcher = tester.widget<AnimatedSwitcher>(
        find.ancestor(
          of: find.byKey(const ValueKey('home_p2p_icon_idle')),
          matching: find.byType(AnimatedSwitcher),
        ).first,
      );
      expect(syncSwitcher.duration, equals(Duration.zero));
    });
  });

  group('HomeScreen bottom-nav re-tap scroll-to-top, rounded icons & FAB secondary haptics', () {
    late Database db;
    late SettingsProvider settingsProvider;
    late NoteProvider noteProvider;
    late FinancialManagerProvider financialProvider;
    late SplitBillProvider splitBillProvider;
    late SavingsGoalProvider savingsGoalProvider;
    late PeriodTrackerProvider periodProvider;
    late P2pSyncProvider syncProvider;
    final List<String> hapticCalls = [];

    setUp(() async {
      hapticCalls.clear();
      WidgetHelper.resetForTesting();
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
        'isPeriodTrackerEnabled': true,
        'enableHaptics': true,
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          hapticCalls.add(call.arguments.toString());
        }
        return null;
      });

      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);

      final repo = NoteRepository();
      for (int i = 0; i < 20; i++) {
        await repo.createNote(Note(
          id: 'scroll_note_$i',
          title: 'Scrollable Note $i',
          content: 'Line 1\nLine 2\nLine 3\nLine 4 for note $i',
          previewText: 'Line 1\nLine 2\nLine 3\nLine 4 for note $i',
          dateCreated: DateTime(2026, 12, 1).add(Duration(minutes: i)),
          dateModified: DateTime(2026, 12, 1).add(Duration(minutes: i)),
        ));
      }

      settingsProvider = SettingsProvider();
      await settingsProvider.loadSettings();
      noteProvider = NoteProvider();
      await noteProvider.refreshNotes();
      financialProvider = FinancialManagerProvider();
      await financialProvider.loadTransactions();
      splitBillProvider = SplitBillProvider();
      await splitBillProvider.loadSplitBills();
      savingsGoalProvider = SavingsGoalProvider();
      await savingsGoalProvider.loadGoals();
      periodProvider = PeriodTrackerProvider();
      await periodProvider.loadData();
      syncProvider = P2pSyncProvider(autoStartServer: false);
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      settingsProvider.dispose();
      noteProvider.dispose();
      financialProvider.dispose();
      splitBillProvider.dispose();
      savingsGoalProvider.dispose();
      periodProvider.dispose();
      syncProvider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      WidgetHelper.resetForTesting();
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    testWidgets(
      'uses rounded selected nav icons, re-tap scrolls Notes to top & re-expands FAB with light haptic, and secondary FAB fires light haptic',
      (tester) async {
        tester.view.physicalSize = const Size(412, 860);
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
              theme: AppTheme.createTheme(null, Brightness.light),
              localizationsDelegates: const [
                ...AppLocalizations.localizationsDelegates,
                FlutterQuillLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 350));

        // Check NavigationBar selected icons are rounded variants.
        final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
        final dests = navBar.destinations.cast<NavigationDestination>();
        expect((dests[0].selectedIcon as Icon).icon, equals(Icons.note_alt_rounded));
        expect((dests[1].selectedIcon as Icon).icon, equals(Icons.account_balance_wallet_rounded));
        expect((dests[2].selectedIcon as Icon).icon, equals(Icons.water_drop_rounded));

        // Scroll Notes feed downward so FAB collapses.
        final notesScrollView = find.byType(CustomScrollView).first;
        await tester.drag(notesScrollView, const Offset(0, -450));
        await tester.pumpAndSettle();

        final scrollable = tester.state<ScrollableState>(
          find.descendant(of: notesScrollView, matching: find.byType(Scrollable)).first,
        );
        expect(scrollable.position.pixels, greaterThan(100));
        final collapsedFab = tester.widget<AppMorphingFab>(find.byType(AppMorphingFab));
        expect(collapsedFab.isExpanded, isFalse);

        // Re-tap active Notes bottom-nav item -> scrolls to top, re-expands FAB, fires lightImpact.
        hapticCalls.clear();
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.byIcon(Icons.note_alt_rounded),
          ),
        );
        await tester.pumpAndSettle();

        expect(scrollable.position.pixels, closeTo(0.0, 1.0));
        final expandedFab = tester.widget<AppMorphingFab>(find.byType(AppMorphingFab));
        expect(expandedFab.isExpanded, isTrue);
        expect(hapticCalls, contains('HapticFeedbackType.lightImpact'));

        // Tap Templates secondary FAB action -> fires lightImpact.
        hapticCalls.clear();
        await tester.tap(find.byIcon(Icons.style_outlined));
        await tester.pump(const Duration(milliseconds: 300));
        expect(hapticCalls, contains('HapticFeedbackType.lightImpact'));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(seconds: 11));
      },
    );
  });

  group('PeriodTrackerScreen RefreshIndicator & SettleUpSheet expressive spinner', () {
    late Database db;
    late SettingsProvider settings;
    late PeriodTrackerProvider period;
    late FinancialManagerProvider fmProvider;
    late _ControlledSplitBillProvider splitProvider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);

      settings = SettingsProvider();
      await settings.loadSettings();
      period = PeriodTrackerProvider();
      await period.loadData();
      fmProvider = FinancialManagerProvider();
      await fmProvider.loadTransactions();
      splitProvider = _ControlledSplitBillProvider();
    });

    tearDown(() async {
      if (!splitProvider.settleCompleter.isCompleted) {
        splitProvider.settleCompleter.complete();
      }
      settings.dispose();
      period.dispose();
      fmProvider.dispose();
      splitProvider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    testWidgets('PeriodTrackerScreen configures RefreshIndicator edgeOffset and M3 colors', (tester) async {
      final theme = AppTheme.createTheme(null, Brightness.light);
      const topInset = 24.0;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<PeriodTrackerProvider>.value(value: period),
          ],
          child: MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: const EdgeInsets.only(top: topInset),
              ),
              child: child!,
            ),
            home: const PeriodTrackerScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final indicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
      expect(indicator.edgeOffset, equals(topInset + 72.0));
      expect(indicator.color, equals(theme.colorScheme.primary));
      expect(indicator.backgroundColor, equals(theme.colorScheme.surfaceContainerHigh));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('SettleUpSheet renders ExpressiveShapeMorphIndicator (no CircularProgressIndicator) while settling', (tester) async {
      final theme = AppTheme.createTheme(null, Brightness.dark);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<FinancialManagerProvider>.value(value: fmProvider),
            ChangeNotifierProvider<SplitBillProvider>.value(value: splitProvider),
          ],
          child: MaterialApp(
            theme: theme,
            home: const Scaffold(
              body: SettleUpSheet(
                contactName: 'Alex',
                netAmount: 1500.0,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Uncheck ledger entry so test stays strictly inside controlled provider
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();

      await tester.tap(find.text('Confirm Settle Up'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(CircularProgressIndicator), findsNothing);
      final morph = tester.widget<ExpressiveShapeMorphIndicator>(
        find.byType(ExpressiveShapeMorphIndicator),
      );
      expect(morph.size, equals(18.0));
      expect(morph.color, equals(theme.colorScheme.onPrimary));

      // Complete and cleanly tear down
      splitProvider.settleCompleter.complete();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
