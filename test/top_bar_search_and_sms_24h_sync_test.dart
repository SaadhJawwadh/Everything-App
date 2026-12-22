import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/core/ui/app_card.dart';
import 'package:note_taking_app/core/ui/expressive_shape_morph_indicator.dart';
import 'package:note_taking_app/core/ui/expressive_wavy_progress.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/presentation/screens/financial_manager_screen.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/finance_sms_sync_banner.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/finance_top_bar.dart';
import 'package:note_taking_app/services/sms_service.dart';
import 'package:note_taking_app/widgets/bouncing_widget.dart';
import 'package:note_taking_app/widgets/home/home_app_bar.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/sms_import_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Top Bar Scope Pill & Contrast Tests', () {
    testWidgets('HomeAppBar renders Folder Scope Pill with M3 Tonal Container styling', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => NoteProvider()),
            ChangeNotifierProvider(create: (_) => P2pSyncProvider(autoStartServer: false)),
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
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 200),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Verify folder scope pill text is rendered
      expect(find.text('Notes'), findsWidgets);
      final chevronFinder = find.byIcon(Icons.keyboard_arrow_down_rounded);
      expect(chevronFinder, findsWidgets);

      // Verify pill container decoration
      final containerFinder = find.ancestor(
        of: chevronFinder.first,
        matching: find.byType(Container),
      );
      expect(containerFinder, findsWidgets);

      for (final element in containerFinder.evaluate()) {
        final widget = element.widget as Container;
        final decoration = widget.decoration as BoxDecoration?;
        if (decoration?.border != null) {
          expect(decoration!.border, isNotNull);
          return;
        }
      }
      fail('No Container with border found in ancestor tree of chevron');
    });

    testWidgets('HomeAppBar renders dedicated Sort button and opens sort menu', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => NoteProvider()),
            ChangeNotifierProvider(create: (_) => P2pSyncProvider(autoStartServer: false)),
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
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 200),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Verify dedicated sort button exists
      final sortButton = find.byIcon(Icons.sort_rounded);
      expect(sortButton, findsOneWidget);

      // Verify Notes Tools button exists
      final toolsButton = find.byIcon(Icons.more_vert_rounded);
      expect(toolsButton, findsOneWidget);

      // Tap sort button and verify sort options appear
      await tester.tap(sortButton);
      await tester.pumpAndSettle();

      expect(find.text('Sort by Last Modified'), findsOneWidget);
      expect(find.text('Sort by Date Created'), findsOneWidget);
      expect(find.text('Sort by Title'), findsOneWidget);
      expect(find.text('Sort by Color'), findsOneWidget);
      // Tools items should NOT be in the sort menu
      expect(find.text('Manage Folders'), findsNothing);
      expect(find.text('Trash Bin'), findsNothing);
    });
  });

  group('Finances Top Bar Search Mode Tests', () {
    testWidgets('Tapping search icon opens top bar search field and hides normal pill', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => NoteProvider()),
            ChangeNotifierProvider(create: (_) => FinancialManagerProvider()),
            ChangeNotifierProvider(create: (_) => P2pSyncProvider(autoStartServer: false)),
          ],
          child: MaterialApp(
            theme: AppTheme.createTheme(null, Brightness.light),
            home: const FinancialManagerScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Initial state: normal header is present
      expect(find.text('Finances'), findsOneWidget);
      expect(find.byTooltip('Search transactions'), findsOneWidget);

      // Tap search icon
      await tester.tap(find.byTooltip('Search transactions'));
      await tester.pump(const Duration(milliseconds: 300));

      // In search mode: search TextField is visible, normal title is hidden
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byTooltip('Exit search'), findsOneWidget);
      expect(find.text('Finances'), findsNothing);

      // Exit search mode
      await tester.tap(find.byTooltip('Exit search'));
      await tester.pump(const Duration(milliseconds: 300));

      // Returns to normal mode
      expect(find.text('Finances'), findsOneWidget);
      expect(find.byTooltip('Search transactions'), findsOneWidget);
    });
  });

  group('SMS 24-Hour Default & Import Sheet Tests', () {
    testWidgets('SmsImportSheet options start with Last 24 hours (Default) and omit incremental fetch', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SmsImportSheet(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Verify "Last 24 hours (Default)" is present
      expect(find.text('Last 24 hours (Default)'), findsOneWidget);
      // Verify "Since Last Sync (Incremental)" is completely removed
      expect(find.textContaining('Since Last Sync'), findsNothing);
    });
  });

  group('SMS Sync Animation & M3 Expressive Parity Tests', () {
    testWidgets(
      'FinanceTopBar morphs smoothly between SMS icon, ExpressiveShapeMorphIndicator, completed, and error states with 48dp CircleBorder target',
      (tester) async {
        SharedPreferences.setMockInitialValues({'enableSmsImport': true});
        final settings = SettingsProvider();
        await settings.loadSettings();
        final finProvider = FinancialManagerProvider();
        final searchController = TextEditingController();
        int quickSyncTaps = 0;

        addTearDown(() {
          settings.dispose();
          finProvider.dispose();
          searchController.dispose();
        });

        final theme = AppTheme.createTheme(null, Brightness.dark);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
              ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
            ],
            child: MaterialApp(
              theme: theme,
              home: Scaffold(
                body: FinanceTopBar(
                  isSearching: false,
                  searchController: searchController,
                  currency: 'Rs.',
                  onExitSearch: () {},
                  onStartSearch: () {},
                  onSelectDateRange: () {},
                  onQuickImportRecentSms: () => quickSyncTaps++,
                  onOpenSavingsGoals: () {},
                  onRefreshTransactions: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Idle state: sms_outlined icon, Notes-matching BouncingWidget(passive: true, 0.94), 48x48 CircleBorder target.
        final smsIconFinder = find.byIcon(Icons.sms_outlined);
        expect(smsIconFinder, findsOneWidget);
        expect(find.byType(ExpressiveShapeMorphIndicator), findsNothing);
        expect(find.byTooltip('Quick Sync (Tap) | Advanced Import (Hold)'), findsOneWidget);

        final bouncing = tester.widget<BouncingWidget>(find.byType(BouncingWidget));
        expect(bouncing.passive, isTrue);
        expect(bouncing.scaleFactor, closeTo(0.94, 0.001));

        final syncInkWellFinder = find.descendant(
          of: find.byType(BouncingWidget),
          matching: find.byType(InkWell),
        );
        expect(syncInkWellFinder, findsOneWidget);
        final syncInkWell = tester.widget<InkWell>(syncInkWellFinder);
        expect(syncInkWell.customBorder, isA<CircleBorder>());
        final hitSize = tester.getSize(syncInkWellFinder);
        expect(hitSize.width, greaterThanOrEqualTo(48.0));
        expect(hitSize.height, greaterThanOrEqualTo(48.0));

        // Tapping idle button triggers quick sync.
        await tester.tap(syncInkWellFinder);
        await tester.pump();
        expect(quickSyncTaps, equals(1));

        // Enter active syncing state -> AnimatedSwitcher transitions with Scale + Fade into ExpressiveShapeMorphIndicator.
        finProvider.beginSmsSync();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        final morphFinder = find.byType(ExpressiveShapeMorphIndicator);
        expect(morphFinder, findsOneWidget);
        expect(
          find.ancestor(of: morphFinder, matching: find.byType(ScaleTransition)),
          findsWidgets,
        );
        expect(
          find.ancestor(of: morphFinder, matching: find.byType(FadeTransition)),
          findsWidgets,
        );

        await tester.pump(const Duration(milliseconds: 220));
        final morphIndicator = tester.widget<ExpressiveShapeMorphIndicator>(morphFinder);
        expect(morphIndicator.size, equals(20.0));
        expect(morphIndicator.color, equals(theme.colorScheme.primary));
        expect(morphIndicator.semanticLabel, equals('Syncing SMS'));
        expect(find.byTooltip('Syncing SMS...'), findsOneWidget);

        // Re-tapping while syncing must be ignored (matches HomeAppBar onTap: isSyncing ? null : ...).
        await tester.tap(syncInkWellFinder);
        await tester.pump();
        expect(quickSyncTaps, equals(1));

        // Complete sync -> transitions back to primary-tinted sms_outlined icon.
        finProvider.handleSmsSyncProgress(
          const SmsSyncProgress(
            isSyncing: false,
            found: 0,
            message: 'Up to date • No new transactions found',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();

        expect(find.byType(ExpressiveShapeMorphIndicator), findsNothing);
        final completedIcon = tester.widget<Icon>(find.byIcon(Icons.sms_outlined));
        expect(completedIcon.color, equals(theme.colorScheme.primary));

        // Error state -> shows sms_failed_outlined tinted with colorScheme.error.
        finProvider.handleSmsSyncProgress(
          const SmsSyncProgress(
            isSyncing: false,
            message: 'Sync error: inbox unavailable',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();

        final errorIcon = tester.widget<Icon>(find.byIcon(Icons.sms_failed_outlined));
        expect(errorIcon.color, equals(theme.colorScheme.error));
        expect(
          find.byTooltip('SMS sync failed — hold for import options'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'FinanceTopBar respects reduced motion and renders stadium search pill matching HomeAppBar',
      (tester) async {
        SharedPreferences.setMockInitialValues({'enableSmsImport': true});
        final settings = SettingsProvider();
        await settings.loadSettings();
        final finProvider = FinancialManagerProvider();
        final searchController = TextEditingController();

        addTearDown(() {
          settings.dispose();
          finProvider.dispose();
          searchController.dispose();
        });

        final theme = AppTheme.createTheme(null, Brightness.light);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
              ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
            ],
            child: MaterialApp(
              theme: theme,
              home: MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Scaffold(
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
          ),
        );

        finProvider.beginSmsSync();
        // Under reduced motion, ExpressiveShapeMorphIndicator stops ticking and AnimatedSwitcher uses Duration.zero.
        await tester.pumpAndSettle();

        expect(find.byType(ExpressiveShapeMorphIndicator), findsOneWidget);
        final syncSwitchers = tester
            .widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher))
            .toList();
        expect(syncSwitchers, isNotEmpty);
        for (final switcher in syncSwitchers) {
          expect(switcher.duration, equals(Duration.zero));
        }

        // Verify search mode uses M3 Expressive stadium search pill container.
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
              ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
            ],
            child: MaterialApp(
              theme: theme,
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
        await tester.pump();

        final searchPillFinder = find.ancestor(
          of: find.byType(TextField),
          matching: find.byType(Container),
        );
        bool foundStadiumPill = false;
        for (final element in searchPillFinder.evaluate()) {
          final container = element.widget as Container;
          final decoration = container.decoration;
          if (decoration is BoxDecoration &&
              decoration.color == theme.colorScheme.surfaceContainerHigh &&
              decoration.borderRadius == BorderRadius.circular(AppLayout.radiusMAX)) {
            foundStadiumPill = true;
            break;
          }
        }
        expect(foundStadiumPill, isTrue);
      },
    );

    testWidgets(
      'FinanceSmsSyncBanner renders M3 tonal AppCard with leading morph badge, wavy progress, >=48dp cancel pill, and reduced-motion support',
      (tester) async {
        bool cancelled = false;
        final theme = AppTheme.createTheme(null, Brightness.dark);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: FinanceSmsSyncBanner(
                  progress: const SmsSyncProgress(
                    isSyncing: true,
                    scanned: 12,
                    total: 40,
                    found: 3,
                  ),
                  onCancel: () => cancelled = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppCard), findsOneWidget);
        expect(find.text('Scanning 12 / 40 messages • 3 found'), findsOneWidget);

        final morph = tester.widget<ExpressiveShapeMorphIndicator>(
          find.byType(ExpressiveShapeMorphIndicator),
        );
        expect(morph.size, equals(18.0));
        expect(morph.color, equals(theme.colorScheme.primary));

        final wavy = tester.widget<ExpressiveWavyLinearProgress>(
          find.byType(ExpressiveWavyLinearProgress),
        );
        expect(wavy.value, closeTo(0.3, 0.001));

        final cancelInkWellFinder = find.ancestor(
          of: find.text('Cancel'),
          matching: find.byType(InkWell),
        );
        expect(cancelInkWellFinder, findsOneWidget);
        final cancelHitSize = tester.getSize(cancelInkWellFinder);
        expect(cancelHitSize.width, greaterThanOrEqualTo(48.0));
        expect(cancelHitSize.height, greaterThanOrEqualTo(48.0));

        await tester.tap(cancelInkWellFinder);
        await tester.pump();
        expect(cancelled, isTrue);
      },
    );

    testWidgets(
      'FinancialManagerScreen configures M3 RefreshIndicator below top bar, animates sync banner, holds/releases cleanly, and shows completion SnackBar',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues({'enableSmsImport': true});
        final settings = SettingsProvider();
        await settings.loadSettings();
        final finProvider = FinancialManagerProvider();
        final noteProvider = NoteProvider();
        final p2pProvider = P2pSyncProvider(autoStartServer: false);

        try {
          final theme = AppTheme.createTheme(null, Brightness.dark);

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<SettingsProvider>.value(value: settings),
                ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
                ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
                ChangeNotifierProvider<P2pSyncProvider>.value(value: p2pProvider),
              ],
              child: MaterialApp(
                theme: theme,
                home: const MediaQuery(
                  data: MediaQueryData(
                    size: Size(1200, 2400),
                    padding: EdgeInsets.only(top: 24),
                  ),
                  child: FinancialManagerScreen(),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));

          // Verify RefreshIndicator uses M3 tokens and clears pinned SliverAppBar (24 + 72 = 96).
          final refreshIndicator = tester.widget<RefreshIndicator>(
            find.byType(RefreshIndicator),
          );
          expect(refreshIndicator.edgeOffset, closeTo(96.0, 0.1));
          expect(refreshIndicator.color, equals(theme.colorScheme.primary));
          expect(
            refreshIndicator.backgroundColor,
            equals(theme.colorScheme.surfaceContainerHigh),
          );

          // Start optimistic sync with hold -> top bar morph indicator & banner appear immediately.
          finProvider.beginSmsSync(holdUntilReleased: true);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));

          expect(find.byType(FinanceSmsSyncBanner), findsOneWidget);
          // One morph indicator in FinanceTopBar + one in FinanceSmsSyncBanner.
          expect(find.byType(ExpressiveShapeMorphIndicator), findsNWidgets(2));

          // Fast completion while held buffers until release so animation stays visible.
          finProvider.handleSmsSyncProgress(
            const SmsSyncProgress(
              isSyncing: false,
              found: 0,
              message: 'Up to date • No new transactions found',
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(finProvider.isSmsSyncing, isTrue);
          expect(find.byType(FinanceSmsSyncBanner), findsOneWidget);

          // Release hold -> settles cleanly, hides banner, and surfaces completion SnackBar.
          finProvider.releaseSmsSyncHold();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          await tester.pump();

          expect(finProvider.isSmsSyncing, isFalse);
          expect(finProvider.smsSyncStatus, equals(SmsSyncStatus.completed));
          expect(find.byType(FinanceSmsSyncBanner), findsNothing);
          expect(find.text('Up to date • No new transactions found'), findsOneWidget);

          // Start again and verify tapping Cancel inside the banner dismisses immediately.
          finProvider.beginSmsSync(holdUntilReleased: true);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));
          expect(find.byType(FinanceSmsSyncBanner), findsOneWidget);

          await tester.tap(find.text('Cancel'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));

          expect(finProvider.isSmsSyncing, isFalse);
          expect(finProvider.smsSyncStatus, equals(SmsSyncStatus.idle));
          expect(find.byType(FinanceSmsSyncBanner), findsNothing);
          expect(find.text('Sync cancelled by user'), findsOneWidget);

          // Safety check: forceIdleIfUnfinished guarantees no stuck spinner when stream stays silent.
          finProvider.beginSmsSync(holdUntilReleased: true);
          expect(finProvider.isSmsSyncing, isTrue);
          finProvider.releaseSmsSyncHold(forceIdleIfUnfinished: true);
          expect(finProvider.isSmsSyncing, isFalse);
          expect(finProvider.smsSyncStatus, equals(SmsSyncStatus.idle));

          // Verify search pill inside FinancialManagerScreen stays 48dp (not stretched to 60dp).
          await tester.tap(find.byIcon(Icons.search_rounded));
          await tester.pump();
          expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
          final pillContainers = find.ancestor(
            of: find.byType(TextField),
            matching: find.byType(Container),
          );
          double? measuredPillHeight;
          for (final element in pillContainers.evaluate()) {
            final container = element.widget as Container;
            final decoration = container.decoration;
            if (decoration is BoxDecoration &&
                decoration.borderRadius == BorderRadius.circular(AppLayout.radiusMAX)) {
              measuredPillHeight = tester.getSize(find.byWidget(container)).height;
              break;
            }
          }
          expect(measuredPillHeight, closeTo(48.0, 0.5));
        } finally {
          // Dispose before test body returns so P2pSyncProvider's periodic timer
          // is cancelled prior to AutomatedTestWidgetsFlutterBinding._verifyInvariants.
          await tester.pumpWidget(const SizedBox.shrink());
          p2pProvider.dispose();
          finProvider.dispose();
          noteProvider.dispose();
          settings.dispose();
        }
      },
    );

    testWidgets(
      'Disposing FinancialManagerScreen during an active SMS sync hold releases root provider without leaving a stuck spinner',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues({'enableSmsImport': true});
        final settings = SettingsProvider();
        await settings.loadSettings();
        final finProvider = FinancialManagerProvider();
        final noteProvider = NoteProvider();
        final p2pProvider = P2pSyncProvider(autoStartServer: false);

        try {
          Widget buildHost({required bool showFinances}) {
            return MultiProvider(
              providers: [
                ChangeNotifierProvider<SettingsProvider>.value(value: settings),
                ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
                ChangeNotifierProvider<FinancialManagerProvider>.value(value: finProvider),
                ChangeNotifierProvider<P2pSyncProvider>.value(value: p2pProvider),
              ],
              child: MaterialApp(
                theme: AppTheme.createTheme(null, Brightness.dark),
                home: showFinances
                    ? const FinancialManagerScreen()
                    : const Scaffold(body: SizedBox.shrink()),
              ),
            );
          }

          // Case 1: buffered completion arrives while held, then screen unmounts.
          await tester.pumpWidget(buildHost(showFinances: true));
          await tester.pump(const Duration(milliseconds: 200));

          finProvider.beginSmsSync(holdUntilReleased: true);
          finProvider.handleSmsSyncProgress(
            const SmsSyncProgress(
              isSyncing: false,
              found: 0,
              message: 'Up to date • No new transactions found',
            ),
          );
          expect(finProvider.isSmsSyncing, isTrue);
          expect(finProvider.hasPendingSmsSyncHold, isTrue);

          // Unmount FinancialManagerScreen while keeping root finProvider alive.
          await tester.pumpWidget(buildHost(showFinances: false));
          await tester.pump();

          expect(finProvider.isSmsSyncing, isFalse);
          expect(finProvider.hasPendingSmsSyncHold, isFalse);
          expect(finProvider.smsSyncStatus, equals(SmsSyncStatus.completed));

          // Case 2: hold active with no completion event yet, then screen unmounts.
          await tester.pumpWidget(buildHost(showFinances: true));
          await tester.pump(const Duration(milliseconds: 200));

          finProvider.beginSmsSync(holdUntilReleased: true);
          expect(finProvider.isSmsSyncing, isTrue);

          await tester.pumpWidget(buildHost(showFinances: false));
          await tester.pump();

          expect(finProvider.isSmsSyncing, isFalse);
          expect(finProvider.hasPendingSmsSyncHold, isFalse);
          expect(finProvider.smsSyncStatus, equals(SmsSyncStatus.idle));
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          p2pProvider.dispose();
          finProvider.dispose();
          noteProvider.dispose();
          settings.dispose();
        }
      },
    );
  });
}
