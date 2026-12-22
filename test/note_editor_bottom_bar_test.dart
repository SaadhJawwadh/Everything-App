import 'package:note_taking_app/core/services/app_haptics.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/core/ui/expressive_floating_toolbar.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_editor_bottom_bar.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildHarness({
    required QuillController controller,
    bool showFormattingBar = false,
    bool isImageSelected = false,
    bool isSystemDefault = true,
    int color = 0,
    bool isKeyboardOpen = false,
    bool isAiActive = true,
    bool minimalEditorMode = false,
    ThemeData? theme,
    bool disableAnimations = false,
    double width = 390,
    VoidCallback? onToggleFormattingBar,
    void Function({required bool byWord})? onNudgeLeft,
    void Function({required bool byWord})? onNudgeRight,
    VoidCallback? onNudgeUp,
    VoidCallback? onNudgeDown,
    VoidCallback? onShowAiOptions,
    VoidCallback? onInsertTable,
    VoidCallback? onShowImageOptions,
    VoidCallback? onHideKeyboard,
    VoidCallback? onClearEmbedSelection,
  }) {
    final resolvedTheme = theme ?? AppTheme.createTheme(null, Brightness.light);
    return MaterialApp(
      theme: resolvedTheme,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 844),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: width,
              child: Builder(
                builder: (context) {
                  final activeTheme = Theme.of(context);
                  final noteScheme = isSystemDefault || color == 0
                      ? activeTheme.colorScheme
                      : AppTheme.cachedSeedScheme(
                          color,
                          activeTheme.brightness,
                        );
                  return NoteEditorBottomBar(
                    quillController: controller,
                    showFormattingBar: showFormattingBar,
                    isImageSelected: isImageSelected,
                    isSystemDefault: isSystemDefault,
                    color: color,
                    textColor: noteScheme.onSurface,
                    noteScheme: noteScheme,
                    isKeyboardOpen: isKeyboardOpen,
                    isAiActive: isAiActive,
                    minimalEditorMode: minimalEditorMode,
                    onToggleFormattingBar: onToggleFormattingBar ?? () {},
                    onNudgeLeft: onNudgeLeft ?? ({required byWord}) {},
                    onNudgeRight: onNudgeRight ?? ({required byWord}) {},
                    onNudgeUp: onNudgeUp ?? () {},
                    onNudgeDown: onNudgeDown ?? () {},
                    onShowAiOptions: onShowAiOptions ?? () {},
                    onInsertTable: onInsertTable ?? () {},
                    onShowImageOptions: onShowImageOptions ?? () {},
                    onHideKeyboard: onHideKeyboard ?? () {},
                    onClearEmbedSelection: onClearEmbedSelection,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('NoteEditorBottomBar AI button placement & gating', () {
    testWidgets(
      'places Gemini AI Assist at the trailing end when keyboard is closed and fires onShowAiOptions',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);
        int aiTaps = 0;

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            isKeyboardOpen: false,
            isAiActive: true,
            minimalEditorMode: false,
            onShowAiOptions: () => aiTaps++,
          ),
        );
        await tester.pumpAndSettle();

        final formatting = find.byTooltip('Formatting');
        final table = find.byTooltip('Insert Table');
        final checklist = find.byIcon(Icons.check_box_outlined);
        final image = find.byTooltip('Attach Image');
        final ai = find.byTooltip('Gemini AI Assist');

        expect(formatting, findsOneWidget);
        expect(table, findsOneWidget);
        expect(checklist, findsOneWidget);
        expect(image, findsOneWidget);
        expect(ai, findsOneWidget);
        expect(find.byTooltip('Hide Keyboard'), findsNothing);
        expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);

        // Verify strict left-to-right ordering with AI at the trailing end.
        final xFormatting = tester.getCenter(formatting).dx;
        final xTable = tester.getCenter(table).dx;
        final xChecklist = tester.getCenter(checklist).dx;
        final xImage = tester.getCenter(image).dx;
        final xAi = tester.getCenter(ai).dx;

        expect(xFormatting, lessThan(xTable));
        expect(xTable, lessThan(xChecklist));
        expect(xChecklist, lessThan(xImage));
        expect(xImage, lessThan(xAi));

        await tester.tap(ai);
        await tester.pumpAndSettle();
        expect(aiTaps, 1);
      },
    );

    testWidgets(
      'keeps Gemini AI Assist at the trailing end after Hide Keyboard when keyboard is open',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);
        int hideKeyboardTaps = 0;
        int aiTaps = 0;

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            isKeyboardOpen: true,
            isAiActive: true,
            minimalEditorMode: false,
            onHideKeyboard: () => hideKeyboardTaps++,
            onShowAiOptions: () => aiTaps++,
          ),
        );
        await tester.pumpAndSettle();

        final formatting = find.byTooltip('Formatting');
        final table = find.byTooltip('Insert Table');
        final checklist = find.byIcon(Icons.check_box_outlined);
        final image = find.byTooltip('Attach Image');
        final hideKeyboard = find.byTooltip('Hide Keyboard');
        final ai = find.byTooltip('Gemini AI Assist');

        expect(hideKeyboard, findsOneWidget);
        expect(ai, findsOneWidget);

        expect(
          tester.getCenter(formatting).dx,
          lessThan(tester.getCenter(table).dx),
        );
        expect(
          tester.getCenter(table).dx,
          lessThan(tester.getCenter(checklist).dx),
        );
        expect(
          tester.getCenter(checklist).dx,
          lessThan(tester.getCenter(image).dx),
        );
        expect(
          tester.getCenter(image).dx,
          lessThan(tester.getCenter(hideKeyboard).dx),
        );
        expect(
          tester.getCenter(hideKeyboard).dx,
          lessThan(tester.getCenter(ai).dx),
        );

        // Verify spacer + hairline divider exists between neutral tools and AI.
        final mainToolbar = find.byKey(
          const ValueKey('note_editor_main_toolbar'),
        );
        expect(
          find.descendant(
            of: mainToolbar,
            matching: find.byType(VerticalDivider),
          ),
          findsOneWidget,
        );

        await tester.tap(hideKeyboard);
        await tester.tap(ai);
        await tester.pumpAndSettle();
        expect(hideKeyboardTaps, 1);
        expect(aiTaps, 1);
      },
    );

    testWidgets('hides Gemini AI Assist when isAiActive is false', (
      tester,
    ) async {
      final controller = QuillController.basic();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildHarness(
          controller: controller,
          isAiActive: false,
          minimalEditorMode: false,
          isKeyboardOpen: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Gemini AI Assist'), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      expect(find.byTooltip('Insert Table'), findsOneWidget);
      expect(find.byTooltip('Hide Keyboard'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('note_editor_main_toolbar')),
          matching: find.byType(VerticalDivider),
        ),
        findsNothing,
      );
    });

    testWidgets(
      'hides Gemini AI Assist and Insert Table when minimalEditorMode is true',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            isAiActive: true,
            minimalEditorMode: true,
            isKeyboardOpen: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Gemini AI Assist'), findsNothing);
        expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
        expect(find.byTooltip('Insert Table'), findsNothing);
        expect(find.byTooltip('Formatting'), findsOneWidget);
        expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);
        expect(find.byTooltip('Attach Image'), findsOneWidget);
      },
    );
  });

  group('NoteEditorBottomBar M3 Expressive UX/UI polish', () {
    testWidgets(
      'enforces >=48x48dp touch targets across main bar and formatting steppers',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: true,
            isKeyboardOpen: true,
            isAiActive: true,
            minimalEditorMode: false,
          ),
        );
        await tester.pumpAndSettle();

        for (final finder in [
          find.byKey(const ValueKey('note_editor_formatting_toggle_button')),
          find.ancestor(
            of: find.byIcon(Icons.table_chart_outlined),
            matching: find.byType(IconButton),
          ),
          find.ancestor(
            of: find.byIcon(Icons.check_box_outlined),
            matching: find.byType(IconButton),
          ),
          find.ancestor(
            of: find.byIcon(Icons.image_outlined),
            matching: find.byType(IconButton),
          ),
          find.ancestor(
            of: find.byIcon(Icons.keyboard_hide_rounded),
            matching: find.byType(IconButton),
          ),
          find.byKey(const ValueKey('note_editor_ai_assist_button')),
          find.byTooltip('Nudge left (Double-tap / long-press for word)'),
          find.byTooltip('Nudge right (Double-tap / long-press for word)'),
          find.byTooltip('Expand selection line up'),
          find.byTooltip('Expand selection line down'),
        ]) {
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(48.0));
          expect(size.height, greaterThanOrEqualTo(48.0));
        }
      },
    );

    testWidgets(
      'displays active formatting indicator dot when collapsed and style is active',
      (tester) async {
        final controller = QuillController(
          document: Document()..insert(0, 'Hello world'),
          selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('active_formatting_indicator')),
          findsNothing,
        );

        // Apply Bold style while formatting sub-bar is collapsed.
        controller.formatSelection(Attribute.bold);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('active_formatting_indicator')),
          findsOneWidget,
        );

        // Expanding the formatting bar swaps icon to collapse chevron and hides the dot.
        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('active_formatting_indicator')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('formatting_collapse_icon')),
          findsOneWidget,
        );
        expect(find.byTooltip('Hide formatting'), findsOneWidget);
      },
    );

    testWidgets(
      'keeps trailing AI button unfaded when toolbar fits and scrolls safely on narrow viewports',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);

        // Standard 390dp phone width: all 6 buttons fit cleanly with zero edge fades.
        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            width: 390,
            isKeyboardOpen: true,
            isAiActive: true,
            minimalEditorMode: false,
          ),
        );
        await tester.pumpAndSettle();

        final mainToolbar = find.byKey(
          const ValueKey('note_editor_main_toolbar'),
        );
        final fadeOpacities = tester
            .widgetList<AnimatedOpacity>(
              find.descendant(
                of: mainToolbar,
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .toList();
        expect(fadeOpacities.length, 2);
        expect(fadeOpacities[0].opacity, 0.0);
        expect(fadeOpacities[1].opacity, 0.0);

        // Ultra-narrow 240dp viewport: scrolls without overflow and enables trailing fade.
        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            width: 240,
            isKeyboardOpen: true,
            isAiActive: true,
            minimalEditorMode: false,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final narrowFades = tester
            .widgetList<AnimatedOpacity>(
              find.descendant(
                of: mainToolbar,
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .toList();
        expect(narrowFades[0].opacity, 0.0);
        expect(narrowFades[1].opacity, 1.0);
      },
    );

    testWidgets(
      'lifts colored light note toolbars off surfaceContainerHigh canvas and respects OLED dark mode',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);
        final coralColor = AppTheme.noteColors[1].toARGB32();
        final coralLightScheme = AppTheme.cachedSeedScheme(
          coralColor,
          Brightness.light,
        );

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: true,
            isSystemDefault: false,
            color: coralColor,
            theme: AppTheme.createTheme(null, Brightness.light),
          ),
        );
        await tester.pumpAndSettle();

        final toolbars = tester
            .widgetList<ExpressiveFloatingToolbar>(
              find.byType(ExpressiveFloatingToolbar),
            )
            .toList();
        expect(toolbars.length, 2);
        // Colored note canvas is `surfaceContainerHigh`; both bars lift off it.
        expect(toolbars[0].backgroundColor, coralLightScheme.surfaceContainerLow);
        expect(
          toolbars[1].backgroundColor,
          coralLightScheme.surfaceContainerLowest,
        );
        expect(
          toolbars[0].backgroundColor,
          isNot(coralLightScheme.surfaceContainerHigh),
        );
        expect(
          toolbars[1].backgroundColor,
          isNot(coralLightScheme.surfaceContainerHigh),
        );

        // OLED pitch-black dark mode: zero elevation on toolbar Materials.
        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: true,
            isSystemDefault: true,
            color: 0,
            theme: AppTheme.createTheme(
              null,
              Brightness.dark,
              oledDarkMode: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mainToolbar = find.byKey(
          const ValueKey('note_editor_main_toolbar'),
        );
        final toolbarMaterial = tester.widget<Material>(
          find
              .descendant(of: mainToolbar, matching: find.byType(Material))
              .first,
        );
        expect(toolbarMaterial.elevation, 0.0);
      },
    );

    testWidgets(
      'respects reduced motion when toggling formatting bar and fires tactile haptics',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);
        final hapticCalls = <String>[];
        final prevHapticsEnabled = AppHaptics.isEnabled;
        AppHaptics.isEnabled = true;

        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              hapticCalls.add('${call.arguments}');
            }
            return null;
          },
        );
        addTearDown(() {
          AppHaptics.isEnabled = prevHapticsEnabled;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: false,
            isKeyboardOpen: true,
            isAiActive: true,
            disableAnimations: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Formatting'));
        await tester.tap(find.byTooltip('Insert Table'));
        await tester.tap(find.byTooltip('Attach Image'));
        await tester.tap(find.byTooltip('Hide Keyboard'));
        await tester.tap(find.byTooltip('Gemini AI Assist'));
        await tester.pumpAndSettle();

        expect(hapticCalls.length, 5);
        expect(hapticCalls.last, 'HapticFeedbackType.mediumImpact');

        // Expand formatting sub-tier under reduced motion without exceptions.
        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: true,
            disableAnimations: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('floating_formatting_bar')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders accessible image-selected bar with >=48dp Continue Typing action',
      (tester) async {
        final controller = QuillController.basic();
        addTearDown(controller.dispose);
        int clearCalls = 0;

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            isImageSelected: true,
            width: 300,
            onClearEmbedSelection: () => clearCalls++,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Image selected'), findsOneWidget);
        expect(find.byTooltip('Gemini AI Assist'), findsNothing);
        expect(tester.takeException(), isNull);
        final continueButton = find.ancestor(
          of: find.text('Continue Typing'),
          matching: find.byType(TextButton),
        );
        expect(continueButton, findsOneWidget);
        final size = tester.getSize(continueButton);
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));

        await tester.ensureVisible(continueButton);
        await tester.pumpAndSettle();
        await tester.tap(continueButton);
        await tester.pumpAndSettle();
        expect(clearCalls, 1);
      },
    );

    testWidgets(
      'harmonizes colored dark notes and highlights active Heading style with noteScheme',
      (tester) async {
        final controller = QuillController(
          document: Document()..insert(0, 'Heading line\n'),
          selection: const TextSelection.collapsed(offset: 0),
        );
        controller.formatSelection(Attribute.h1);
        addTearDown(controller.dispose);

        final emeraldColor = AppTheme.noteColors[7].toARGB32();
        final emeraldDarkScheme = AppTheme.cachedSeedScheme(
          emeraldColor,
          Brightness.dark,
        );

        await tester.pumpWidget(
          buildHarness(
            controller: controller,
            showFormattingBar: true,
            isSystemDefault: false,
            color: emeraldColor,
            isAiActive: true,
            theme: AppTheme.createTheme(null, Brightness.dark),
          ),
        );
        await tester.pumpAndSettle();

        final toolbars = tester
            .widgetList<ExpressiveFloatingToolbar>(
              find.byType(ExpressiveFloatingToolbar),
            )
            .toList();
        expect(toolbars.length, 2);
        expect(
          toolbars[0].backgroundColor,
          emeraldDarkScheme.surfaceContainerHighest,
        );
        expect(
          toolbars[1].backgroundColor,
          emeraldDarkScheme.surfaceContainerHighest,
        );

        // Active heading pill displays H1 with harmonized noteScheme tonal fill.
        expect(find.text('H1'), findsOneWidget);
        final aiButton = tester.widget<IconButton>(
          find.byKey(const ValueKey('note_editor_ai_assist_button')),
        );
        expect(
          aiButton.style?.backgroundColor?.resolve(<WidgetState>{}),
          emeraldDarkScheme.primaryContainer,
        );
        expect(
          aiButton.style?.foregroundColor?.resolve(<WidgetState>{}),
          emeraldDarkScheme.onPrimaryContainer,
        );
      },
    );
  });
}
