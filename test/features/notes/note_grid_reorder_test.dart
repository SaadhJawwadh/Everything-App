import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/notes/presentation/screens/note_editor_screen.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/widgets/home/note_view_builder.dart';

class _TestNoteProvider extends ChangeNotifier implements NoteProvider {
  List<Note> _notes;

  _TestNoteProvider(this._notes);

  @override
  bool get isLoading => false;

  @override
  List<Note> get filteredNotes => _notes;

  @override
  String get searchQuery => '';

  @override
  String? get selectedFolder => null;

  @override
  bool get filterChecklistsOnly => false;

  @override
  Set<String> get selectedTags => const {};

  @override
  Set<String> get selectedNoteIds => const {};

  @override
  Map<String, int> get tagColors => const {};

  void updateOrder(List<Note> nextNotes) {
    _notes = nextNotes;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Note buildNote(String id, String title, String body) {
    final now = DateTime(2026, 11, 29, 12, 0);
    return Note(
      id: id,
      title: title,
      content: jsonEncode([
        {'insert': '$body\n'},
      ]),
      previewText: body,
      dateCreated: now,
      dateModified: now,
    );
  }

  testWidgets(
    'SliverMasonryGrid resets column offsets cleanly when edited note reorders to top',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.loadSettings();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final n1 = buildNote(
        'n1',
        'Tall Note One',
        'First line of a longer note that spans multiple lines in the card preview.',
      );
      final n2 = buildNote('n2', 'Short Note Two', 'Quick note.');
      final n3 = buildNote(
        'n3',
        'Edited Note Three',
        'Updated content with enough words to create a different card height.',
      );
      final n4 = buildNote('n4', 'Note Four', 'Another note body.');

      final noteProvider = _TestNoteProvider([n1, n2, n3, n4]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  NoteViewBuilder(
                    onRefresh: ({bool scrollOnModified = false}) async {},
                    onNoteTap: (_, openContainer) => openContainer(),
                    onNoteLongPress: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialLeftTop = tester.getRect(find.text('Tall Note One')).top;
      final initialRightTop = tester.getRect(find.text('Short Note Two')).top;
      expect(initialRightTop, closeTo(initialLeftTop, 0.5));

      // Simulate editing n3 so it jumps to index 0 (top-left) and shifts n1 to top-right
      noteProvider.updateOrder([n3, n1, n2, n4]);
      await tester.pumpAndSettle();

      final reorderedLeftTop = tester.getRect(find.text('Edited Note Three')).top;
      final reorderedRightTop = tester.getRect(find.text('Tall Note One')).top;
      expect(reorderedRightTop, closeTo(reorderedLeftTop, 0.5));
    },
  );

  test('NoteEditorScreen refreshOnPop defaults to true and can be deferred', () {
    const defaultEditor = NoteEditorScreen();
    const deferredEditor = NoteEditorScreen(refreshOnPop: false);
    expect(defaultEditor.refreshOnPop, isTrue);
    expect(deferredEditor.refreshOnPop, isFalse);
  });
}
