import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/notes/presentation/screens/note_editor_screen.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/sync/data/p2p_pairing_model.dart';
import 'package:note_taking_app/features/sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/widgets/home/note_view_builder.dart';
import 'package:note_taking_app/widgets/home/notes_tab_body.dart';

class _TestNoteProvider extends ChangeNotifier implements NoteProvider {
  List<Note> _notes;

  _TestNoteProvider(this._notes);

  @override
  bool get isLoading => false;

  @override
  bool get isSelectionMode => false;

  @override
  List<Note> get filteredNotes => _notes;

  @override
  List<Note> get notes => _notes;

  @override
  String get searchQuery => '';

  @override
  String? get selectedFolder => 'Notes';

  @override
  List<String> get folders => const ['Notes'];

  @override
  Map<String, int> get folderCounts => {'Notes': _notes.length};

  @override
  bool get filterChecklistsOnly => false;

  @override
  int get checklistNotesCount => 0;

  @override
  List<String> get allTags => const ['All'];

  @override
  Set<String> get selectedTags => const {};

  @override
  bool isTagSelected(String tag) => tag == 'All';

  @override
  Map<String, int> get tagCounts => const {};

  @override
  Set<String> get selectedNoteIds => const {};

  @override
  Map<String, int> get tagColors => const {};

  @override
  String get sortMode => 'modified';

  void updateOrder(List<Note> nextNotes) {
    _notes = nextNotes;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestP2pSyncProvider extends ChangeNotifier implements P2pSyncProvider {
  @override
  List<PairedDevice> get pairedDevices => const [];

  @override
  SyncStatus get status => SyncStatus.idle;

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
              body: AnimationLimiter(
                child: CustomScrollView(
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
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final initialLeftTop = tester.getRect(find.text('Tall Note One')).top;
      final initialRightTop = tester.getRect(find.text('Short Note Two')).top;
      expect(initialRightTop, closeTo(initialLeftTop, 0.5));

      // Simulate editing n3 so it jumps to index 0 (top-left) and shifts n1 to top-right
      noteProvider.updateOrder([n3, n1, n2, n4]);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final reorderedLeftTop = tester.getRect(find.text('Edited Note Three')).top;
      final reorderedRightTop = tester.getRect(find.text('Tall Note One')).top;
      expect(reorderedRightTop, closeTo(reorderedLeftTop, 0.5));
    },
  );

  testWidgets(
    'SliverMasonryGrid never leaves an empty right column when index 0 and index 2 stay put while index 1 changes',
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

      // Exact layout trigger from screenshot:
      // Index 0 is tall (col 0), index 1 is shorter (col 1, y=0), so index 2 lands
      // in col 1 below index 1 (y > 0). Replacing index 1 while keeping index 0 & 2
      // previously poisoned RenderSliverMasonryGrid's col-1 scrollOffset and left a
      // large blank void to the right of index 0.
      final n0 = buildNote(
        'n0',
        'Everything App Next up',
        'Line one of a tall top-left card.\nLine two.\nLine three.\nLine four.\nLine five.\nLine six.',
      );
      final n1 = buildNote('n1', 'Old Top Right', 'Short.');
      final n2 = buildNote(
        'n2',
        'Right Column Lower Card',
        'For some manipulation is a trait they are born with and now it makes sense why people notice.',
      );
      final n3 = buildNote('n3', 'Shopping List', 'Short bottom card.');
      final nReplacement = buildNote('n_rep', 'Replaced Card', 'Updated note placed at index 1.');

      final noteProvider = _TestNoteProvider([n0, n1, n2, n3]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: AnimationLimiter(
                child: CustomScrollView(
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
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // Confirm n2 was initially laid out in column 1 below n1
      final initialN0Rect = tester.getRect(find.text('Everything App Next up'));
      final initialN2Rect = tester.getRect(find.text('Right Column Lower Card'));
      expect(initialN2Rect.left, greaterThan(initialN0Rect.left));
      expect(initialN2Rect.top, greaterThan(initialN0Rect.top + 40));

      // Keep n0 at index 0 and n2 at index 2, replace index 1 with a new card
      noteProvider.updateOrder([n0, nReplacement, n2, n3]);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final afterN0Rect = tester.getRect(find.text('Everything App Next up'));
      final afterRepRect = tester.getRect(find.text('Replaced Card'));
      // Index 1 must occupy the top of column 1 aligned flush with index 0 (no blank void!)
      expect(afterRepRect.left, greaterThan(afterN0Rect.left));
      expect(afterRepRect.top, closeTo(afterN0Rect.top, 0.5));
    },
  );

  testWidgets(
    'SliverMasonryGrid preserves live render object on pure pagination append',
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

      final n1 = buildNote('p1', 'Page 1A', 'Body 1A');
      final n2 = buildNote('p2', 'Page 1B', 'Body 1B');
      final n3 = buildNote('p3', 'Page 2A', 'Body 2A');
      final n4 = buildNote('p4', 'Page 2B', 'Body 2B');
      final noteProvider = _TestNoteProvider([n1, n2]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: AnimationLimiter(
                child: CustomScrollView(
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
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final beforeRenderObject = tester.renderObject(find.byType(SliverMasonryGrid));

      // Pure pagination append keeps existing prefix untouched
      noteProvider.updateOrder([n1, n2, n3, n4]);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final afterRenderObject = tester.renderObject(find.byType(SliverMasonryGrid));
      expect(identical(beforeRenderObject, afterRenderObject), isTrue);
      expect(find.text('Page 2A'), findsOneWidget);
      expect(find.text('Page 2B'), findsOneWidget);
    },
  );

  testWidgets(
    'NoteViewBuilder adapts checklist preview density between grid (3 items) and list (4 items)',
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

      final now = DateTime(2026, 12, 22, 12, 0);
      final checklistNote = Note(
        id: 'cl_mode_1',
        title: 'Sprint Checklist',
        content: jsonEncode([
          {'insert': 'Task 1\n', 'attributes': {'list': 'unchecked'}},
          {'insert': 'Task 2\n', 'attributes': {'list': 'unchecked'}},
          {'insert': 'Task 3\n', 'attributes': {'list': 'unchecked'}},
          {'insert': 'Task 4\n', 'attributes': {'list': 'unchecked'}},
          {'insert': 'Task 5\n', 'attributes': {'list': 'unchecked'}},
        ]),
        dateCreated: now,
        dateModified: now,
      );
      final noteProvider = _TestNoteProvider([checklistNote]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: AnimationLimiter(
                child: CustomScrollView(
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
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // Grid mode shows 3 items + "+2 more items"
      expect(find.text('Task 3'), findsOneWidget);
      expect(find.text('Task 4'), findsNothing);
      expect(find.text('+2 more items'), findsOneWidget);

      // Switch to list mode -> shows 4 items + "+1 more items"
      await settings.setNoteViewMode(NoteViewMode.list);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Task 4'), findsOneWidget);
      expect(find.text('Task 5'), findsNothing);
      expect(find.text('+1 more items'), findsOneWidget);
    },
  );

  testWidgets(
    'NotesTabBody configures M3 RefreshIndicator with pinned top-bar edgeOffset',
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

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      final noteProvider = _TestNoteProvider([
        buildNote('r1', 'Refreshable Note', 'Body text'),
      ]);
      final syncProvider = _TestP2pSyncProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NoteProvider>.value(value: noteProvider),
            ChangeNotifierProvider<P2pSyncProvider>.value(value: syncProvider),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(412, 915),
                padding: EdgeInsets.only(top: 24),
              ),
              child: Scaffold(
                body: NotesTabBody(
                  scrollController: scrollController,
                  onClearSelection: () {},
                  onBulkArchive: () {},
                  onBulkDelete: () {},
                  onBulkTag: () {},
                  onBulkMoveToFolder: () {},
                  onCycleViewMode: () {},
                  onRefresh: ({bool scrollOnModified = false}) async {},
                  onTagLongPress: (_) {},
                  onNoteTap: (_, openContainer) => openContainer(),
                  onNoteLongPress: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final refreshIndicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
      expect(refreshIndicator.edgeOffset, closeTo(24.0 + 72.0, 0.01));
    },
  );

  test('NoteEditorScreen refreshOnPop defaults to true and can be deferred', () {
    const defaultEditor = NoteEditorScreen();
    const deferredEditor = NoteEditorScreen(refreshOnPop: false);
    expect(defaultEditor.refreshOnPop, isTrue);
    expect(deferredEditor.refreshOnPop, isFalse);
  });
}


