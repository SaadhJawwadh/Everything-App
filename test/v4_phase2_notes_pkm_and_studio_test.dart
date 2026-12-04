import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_card.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/notes/services/note_wiki_link_helper.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/story_cards/story_cards.dart';
import 'package:note_taking_app/utils/quill_cursor_helper.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 2 - Notes PKM, Rich Editor & Story Card Studio Tests', () {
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

    test('Persisted folder create, rename, and delete migrate notes cleanly', () async {
      await repo.createFolder('Projects');
      expect(await repo.getAllFolders(), contains('Projects'));

      final now = DateTime.now();
      await repo.createNote(Note(
        id: 'n_folder_1',
        title: 'Launch Roadmap',
        content: '[{"insert":"Steps\\n"}]',
        dateCreated: now,
        dateModified: now,
        color: 0,
        isPinned: false,
        category: 'Projects',
      ));

      await repo.renameFolder('Projects', 'Work');
      expect(await repo.getAllFolders(), contains('Work'));
      expect(await repo.getAllFolders(), isNot(contains('Projects')));
      final renamedNote = await repo.readNote('n_folder_1');
      expect(renamedNote?.category, 'Work');

      await repo.deleteFolder('Work');
      expect(await repo.getAllFolders(), isNot(contains('Work')));
      final fallbackNote = await repo.readNote('n_folder_1');
      expect(fallbackNote?.category, 'Notes');
    });

    test('SQL checklistsOnly filters at DB query level and Trash sorts by deletedAt DESC', () async {
      final base = DateTime(2026, 1, 1);
      for (int i = 0; i < 25; i++) {
        await repo.createNote(Note(
          id: 'plain_$i',
          title: 'Plain $i',
          content: '[{"insert":"Just plain text $i\\n"}]',
          dateCreated: base.add(Duration(minutes: i)),
          dateModified: base.add(Duration(minutes: i)),
          color: 0,
          isPinned: false,
          category: 'Notes',
        ));
      }
      await repo.createNote(Note(
        id: 'cl_quill',
        title: 'Groceries',
        content: '[{"insert":"Milk"},{"insert":"\\n","attributes":{"list":"unchecked"}}]',
        dateCreated: base.subtract(const Duration(days: 1)),
        dateModified: base.subtract(const Duration(days: 1)),
        color: 0,
        isPinned: false,
        category: 'Notes',
      ));
      await repo.createNote(Note(
        id: 'cl_md',
        title: 'Markdown Tasks',
        content: '- [ ] Call bank\n- [x] File receipts\n',
        dateCreated: base.subtract(const Duration(days: 2)),
        dateModified: base.subtract(const Duration(days: 2)),
        color: 0,
        isPinned: false,
        category: 'Notes',
      ));

      final checklistNotes = await repo.readAllNotes(
        limit: 10,
        offset: 0,
        checklistsOnly: true,
      );
      expect(checklistNotes.map((n) => n.id), containsAll(['cl_quill', 'cl_md']));

      await repo.createNote(Note(
        id: 'trash_old',
        title: 'Old Trash',
        content: '[{"insert":"old\\n"}]',
        dateCreated: base,
        dateModified: base.add(const Duration(hours: 5)),
        deletedAt: base.add(const Duration(days: 1)),
        color: 0,
        isPinned: false,
      ));
      await repo.createNote(Note(
        id: 'trash_new',
        title: 'New Trash',
        content: '[{"insert":"new\\n"}]',
        dateCreated: base,
        dateModified: base,
        deletedAt: base.add(const Duration(days: 3)),
        color: 0,
        isPinned: false,
      ));
      final trashed = await repo.readAllNotes(isTrashed: true);
      expect(trashed.first.id, 'trash_new');
    });

    test('NoteVersionHistory prunes to latest 10 & skips duplicate snapshots; SavedNoteTemplate CRUD works', () async {
      final now = DateTime.now();
      for (int i = 1; i <= 12; i++) {
        await repo.saveNoteVersion(
          Note(
            id: 'ver_note',
            title: 'Draft $i',
            content: '[{"insert":"Revision $i\\n"}]',
            dateCreated: now,
            dateModified: now,
            color: 0,
            isPinned: false,
          ),
        );
        // Duplicate unchanged save must not create an extra snapshot
        await repo.saveNoteVersion(
          Note(
            id: 'ver_note',
            title: 'Draft $i',
            content: '[{"insert":"Revision $i\\n"}]',
            dateCreated: now,
            dateModified: now,
            color: 0,
            isPinned: false,
          ),
        );
      }

      final versions = await repo.getNoteVersions('ver_note');
      expect(versions.length, 10);
      expect(versions.first.title, 'Draft 12');

      await repo.saveTemplate(SavedNoteTemplate(
        id: 'tpl_1',
        name: 'Meeting Notes',
        content: '[{"insert":"Agenda\\n"}]',
        createdAt: now,
      ));
      final templates = await repo.getTemplates();
      expect(templates.length, 1);
      expect(templates.first.name, 'Meeting Notes');
      await repo.deleteTemplate('tpl_1');
      expect(await repo.getTemplates(), isEmpty);
    });

    test('NoteWikiLinkHelper extracts wiki-links and resolves bidirectional backlinks', () {
      final now = DateTime.now();
      final projectNote = Note(
        id: 'n_proj',
        title: 'Architecture Spec',
        content: '[{"insert":"See [[Design Tokens]] and [[Release Plan]].\\n"}]',
        dateCreated: now,
        dateModified: now,
        color: 0,
        isPinned: false,
      );
      final tokensNote = Note(
        id: 'n_tokens',
        title: 'Design Tokens',
        content: '[{"insert":"Referenced by [[Architecture Spec]].\\n"}]',
        dateCreated: now,
        dateModified: now,
        color: 0,
        isPinned: false,
      );
      final trashedNote = Note(
        id: 'n_trash',
        title: 'Trashed',
        content: '[{"insert":"[[Design Tokens]]\\n"}]',
        dateCreated: now,
        dateModified: now,
        deletedAt: now,
        color: 0,
        isPinned: false,
      );

      final links = NoteWikiLinkHelper.extractWikiLinkTitles(
        'See [[Design Tokens]], [[design tokens]], and [[Release Plan]].',
      );
      expect(links, ['Design Tokens', 'Release Plan']);

      final backlinks = NoteWikiLinkHelper.findBacklinks(
        tokensNote,
        [projectNote, tokensNote, trashedNote],
      );
      expect(backlinks.map((n) => n.id), ['n_proj']);
    });

    test('QuillCursorHelper nudges cleanly across multi-codepoint emoji clusters without splitting surrogates', () {
      final doc = Document()..insert(0, 'A👋🏽B');
      final controller = QuillController(
        document: doc,
        selection: const TextSelection.collapsed(offset: 1),
      );
      final focus = FocusNode();

      QuillCursorHelper.nudgeRight(controller: controller, focusNode: focus);
      // '👋🏽' is 4 UTF-16 code units, so cursor jumps from offset 1 -> 5 without landing inside surrogate pair
      expect(controller.selection.extentOffset, 5);

      QuillCursorHelper.nudgeLeft(controller: controller, focusNode: focus);
      expect(controller.selection.extentOffset, 1);

      controller.dispose();
      focus.dispose();
    });

    test('SettingsProvider.fetchLinkPreviews defaults to false for offline privacy', () async {
      final settings = SettingsProvider();
      await settings.loadSettings();
      expect(settings.fetchLinkPreviews, isFalse);
      await settings.setFetchLinkPreviews(true);
      expect(settings.fetchLinkPreviews, isTrue);
    });

    test('StoryCardConfig Reader pagination scales word limits by aspect ratio', () {
      final longText = List.generate(95, (i) => 'word$i').join(' ');
      final squareConfig = StoryCardConfig(
        title: 'Square',
        text: longText,
        date: DateTime(2026, 1, 1),
        aspectRatio: StoryCardAspectRatio.square,
        layoutMode: StoryCardLayoutMode.article,
      );
      final storyConfig = squareConfig.copyWith(aspectRatio: StoryCardAspectRatio.story);

      expect(squareConfig.slides.length, greaterThan(1));
      expect(storyConfig.slides.length, 1);
    });

    testWidgets('NoteCard fires inline checklist toggle and NoteProvider persists it', (tester) async {
      final note = Note(
        id: 'card_cl_1',
        title: 'Checklist Card',
        content: '[{"insert":"Buy coffee"},{"insert":"\\n","attributes":{"list":"unchecked"}}]',
        dateCreated: DateTime.now(),
        dateModified: DateTime.now(),
        color: 0,
        isPinned: false,
      );
      await tester.runAsync(() => repo.createNote(note));

      late NoteProvider noteProvider;
      await tester.runAsync(() async {
        noteProvider = NoteProvider();
        await Future.delayed(const Duration(milliseconds: 50));
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<NoteProvider>.value(
          value: noteProvider,
          child: MaterialApp(
            home: Scaffold(
              body: NoteCard(
                note: note,
                onTap: () {},
                onChecklistTap: (lineIdx, text) {
                  noteProvider.toggleChecklistItem(note, lineIdx, text);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(find.text('Buy coffee'));
        await Future.delayed(const Duration(milliseconds: 80));
      });

      final updated = await tester.runAsync(() => repo.readNote('card_cl_1'));
      expect(updated?.content, contains('"list":"checked"'));
      noteProvider.dispose();
    });
  });
}
