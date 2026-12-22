import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import 'package:note_taking_app/features/notes/presentation/widgets/note_card.dart';

class MockNoteProvider extends ChangeNotifier implements NoteProvider {
  @override
  String searchQuery = '';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildTestCard(
    Note note, {
    void Function(int, String)? onChecklistTap,
    bool isListView = false,
    bool isSelected = false,
    Map<String, int>? tagColors,
    ThemeData? theme,
    double? width,
    double textScale = 1.0,
    bool disableAnimations = false,
  }) {
    Widget card = NoteCard(
      note: note,
      onTap: () {},
      onChecklistTap: onChecklistTap,
      isListView: isListView,
      isSelected: isSelected,
      tagColors: tagColors,
    );
    if (width != null) {
      card = SizedBox(width: width, child: card);
    }

    return MaterialApp(
      theme: theme ?? AppTheme.createTheme(null, Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: ChangeNotifierProvider<NoteProvider>.value(
              value: MockNoteProvider(),
              child: card,
            ),
          ),
        ),
      ),
    );
  }

  group('NoteCard Checklist Preview UX Tests', () {
    testWidgets(
      'Excludes completed items from preview and renders progress header with bar & count pill',
      (tester) async {
        final now = DateTime.now();
        final note = Note(
          id: 'note_1',
          title: 'Daily Checklist',
          content: jsonEncode([
            {'insert': 'Pending Task 1\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Completed Task 2\n', 'attributes': {'list': 'checked'}},
            {'insert': 'Pending Task 3\n', 'attributes': {'list': 'unchecked'}},
          ]),
          dateCreated: now,
          dateModified: now,
        );

        await tester.pumpWidget(buildTestCard(note));
        await tester.pumpAndSettle();

        // Progress header pill & percentage
        expect(find.text('1/3 Done'), findsOneWidget);
        expect(find.text('33%'), findsOneWidget);
        expect(find.byIcon(Icons.checklist_rounded), findsOneWidget);

        // Pending tasks should be rendered
        expect(find.text('Pending Task 1'), findsOneWidget);
        expect(find.text('Pending Task 3'), findsOneWidget);

        // Completed task should NOT be visible in the card preview
        expect(find.text('Completed Task 2'), findsNothing);

        // Unchecked tasks start without filled checkmarks
        expect(find.byIcon(Icons.check_rounded), findsNothing);
      },
    );

    testWidgets(
      'Displays celebratory M3 tonal success pill with check_circle_rounded when all tasks are completed',
      (tester) async {
        final now = DateTime.now();
        final multiNote = Note(
          id: 'note_2',
          title: 'Finished List',
          content: jsonEncode([
            {'insert': 'Task A\n', 'attributes': {'list': 'checked'}},
            {'insert': 'Task B\n', 'attributes': {'list': 'checked'}},
            {'insert': 'Task C\n', 'attributes': {'list': 'checked'}},
          ]),
          dateCreated: now,
          dateModified: now,
        );

        await tester.pumpWidget(buildTestCard(multiNote));
        await tester.pumpAndSettle();

        // Single celebratory completion pill without duplicating 3/3 Done or raw emojis
        expect(find.text('3/3 Done'), findsNothing);
        expect(find.text('All 3 tasks completed'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(find.textContaining('🎉'), findsNothing);

        // Individual crossed-out task texts should not be listed
        expect(find.text('Task A'), findsNothing);
        expect(find.text('Task B'), findsNothing);
        expect(find.text('Task C'), findsNothing);

        // Singular grammar check
        final singleNote = Note(
          id: 'note_2_single',
          title: 'Quick Errand',
          content: jsonEncode([
            {'insert': 'Only Task\n', 'attributes': {'list': 'checked'}},
          ]),
          dateCreated: now,
          dateModified: now,
        );
        await tester.pumpWidget(buildTestCard(singleNote));
        await tester.pumpAndSettle();
        expect(find.text('1 task completed'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping checklist item meets >=48dp touch ergonomics, fires onChecklistTap immediately, and shows optimistic checked feedback',
      (tester) async {
        final now = DateTime.now();
        final note = Note(
          id: 'note_3',
          title: 'Action List',
          content: jsonEncode([
            {'insert': 'Buy Groceries\n', 'attributes': {'list': 'unchecked'}},
          ]),
          dateCreated: now,
          dateModified: now,
        );

        int? tappedLineIndex;
        String? tappedText;

        await tester.pumpWidget(
          buildTestCard(
            note,
            width: 173,
            onChecklistTap: (lineIndex, text) {
              tappedLineIndex = lineIndex;
              tappedText = text;
            },
          ),
        );
        await tester.pumpAndSettle();

        // Verify >=48dp accessible hit target height on checklist item row
        final rowSemantics = find.bySemanticsLabel('Toggle checklist item: Buy Groceries');
        expect(rowSemantics, findsOneWidget);
        final rowSize = tester.getSize(rowSemantics);
        expect(rowSize.height, greaterThanOrEqualTo(48.0));
        expect(rowSize.width, greaterThanOrEqualTo(48.0));

        await tester.tap(find.text('Buy Groceries'));
        await tester.pump();

        expect(tappedLineIndex, 0);
        expect(tappedText, 'Buy Groceries');
        // Instant optimistic visual feedback on tap
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Allows up to 2 readable lines for pending tasks in narrow 2-column grid cards',
      (tester) async {
        final now = DateTime.now();
        final note = Note(
          id: 'note_multiline',
          title: 'Everything App Next up',
          content: jsonEncode([
            {'insert': 'Animation for smooth SMS sync and refresh\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Move AI suggestion button to main toolbar\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Completed item\n', 'attributes': {'list': 'checked'}},
          ]),
          dateCreated: now,
          dateModified: now,
        );

        await tester.pumpWidget(buildTestCard(note, width: 173));
        await tester.pumpAndSettle();

        final firstTaskText = tester.widget<Text>(
          find.text('Animation for smooth SMS sync and refresh'),
        );
        expect(firstTaskText.maxLines, 2);
        expect(firstTaskText.overflow, TextOverflow.ellipsis);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Caps checklist preview at 3 pending items in grid mode and 4 in list mode with tonal +N more pill',
      (tester) async {
        final now = DateTime.now();
        final note = Note(
          id: 'note_4',
          title: 'Compact List',
          content: jsonEncode([
            {'insert': 'Item 1\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Item 2\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Item 3\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Item 4\n', 'attributes': {'list': 'unchecked'}},
            {'insert': 'Item 5\n', 'attributes': {'list': 'unchecked'}},
          ]),
          dateCreated: now,
          dateModified: now,
        );

        // Grid mode: 3 items + "+2 more items" tonal pill
        await tester.pumpWidget(buildTestCard(note, isListView: false, width: 173));
        await tester.pumpAndSettle();

        expect(find.text('Item 1'), findsOneWidget);
        expect(find.text('Item 2'), findsOneWidget);
        expect(find.text('Item 3'), findsOneWidget);
        expect(find.text('Item 4'), findsNothing);
        expect(find.text('+2 more items'), findsOneWidget);
        expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);

        // List mode: 4 items + "+1 more items" tonal pill
        await tester.pumpWidget(buildTestCard(note, isListView: true, width: 380));
        await tester.pumpAndSettle();

        expect(find.text('Item 1'), findsOneWidget);
        expect(find.text('Item 2'), findsOneWidget);
        expect(find.text('Item 3'), findsOneWidget);
        expect(find.text('Item 4'), findsOneWidget);
        expect(find.text('Item 5'), findsNothing);
        expect(find.text('+1 more items'), findsOneWidget);
      },
    );

    testWidgets(
      'Renders cleanly without overflow across colored cards, OLED dark, light, selected, large text scale, and reduced motion',
      (tester) async {
        final now = DateTime.now();
        final coloredChecklistNote = Note(
          id: 'note_themes',
          title: 'Sprint Release Checklist',
          content: jsonEncode([
            {'insert': 'Done item 1\n', 'attributes': {'list': 'checked'}},
            {'insert': 'Done item 2\n', 'attributes': {'list': 'checked'}},
            {'insert': 'Verify dark OLED contrast across colored cards\n', 'attributes': {'list': 'unchecked'}},
          ]),
          tags: const ['App features and milestones', 'To-do', 'Release', 'Extra'],
          color: 0xFFE06D53, // Coral Dusk
          isPinned: true,
          dateCreated: now,
          dateModified: now,
        );
        final completedNote = Note(
          id: 'note_done_selected',
          title: 'Shopping List',
          content: jsonEncode([
            {'insert': 'Milk\n', 'attributes': {'list': 'checked'}},
            {'insert': 'Eggs\n', 'attributes': {'list': 'checked'}},
          ]),
          color: 0xFF5A9E75, // Emerald
          dateCreated: now,
          dateModified: now,
        );

        final themes = [
          AppTheme.createTheme(null, Brightness.light),
          AppTheme.createTheme(null, Brightness.dark),
          AppTheme.createTheme(null, Brightness.dark, oledDarkMode: true),
        ];

        for (final theme in themes) {
          for (final selected in [false, true]) {
            await tester.pumpWidget(
              buildTestCard(
                coloredChecklistNote,
                theme: theme,
                isSelected: selected,
                tagColors: const {'App features and milestones': 0xFF5A9E75, 'To-do': 0xFFE06D53},
                width: 173,
                textScale: 1.3,
                disableAnimations: true,
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('2/3 Done'), findsOneWidget);
            expect(find.text('67%'), findsOneWidget);
            final longTagText = tester.widget<Text>(find.text('App features and milestones'));
            expect(longTagText.maxLines, 1);
            expect(longTagText.overflow, TextOverflow.ellipsis);
            expect(tester.takeException(), isNull);

            await tester.pumpWidget(
              buildTestCard(
                completedNote,
                theme: theme,
                isSelected: selected,
                width: 173,
                textScale: 1.3,
                disableAnimations: true,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text('All 2 tasks completed'), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  });
}

