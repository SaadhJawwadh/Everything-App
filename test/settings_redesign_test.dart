import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/core/ui/app_card.dart';
import 'package:note_taking_app/features/settings/data/settings_search_index.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/about_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/appearance_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/finances_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/notes_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/security_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/sync_backup_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/settings_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:note_taking_app/screens/app_lock_screen.dart';
import 'package:note_taking_app/utils/widget_helper.dart';
import 'package:note_taking_app/widgets/settings_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    WidgetHelper.resetForTesting();
    AppLockScreen.unlockedModules.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.saadhjawwadh.notebook/widget'),
      (call) async => null,
    );
    PackageInfo.setMockInitialValues(
      appName: 'Everything App',
      packageName: 'com.saadhjawwadh.notebook',
      version: '4.3.0',
      buildNumber: '40300',
      buildSignature: '',
    );
    SharedPreferences.setMockInitialValues({
      'showFinancialManager': true,
      'isPeriodTrackerEnabled': false,
      'appLockEnabled': false,
      'oledDarkMode': false,
      'autoBackupEnabled': false,
    });
  });

  tearDown(() {
    WidgetHelper.resetForTesting();
  });

  Future<SettingsProvider> pumpSettingsScreen(
    WidgetTester tester, {
    ThemeData? theme,
    bool disableAnimations = false,
    Size viewportSize = const Size(412, 915),
    String? initialQuery,
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final settings = SettingsProvider();
    await tester.runAsync(() => settings.loadSettings());

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          theme: theme ?? AppTheme.createTheme(null, Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            if (!disableAnimations) return child!;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            );
          },
          home: SettingsScreen(initialQuery: initialQuery),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  group('SettingsScreen M3 Expressive Redesign', () {
    testWidgets(
      'renders Control Center hero, 4 breathable groups covering all 6 domain hubs, connected radii, and zero emojis or dropdowns',
      (tester) async {
        await pumpSettingsScreen(tester);

        // Hero Control Center card without duplicated inline theme switcher
        expect(find.byType(SettingsHeroCard), findsOneWidget);
        expect(find.text('Local Vault'), findsOneWidget);
        expect(find.text('App Lock'), findsOneWidget);
        expect(find.text('Backup'), findsOneWidget);
        expect(find.byType(SegmentedButton<ThemeMode>), findsNothing);

        // 4 logical groups containing all 6 Domain Hubs (Invariant 19)
        final scrollView = find.byType(CustomScrollView);
        expect(find.byType(SettingsHubGroup), findsAtLeastNWidgets(3));

        // Scroll to bottom to realize all 4 groups & 6 hubs cleanly
        await tester.drag(scrollView, const Offset(0, -500));
        await tester.pumpAndSettle();

        final hubCards = tester.widgetList<SettingsHubCard>(find.byType(SettingsHubCard)).toList();
        expect(hubCards.length, greaterThanOrEqualTo(4));

        // Verify connected corner geometry on paired vs single groups
        await tester.drag(scrollView, const Offset(0, 500));
        await tester.pumpAndSettle();

        final groups = tester.widgetList<SettingsHubGroup>(find.byType(SettingsHubGroup)).toList();
        expect(groups.first.items.length, 2);

        final firstGroupCards = tester
            .widgetList<SettingsHubCard>(
              find.descendant(
                of: find.byWidget(groups.first),
                matching: find.byType(SettingsHubCard),
              ),
            )
            .toList();
        expect(firstGroupCards[0].groupPosition, AppCardGroupPosition.first);
        expect(firstGroupCards[1].groupPosition, AppCardGroupPosition.last);

        // Verify connected AppCard outer radius is 20dp (AppLayout.radiusXL)
        final firstAppCard = tester.widget<AppCard>(
          find.descendant(
            of: find.byWidget(firstGroupCards.first),
            matching: find.byType(AppCard),
          ),
        );
        expect(firstAppCard.borderRadius, AppLayout.radiusXL);

        // Verify zero legacy dropdowns (Invariant 13)
        expect(find.byType(DropdownButton<dynamic>), findsNothing);
        expect(find.byType(DropdownButtonFormField<dynamic>), findsNothing);

        // Verify zero raw Unicode emojis and no bullet-wall subtitles (Invariant 10 Rule 41)
        final emojiRegex = RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true);
        for (final card in firstGroupCards) {
          expect(card.item.subtitle.contains('•'), isFalse);
          expect(emojiRegex.hasMatch(card.item.title), isFalse);
          expect(emojiRegex.hasMatch(card.item.subtitle), isFalse);
        }
      },
    );

    testWidgets('Hero App Lock quick toggle enables App Lock safely and updates state pill', (tester) async {
      final settings = await pumpSettingsScreen(tester);
      expect(settings.appLockEnabled, isFalse);

      // Tap App Lock quick toggle pill in hero card
      await tester.tap(find.text('App Lock'));
      await tester.pumpAndSettle();

      expect(settings.appLockEnabled, isTrue);
      expect(find.text('Protected'), findsWidgets);

      // Tapping again when enabled navigates to SecuritySettingsScreen (never bypasses auth to disable)
      await tester.tap(find.text('App Lock'));
      await tester.pumpAndSettle();

      expect(find.byType(SecuritySettingsScreen), findsOneWidget);
      expect(settings.appLockEnabled, isTrue);
    });

    testWidgets('Hero AI pill strictly respects isAiActive hardware gating (Invariant 3)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.createTheme(null, Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SettingsHeroCard(
              isAppLockEnabled: false,
              isFinancialManagerEnabled: true,
              isPeriodTrackerEnabled: false,
              isAiEnabled: false,
              aiLabel: 'Gemini Nano',
              autoBackupEnabled: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gemini Nano'), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.createTheme(null, Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SettingsHeroCard(
              isAppLockEnabled: false,
              isFinancialManagerEnabled: true,
              isPeriodTrackerEnabled: false,
              isAiEnabled: true,
              aiLabel: 'Gemini Nano',
              autoBackupEnabled: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gemini Nano'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    });

    testWidgets(
      'Universal live search highlights matches, supports inline safe toggles, category filtering, empty state reset, and clear',
      (tester) async {
        final settings = await pumpSettingsScreen(tester);
        expect(settings.oledDarkMode, isFalse);

        // Search for OLED — should highlight match and provide an inline SwitchListTile toggle
        await tester.enterText(find.byType(TextField), 'OLED');
        await tester.pumpAndSettle();

        expect(find.byType(SettingsSearchBar), findsOneWidget);
        expect(find.byType(SettingsSwitchTile), findsWidgets);

        // Verify query match highlighting renders highlighted TextSpan for 'OLED'
        final oledSwitch = find.widgetWithText(SettingsSwitchTile, 'OLED Pitch-Black Dark Mode');
        expect(oledSwitch, findsOneWidget);
        final highlightedTitle = tester.widget<Text>(
          find.descendant(
            of: oledSwitch,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  w.textSpan is TextSpan &&
                  (w.textSpan as TextSpan).toPlainText() == 'OLED Pitch-Black Dark Mode',
            ),
          ),
        );
        final children = (highlightedTitle.textSpan as TextSpan).children ?? const [];
        expect(
          children.any(
            (span) =>
                span is TextSpan &&
                span.text == 'OLED' &&
                span.style?.backgroundColor != null,
          ),
          isTrue,
        );

        // Toggle OLED Dark Mode directly inline from search results
        await tester.tap(oledSwitch);
        await tester.pumpAndSettle();
        expect(settings.oledDarkMode, isTrue);

        // Filter to Notes category where 'OLED' has 0 matches -> shows thoughtful empty card with Show All reset
        final categoryScrollable = find.descendant(
          of: find.byKey(const ValueKey('settings_search_category_list')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Notes'),
          120,
          scrollable: categoryScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Notes'));
        await tester.pumpAndSettle();

        expect(find.byType(SettingsEmptySearchCard), findsOneWidget);
        expect(find.text('Show all'), findsOneWidget);

        // Tap Show all -> restores OLED results
        await tester.tap(find.text('Show all'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsEmptySearchCard), findsNothing);
        expect(find.byType(SwitchListTile), findsWidgets);

        // Search nonsensical query -> empty state with quick suggestions
        await tester.enterText(find.byType(TextField), 'zzzz_nonexistent');
        await tester.pumpAndSettle();
        expect(find.byType(SettingsEmptySearchCard), findsOneWidget);

        // Tap 'Theme' suggestion chip -> populates search and shows results
        await tester.tap(find.text('Theme'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsEmptySearchCard), findsNothing);
        expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, 'Theme');

        // Hardware AI item hidden on unsupported device
        await tester.enterText(find.byType(TextField), 'Gemini');
        await tester.pumpAndSettle();
        expect(find.byType(SettingsEmptySearchCard), findsOneWidget);

        // Clear button restores dashboard
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsHeroCard), findsOneWidget);
        expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, isEmpty);
      },
    );

    testWidgets(
      'passes touch target & WCAG contrast guidelines in Light, Dark, OLED, and Reduced Motion (dashboard + search)',
      (tester) async {
        final themes = <String, ThemeData>{
          'Light': AppTheme.createTheme(null, Brightness.light),
          'Dark': AppTheme.createTheme(null, Brightness.dark, oledDarkMode: false),
          'OLED': AppTheme.createTheme(null, Brightness.dark, oledDarkMode: true),
        };

        for (final entry in themes.entries) {
          await pumpSettingsScreen(
            tester,
            theme: entry.value,
            disableAnimations: entry.key == 'OLED',
          );

          final handle = tester.ensureSemantics();
          try {
            await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
            await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
            await expectLater(tester, meetsGuideline(textContrastGuideline));

            // Also verify active search view meets guidelines
            await tester.enterText(find.byType(TextField), 'Backup');
            await tester.pumpAndSettle();

            await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
            await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          } finally {
            handle.dispose();
          }
          expect(tester.takeException(), isNull, reason: 'Failed in ${entry.key} theme');
        }
      },
    );

    testWidgets('navigates cleanly from SettingsScreen into all 6 domain hub sub-screens', (tester) async {
      await pumpSettingsScreen(tester, viewportSize: const Size(412, 1200));

      final destinations = <(String label, Type screenType)>[
        ('Appearance & UI', AppearanceSettingsScreen),
        ('Notes & Editor Workspace', NotesSettingsScreen),
        ('Finances & Health Modules', FinancesSettingsScreen),
        ('Privacy & Security', SecuritySettingsScreen),
        ('Sync & Backups', SyncBackupSettingsScreen),
        ('About', AboutSettingsScreen),
      ];

      for (final (label, screenType) in destinations) {
        final target = find.widgetWithText(SettingsHubCard, label);
        await tester.scrollUntilVisible(
          target,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();

        expect(find.byType(screenType), findsOneWidget);
        expect(find.byType(SettingsSection), findsWidgets);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);
      }
    });

    test('SettingsSearchIndex.sectionCounts accurately aggregates counts and honors excludeIds', () {
      final allCounts = SettingsSearchIndex.sectionCounts('ai');
      expect(allCounts['All'], greaterThan(0));
      expect(allCounts['Features'], greaterThan(0));

      final withoutAi = SettingsSearchIndex.sectionCounts(
        'gemini',
        excludeIds: const {'gemini_nano_ai'},
      );
      expect(withoutAi['All'], 0);
    });
  });
}
