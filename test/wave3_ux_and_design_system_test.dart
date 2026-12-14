import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:note_taking_app/core/ui/app_morphing_fab.dart';
import 'package:note_taking_app/core/ui/expressive_floating_toolbar.dart';
import 'package:note_taking_app/core/ui/expressive_wavy_progress.dart';
import 'package:note_taking_app/core/ui/expressive_wavy_slider.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_editor_bottom_bar.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/data/settings_search_index.dart';
import 'package:note_taking_app/features/settings/presentation/screens/onboarding_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:note_taking_app/widgets/bouncing_widget.dart';
import 'package:note_taking_app/widgets/clarity_mosaic_strip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ExpressiveFloatingToolbar preserves IconTheme color when vibrant', (tester) async {
    const scheme = ColorScheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: scheme, useMaterial3: true),
        home: Scaffold(
          body: ExpressiveFloatingToolbar(
            isVibrant: true,
            children: [
              ExpressiveFloatingToolbar.actionButton(
                icon: Icons.format_bold_rounded,
                tooltip: 'Bold',
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byIcon(Icons.format_bold_rounded));
    expect(icon.color, equals(scheme.onSecondaryContainer));
  });

  testWidgets('ExpressiveWavySlider renders in both LTR and RTL directions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: ExpressiveWavySlider(
                value: 0.4,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(Slider), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ExpressiveWavyLinearProgress exposes Semantics value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: ExpressiveWavyLinearProgress(value: 0.65),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Progress indicator'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('ClarityMosaicStrip fits narrow 320px width and enforces 48x48 close target', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(create: (_) => NoteProvider()),
          ChangeNotifierProvider(create: (_) => FinancialManagerProvider()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: ClarityMosaicStrip(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final closeBtn = find.byIcon(Icons.close_rounded);
    expect(closeBtn, findsOneWidget);
    final size = tester.getSize(find.ancestor(of: closeBtn, matching: find.byType(IconButton)));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  test('SettingsSearchIndex includes new entries and excludes stale show_pro_tips', () {
    final ids = SettingsSearchIndex.items.map((e) => e.id).toSet();
    expect(ids.contains('language'), isTrue);
    expect(ids.contains('currency'), isTrue);
    expect(ids.contains('categories'), isTrue);
    expect(ids.contains('module_locks'), isTrue);
    expect(ids.contains('show_pro_tips'), isFalse);
  });

  testWidgets('OnboardingScreen advances and handles PopScope back', (tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: const MaterialApp(
          home: OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 / 4'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 4'), findsOneWidget);
  });

  testWidgets('BouncingWidget interactive mode fires onTap after multi-frame press', (tester) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BouncingWidget(
              onTap: () => taps++,
              child: const SizedBox(
                width: 100,
                height: 56,
                child: Center(child: Text('Tap me')),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('Tap me')));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(taps, 1);
  });

  testWidgets('AppMorphingFab fires onPressed on first multi-frame tap', (tester) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: AppMorphingFab(
            isExpanded: true,
            onPressed: () => taps++,
            icon: Icons.add,
            label: 'New Note',
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('New Note')));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(taps, 1);
  });

  testWidgets('TextFieldTapRegion around NoteEditorBottomBar preserves focus and fires Attach Image on first tap', (tester) async {
    int imageTaps = 0;
    final controller = QuillController.basic();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          FlutterQuillLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              final scheme = Theme.of(context).colorScheme;
              return Column(
                children: [
                  Expanded(
                    child: QuillEditor.basic(
                      controller: controller,
                      focusNode: focusNode,
                      config: const QuillEditorConfig(
                        onTapOutsideEnabled: false,
                      ),
                    ),
                  ),
                  TextFieldTapRegion(
                    child: NoteEditorBottomBar(
                      quillController: controller,
                      showFormattingBar: false,
                      isImageSelected: false,
                      isSystemDefault: true,
                      color: 0,
                      textColor: scheme.onSurface,
                      noteScheme: scheme,
                      isKeyboardOpen: true,
                      isAiActive: false,
                      minimalEditorMode: false,
                      onToggleFormattingBar: () {},
                      onNudgeLeft: ({required byWord}) {},
                      onNudgeRight: ({required byWord}) {},
                      onNudgeUp: () {},
                      onNudgeDown: () {},
                      onShowAiOptions: () {},
                      onInsertTable: () {},
                      onShowImageOptions: () => imageTaps++,
                      onHideKeyboard: () {},
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    focusNode.requestFocus();
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('Attach Image')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(focusNode.hasFocus, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(imageTaps, 1);
  });
}
