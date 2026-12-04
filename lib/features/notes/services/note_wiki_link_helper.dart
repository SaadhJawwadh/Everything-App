import '../../../data/note_model.dart';
import '../../../utils/rich_text_utils.dart';

/// Offline parser and backlinks resolver for `[[Wiki-Links]]` across notes.
class NoteWikiLinkHelper {
  NoteWikiLinkHelper._();

  static final RegExp _wikiLinkRegex = RegExp(r'\[\[([^\[\]\n]{1,120})\]\]');

  /// Extracts unique wiki-linked note titles from [text] preserving first-seen casing.
  static List<String> extractWikiLinkTitles(String text) {
    if (text.isEmpty) return const [];
    final seen = <String>{};
    final result = <String>[];
    for (final match in _wikiLinkRegex.allMatches(text)) {
      final raw = match.group(1)?.trim() ?? '';
      if (raw.isEmpty) continue;
      final normalized = raw.toLowerCase();
      if (seen.add(normalized)) {
        result.add(raw);
      }
    }
    return result;
  }

  /// Finds the best matching active note for a `[[title]]` target.
  static Note? resolveNoteByTitle(String title, List<Note> notes) {
    final target = title.trim().toLowerCase();
    if (target.isEmpty) return null;
    for (final note in notes) {
      if (note.deletedAt != null) continue;
      if (note.title.trim().toLowerCase() == target) {
        return note;
      }
    }
    return null;
  }

  /// Returns all active notes linking to [targetNote] via `[[targetNote.title]]`.
  static List<Note> findBacklinks(Note targetNote, List<Note> allNotes) {
    final title = targetNote.title.trim();
    if (title.isEmpty) return const [];
    final needle = '[[${title.toLowerCase()}]]';
    final backlinks = <Note>[];
    for (final note in allNotes) {
      if (note.id == targetNote.id || note.deletedAt != null) continue;
      final plain = note.content.startsWith('[')
          ? RichTextUtils.contentToPlainText(note.content)
          : note.content;
      final haystack = '${note.title}\n$plain\n${note.searchText ?? ''}'.toLowerCase();
      if (haystack.contains(needle)) {
        backlinks.add(note);
      }
    }
    return backlinks;
  }
}
