import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_editor_bottom_bar.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_slash_command_overlay.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.createTheme(null, Brightness.light),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)),
    );
  }

  testWidgets('hides mic button and /voice slash command when voice module is off',
      (tester) async {
    final controller = QuillController.basic();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NoteSlashCommandOverlay(
              query: 'voice',
              isAiActive: false,
              isVoiceInputActive: false,
              onCommandSelected: (_) {},
            ),
            NoteEditorBottomBar(
              quillController: controller,
              showFormattingBar: false,
              isImageSelected: false,
              isSystemDefault: true,
              color: 0,
              textColor: Colors.black,
              noteScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              isKeyboardOpen: false,
              isAiActive: false,
              isVoiceInputActive: false,
              minimalEditorMode: false,
              onToggleFormattingBar: () {},
              onNudgeLeft: ({required byWord}) {},
              onNudgeRight: ({required byWord}) {},
              onNudgeUp: () {},
              onNudgeDown: () {},
              onShowAiOptions: () {},
              onToggleVoiceDictation: () {},
              onInsertTable: () {},
              onShowImageOptions: () {},
              onHideKeyboard: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('note_editor_voice_button')), findsNothing);
    expect(find.text('Voice Dictation'), findsNothing);
  });

  testWidgets('shows mic button and /voice slash command when voice module is active',
      (tester) async {
    final controller = QuillController.basic();
    addTearDown(controller.dispose);
    var micTapped = false;
    String? selectedCommand;

    await tester.pumpWidget(
      wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NoteSlashCommandOverlay(
              query: 'voice',
              isAiActive: false,
              isVoiceInputActive: true,
              onCommandSelected: (cmd) => selectedCommand = cmd,
            ),
            NoteEditorBottomBar(
              quillController: controller,
              showFormattingBar: false,
              isImageSelected: false,
              isSystemDefault: true,
              color: 0,
              textColor: Colors.black,
              noteScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              isKeyboardOpen: false,
              isAiActive: false,
              isVoiceInputActive: true,
              minimalEditorMode: false,
              onToggleFormattingBar: () {},
              onNudgeLeft: ({required byWord}) {},
              onNudgeRight: ({required byWord}) {},
              onNudgeUp: () {},
              onNudgeDown: () {},
              onShowAiOptions: () {},
              onToggleVoiceDictation: () => micTapped = true,
              onInsertTable: () {},
              onShowImageOptions: () {},
              onHideKeyboard: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('note_editor_voice_button')), findsOneWidget);
    expect(find.text('Voice Dictation'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('note_editor_voice_button')));
    await tester.tap(find.text('Voice Dictation'));
    expect(micTapped, isTrue);
    expect(selectedCommand, 'voice');
  });
}
