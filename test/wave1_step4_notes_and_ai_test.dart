import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/notes/services/note_migration_service.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/story_cards/story_cards.dart';
import 'package:note_taking_app/services/gemini_nano_service.dart';
import 'package:note_taking_app/services/hybrid_local_ai_service.dart';
import 'package:note_taking_app/utils/quill_checklist_helper.dart';
import 'package:note_taking_app/utils/rich_text_utils.dart';
import 'package:note_taking_app/widgets/home/note_view_builder.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Wave 1 Step 4 - Notes, Editor, AI & StoryCard Regression Tests', () {
    late Database db;
    late NoteRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);
      repo = NoteRepository();
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('NoteProvider invalidates folder cache, searches searchText, and paginates by length offset', () async {
      final now = DateTime.now();
      // 21 notes so pageSize (20) triggers loadMoreNotes, including a Quill JSON note matching via searchText
      for (int i = 0; i < 21; i++) {
        await repo.createNote(Note(
          id: 'p_note_$i',
          title: 'Item $i',
          content: i == 0
              ? '[{"insert":"Plain header\\n"},{"insert":"HiddenDeltaKeyword\\n"}]'
              : 'Body $i',
          searchText: i == 0 ? 'Plain header HiddenDeltaKeyword' : 'Body $i',
          dateCreated: now.subtract(Duration(minutes: i)),
          dateModified: now.subtract(Duration(minutes: i)),
          category: 'Notes',
        ));
      }

      final provider = NoteProvider();
      await provider.refreshNotes();
      expect(provider.filteredNotes.length, 20);

      // Search should inspect searchText even when content starts with '['
      provider.setSearchQuery('HiddenDeltaKeyword');
      expect(provider.filteredNotes.map((n) => n.id), contains('p_note_0'));
      provider.setSearchQuery('');

      // Deleting one loaded item must NOT cause pagination offset to skip index 19/20
      await repo.softDeleteNote('p_note_5');
      await provider.refreshNotes(preserveLoadedCount: false);
      expect(provider.filteredNotes.length, 20);

      // Empty folder cache must invalidate synchronously when creating a folder
      await provider.createFolder('Reading');
      expect(provider.folders, contains('Reading'));
    });

    test('NoteMigrationService.undoImport chunks >999 IDs safely without SQLite variable overflow', () async {
      final now = DateTime.now();
      final ids = <String>[];
      await db.transaction((txn) async {
        for (int i = 0; i < 1050; i++) {
          final id = 'imp_$i';
          ids.add(id);
          await txn.insert('notes', Note(
            id: id,
            title: 'Keep $i',
            content: 'Imported body $i',
            dateCreated: now,
            dateModified: now,
          ).toMap());
        }
      });

      final count = await NoteMigrationService.undoImport(ids);
      expect(count, 1050);

      final remainingActive = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM notes WHERE deletedAt IS NULL',
      );
      expect(remainingActive.first['cnt'], 0);
    });

    test('RichTextUtils & QuillChecklistHelper preserve checklists and block attributes', () {
      // Case-insensitive checklists without unsafe substring panics
      final plain = RichTextUtils.contentToPlainText(
        '* [X] Completed task\n- [ ] Pending task\n* [ ] Short',
        maxLines: 5,
      );
      expect(plain, contains('☐ Pending task'));
      expect(plain, contains('☐ Short'));
      expect(plain, isNot(contains('Completed task')));

      // Sanitize Delta preserves block align/header while keeping newline clean
      final dirty = Delta()
        ..insert('Title\n', {'header': 1, 'bold': true});
      final cleanJson = RichTextUtils.deltaToJson(dirty);
      expect(cleanJson, contains('"header":1'));

      // Restoring an unchecked item onto an existing checklist keeps both lines formatted as checklists
      final doc = Document.fromDelta(Delta()..insert('Buy milk')..insert('\n', {'list': 'unchecked'}));
      final controller = QuillController(
        document: doc,
        selection: const TextSelection.collapsed(offset: 0),
      );
      addTearDown(controller.dispose);

      QuillChecklistHelper.restoreUncheckedItem(controller, 'Pay rent');
      final items = QuillChecklistHelper.extractChecklistData(controller.document);
      expect(items.length, 2);
      expect(items.map((e) => e.text), containsAll(['Buy milk', 'Pay rent']));
    });

    test('GeminiNanoService & HybridLocalAiService handle proofread/improve and empty existingTags', () async {
      const channel = MethodChannel('gemini_nano_android');
      String nextReply = 'Budget, Planning';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isAvailable') return true;
        if (call.method == 'generateText') return <String>[nextReply];
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final nano = GeminiNanoService();
      final tags = await nano.suggestTags('Weekly budget and sprint planning', const []);
      expect(tags, containsAll(['Budget', 'Planning']));

      nextReply = 'This sentence is corrected.';
      expect(await nano.refineText('teh sentence', 'proofread'), 'This sentence is corrected.');
      expect(await nano.refineText('teh sentence', 'improve'), 'This sentence is corrected.');

      // Offline fallback path in HybridLocalAiService also supports proofread/improve
      final hybrid = HybridLocalAiService();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => call.method == 'isAvailable' ? false : null);
      final polished = await hybrid.refineText('teh test', 'proofread');
      expect(polished, contains('the test'));
    });

    test('StoryCardConfig cleans markdown links/checklists before wordLimit truncation', () {
      final config = StoryCardConfig(
        title: 'Tasks',
        text: '- [ ] Read [Design Systems Guide](https://example.com) and **ship** now',
        date: DateTime(2026, 10, 1),
        wordLimit: StoryCardWordLimit.w25,
      );

      expect(config.resolvedText, contains('☐ Read Design Systems Guide and ship now'));
      expect(config.resolvedText, isNot(contains('https://example.com')));
      expect(config.resolvedText, isNot(contains('**')));
    });

    testWidgets('NoteViewBuilder preserves grid reorder AND avoids re-wrapping settled items after pagination', (tester) async {
      SharedPreferences.setMockInitialValues({'note_view_mode': 'grid'});
      final now = DateTime.now();
      late NoteProvider noteProvider;
      late SettingsProvider settingsProvider;

      await tester.runAsync(() async {
        for (int i = 0; i < 25; i++) {
          await repo.createNote(Note(
            id: 'grid_$i',
            title: 'Card $i',
            content: 'Body $i',
            dateCreated: now.subtract(Duration(minutes: i)),
            dateModified: now.subtract(Duration(minutes: i)),
          ));
        }

        noteProvider = NoteProvider();
        await noteProvider.refreshNotes();
        settingsProvider = SettingsProvider();
        await settingsProvider.loadSettings();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: noteProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Initially rendered items use AnimationConfiguration.staggeredGrid
      expect(find.byType(AnimationConfiguration), findsWidgets);

      // Load page 2 -> existing cards transition into settled KeyedSubtrees without re-running stagger
      await tester.runAsync(() async {
        await noteProvider.loadMoreNotes();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(noteProvider.filteredNotes.length, 25);
      // Settled KeyedSubtree for card 0 should no longer be wrapped in AnimationConfiguration
      expect(
        find.ancestor(
          of: find.text('Card 0'),
          matching: find.byType(AnimationConfiguration),
        ),
        findsNothing,
      );
    });
  });
}
