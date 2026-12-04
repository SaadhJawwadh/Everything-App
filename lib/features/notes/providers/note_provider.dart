import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/note_repository.dart';
import '../../../data/note_model.dart';
import '../../../core/services/app_haptics.dart';
import '../../../services/p2p_sync_service.dart';
import '../../../services/notification_service.dart';
import '../../../utils/quill_checklist_helper.dart';
import '../../../utils/rich_text_utils.dart';
import '../../../utils/widget_helper.dart';

class NoteProvider extends ChangeNotifier {
  final NoteRepository _noteRepository = NoteRepository();
  StreamSubscription? _syncEventsSubscription;
  List<Note> _notes = [];
  List<Note> _filteredNotes = [];
  bool _isLoading = true;
  Set<String> _selectedTags = {};
  List<String> _allTags = ['All'];
  final Set<String> _selectedNoteIds = {};
  bool _isSelectionMode = false;
  Map<String, int> _tagColors = {};

  final int _pageSize = 20;
  bool _isLoadingMore = false;
  bool _hasMoreNotes = true;
  String _sortMode = 'modified'; // modified | created | title | color
  Map<String, int> _tagCounts = {};
  String? _selectedFolder = 'Notes'; // default view = Notes folder
  List<String> _folders = [];
  final List<String> _emptyFolders = [];
  List<String>? _cachedSortedFolders;

  Map<String, int> _folderCounts = {};
  int _archivedCount = 0;
  int _trashCount = 0;
  bool _hasLoadedChecklistCount = false;
  bool _hasPurgedTrashThisSession = false;

  static final RegExp _checklistContentRegex = RegExp(r'"list"\s*:\s*"(checked|unchecked)"');

  // Getters
  List<Note> get notes => _notes;
  List<Note> get filteredNotes => _filteredNotes;
  bool get isLoading => _isLoading;
  String get selectedTag => _selectedTags.isEmpty ? 'All' : (_selectedTags.length == 1 ? _selectedTags.first : 'All');
  Set<String> get selectedTags => Set.unmodifiable(_selectedTags);
  bool isTagSelected(String tag) =>
      tag == 'All' ? (_selectedTags.isEmpty && !_filterChecklistsOnly) : _selectedTags.contains(tag);
  List<String> get allTags => _allTags;
  Set<String> get selectedNoteIds => _selectedNoteIds;
  bool get isSelectionMode => _isSelectionMode;
  Map<String, int> get tagColors => _tagColors;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreNotes => _hasMoreNotes;
  String get sortMode => _sortMode;
  Map<String, int> get tagCounts => _tagCounts;
  String? get selectedFolder => _selectedFolder;
  List<String> get folders => _cachedSortedFolders ??=
      ([..._folders, ..._emptyFolders]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
  Map<String, int> get folderCounts => _folderCounts;
  int get archivedCount => _archivedCount;
  int get trashCount => _trashCount;
  bool _filterChecklistsOnly = false;
  bool get filterChecklistsOnly => _filterChecklistsOnly;
  int _checklistNotesCount = 0;
  int get checklistNotesCount {
    if (_hasLoadedChecklistCount || _checklistNotesCount > 0) return _checklistNotesCount;
    return _notes.where((n) =>
        _checklistContentRegex.hasMatch(n.content) ||
        n.content.contains('- [ ]') ||
        n.content.contains('- [x]')).length;
  }

  /// Synchronously removes [noteId] from in-memory lists for 0ms Dismissible feedback.
  void removeNoteOptimistically(String noteId) {
    _notes.removeWhere((n) => n.id == noteId);
    _filteredNotes.removeWhere((n) => n.id == noteId);
    _selectedNoteIds.remove(noteId);
    _isSelectionMode = _selectedNoteIds.isNotEmpty;
    notifyListeners();
  }

  void setFilterChecklistsOnly(bool value) {
    if (_filterChecklistsOnly == value) return;
    _filterChecklistsOnly = value;
    notifyListeners();
    refreshNotes();
  }

  void setFolder(String? folder) {
    _filterChecklistsOnly = false;
    _selectedFolder = folder;
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) {
      if (folder == null) {
        prefs.remove('lastActiveFolder');
      } else {
        prefs.setString('lastActiveFolder', folder);
      }
    });
    refreshNotes();
  }

  /// Updates active tag selection if a currently selected tag is renamed, then refreshes notes.
  Future<void> handleTagRenamed(String oldName, String newName) async {
    if (_selectedTags.contains(oldName)) {
      _selectedTags.remove(oldName);
      _selectedTags.add(newName);
      _persistSelectedTags();
    }
    await refreshNotes();
  }

  Future<void> createFolder(String name) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty || cleaned == 'All Notes' || cleaned == 'Notes' || cleaned == 'All folders') return;
    if (!_folders.contains(cleaned) && !_emptyFolders.contains(cleaned)) {
      _emptyFolders.add(cleaned);
      _cachedSortedFolders = null;
    }
    setFolder(cleaned);
    await _noteRepository.createFolder(cleaned);
  }

  Future<void> renameFolder(String oldName, String newName) async {
    final cleaned = newName.trim();
    if (cleaned.isEmpty || cleaned == oldName || oldName == 'Notes' || oldName == 'All Notes') return;
    await _noteRepository.renameFolder(oldName, cleaned);
    if (_selectedFolder == oldName) {
      _selectedFolder = cleaned;
    }
    _emptyFolders.remove(oldName);
    _cachedSortedFolders = null;
    await refreshNotes();
  }

  Future<void> deleteFolder(String name) async {
    if (name == 'Notes' || name == 'All Notes') return;
    await _noteRepository.deleteFolder(name);
    if (_selectedFolder == name) {
      _selectedFolder = 'Notes';
    }
    _emptyFolders.remove(name);
    _cachedSortedFolders = null;
    await refreshNotes();
  }

  NoteProvider() {
    _init();
    _syncEventsSubscription = P2pSyncService.instance.syncEvents.listen((result) {
      if (result.success && (result.syncedCount > 0 || result.receivedCount > 0)) {
        refreshNotes();
      }
    });
  }

  @override
  void dispose() {
    _syncEventsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    await _loadSortMode();
    await refreshNotes();
  }

  Future<void> _loadSortMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _sortMode = prefs.getString('noteSortMode') ?? 'modified';
      if (prefs.containsKey('lastActiveFolder')) {
        final savedFolder = prefs.getString('lastActiveFolder');
        _selectedFolder = (savedFolder == null || savedFolder.isEmpty) ? null : savedFolder;
      }
      if (prefs.containsKey('lastActiveTags')) {
        final list = prefs.getStringList('lastActiveTags') ?? [];
        _selectedTags = list.toSet();
      } else if (prefs.containsKey('lastActiveTag')) {
        final savedTag = prefs.getString('lastActiveTag') ?? 'All';
        _selectedTags = (savedTag == 'All') ? {} : {savedTag};
      }
    } catch (_) {}
  }

  Future<void> setSortMode(String mode) async {
    if (mode == _sortMode) return;
    _sortMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('noteSortMode', mode);
    await refreshNotes();
  }

  Future<void> refreshNotes({bool showLoading = false, bool preserveLoadedCount = true}) async {
    if (showLoading || _notes.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }
    final targetLimit = preserveLoadedCount ? math.max(_pageSize, _notes.length) : _pageSize;

    try {
      if (!_hasPurgedTrashThisSession) {
        _hasPurgedTrashThisSession = true;
        final prefs = await SharedPreferences.getInstance();
        final purgeDays = prefs.getInt('trashAutoPurgeDays') ?? 30;
        final purgedCount = await _noteRepository.clearOldTrash(purgeDays);
        if (purgedCount > 0) {
          await NotificationService.showAutoPurgeNotification(purgedCount, purgeDays);
        }
      }
      final results = await Future.wait<dynamic>([
        _noteRepository.getAllTags(),
        _noteRepository.getAllTagColors(),
        _noteRepository.readAllNotes(
          limit: targetLimit,
          offset: 0,
          tags: _selectedTags.isEmpty ? null : _selectedTags.toList(),
          isArchived: _selectedTags.contains('Archived'),
          isTrashed: _selectedTags.contains('Trash'),
          checklistsOnly: _filterChecklistsOnly,
          sortMode: _sortMode,
          folder: _filterChecklistsOnly ? 'All Notes' : _selectedFolder,
        ),
        _noteRepository.getTagCounts(),
        _noteRepository.getFolderCounts(),
        _noteRepository.getArchivedCount(),
        _noteRepository.getTrashCount(),
        _noteRepository.getChecklistNotesCount(folder: 'All Notes'),
        _noteRepository.getAllFolders(),
      ]);

      final tags = results[0] as List<String>;
      final colors = results[1] as Map<String, int>;
      final fetchedNotes = results[2] as List<Note>;
      _tagCounts = results[3] as Map<String, int>;
      _folderCounts = results[4] as Map<String, int>;
      _archivedCount = results[5] as int;
      _trashCount = results[6] as int;
      _checklistNotesCount = results[7] as int;
      _hasLoadedChecklistCount = true;
      _folders = results[8] as List<String>;
      _emptyFolders.removeWhere((f) => _folders.contains(f));
      if (_selectedFolder != null &&
          _selectedFolder != 'Notes' &&
          _selectedFolder != 'All Notes' &&
          !_folders.contains(_selectedFolder) &&
          !_emptyFolders.contains(_selectedFolder)) {
        _emptyFolders.add(_selectedFolder!);
      }
      _cachedSortedFolders = null;

      _allTags = ['All', ...tags];
      final prevTagCount = _selectedTags.length;
      _selectedTags.removeWhere((t) => !tags.contains(t));
      if (_selectedTags.length != prevTagCount) {
        _persistSelectedTags();
      }

      _tagColors = colors;
      _notes = fetchedNotes;
      _hasMoreNotes = fetchedNotes.length >= targetLimit;
      if (_searchQuery.isEmpty || !_hasMoreNotes || _selectedTags.contains('Trash')) {
        _dbSearchResults = null;
      }
      _applySearchFilter();

      _isLoading = false;
      notifyListeners();
      unawaited(WidgetHelper.updateTodoWidgetData());
      if (_searchQuery.isNotEmpty && _hasMoreNotes && !_selectedTags.contains('Trash')) {
        unawaited(_runDbSearch(_searchQuery, ++_searchToken));
      }
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      debugPrint('Error refreshing notes: $e');
    }
  }

  /// Updates a single note in memory without discarding loaded pagination.
  void updateNoteInMemory(Note updatedNote) {
    final idx = _notes.indexWhere((n) => n.id == updatedNote.id);
    if (idx != -1) {
      if (_sortMode == 'modified') {
        _notes.removeAt(idx);
        if (updatedNote.isPinned) {
          _notes.insert(0, updatedNote);
        } else {
          final firstUnpinnedIdx = _notes.indexWhere((n) => !n.isPinned);
          if (firstUnpinnedIdx == -1) {
            _notes.add(updatedNote);
          } else {
            _notes.insert(firstUnpinnedIdx, updatedNote);
          }
        }
      } else {
        _notes[idx] = updatedNote;
      }
      _applySearchFilter();
      notifyListeners();
    } else {
      _notes.insert(0, updatedNote);
      _applySearchFilter();
      notifyListeners();
    }
  }

  String _searchQuery = '';
  String get searchQuery => _searchQuery;
  List<Note>? _dbSearchResults;
  int _searchToken = 0;

  void setSearchQuery(String query) {
    _searchQuery = query.trim().toLowerCase();
    final token = ++_searchToken;
    if (_searchQuery.isEmpty) {
      _dbSearchResults = null;
      _applySearchFilter();
      notifyListeners();
      return;
    }
    _applySearchFilter();
    notifyListeners();
    if (_hasMoreNotes && !_selectedTags.contains('Trash')) {
      unawaited(_runDbSearch(_searchQuery, token));
    }
  }

  Future<void> _runDbSearch(String query, int token) async {
    try {
      final isArchived = _selectedTags.contains('Archived');
      final folder = _filterChecklistsOnly ? 'All Notes' : _selectedFolder;
      final dbResults = await _noteRepository.searchNotes(
        query,
        folderId: folder,
        isArchived: isArchived,
      );
      if (token != _searchToken || _searchQuery != query) return;
      _dbSearchResults = dbResults;
      _applySearchFilter();
      notifyListeners();
    } catch (e) {
      debugPrint('Error searching notes in DB: $e');
    }
  }

  void _applySearchFilter() {
    Iterable<Note> result = (_searchQuery.isNotEmpty && _dbSearchResults != null)
        ? _dbSearchResults!
        : _notes;

    if (_searchQuery.isNotEmpty && _dbSearchResults != null) {
      final activeTags = _selectedTags
          .where((t) => t != 'All' && t != 'Archived' && t != 'Trash')
          .toSet();
      if (activeTags.isNotEmpty) {
        result = result.where(
          (note) => activeTags.every((t) => note.tags.contains(t)),
        );
      }
    }

    if (_filterChecklistsOnly) {
      result = result.where((note) {
        return RegExp(r'"list"\s*:\s*"(checked|unchecked)"').hasMatch(note.content) ||
               note.content.contains('- [ ]') ||
               note.content.contains('- [x]');
      });
    }

    if (_searchQuery.isNotEmpty) {
      result = result.where((note) {
        final titleMatch = note.title.toLowerCase().contains(_searchQuery);
        final tagMatch = note.tags.any((t) => t.toLowerCase().contains(_searchQuery));
        if (note.isLocked) {
          return titleMatch || tagMatch;
        }
        final previewMatch = (note.previewText?.toLowerCase() ?? '').contains(_searchQuery);
        final searchTextMatch = (note.searchText?.toLowerCase() ?? '').contains(_searchQuery);
        final contentMatch = !note.content.startsWith('[') && note.content.toLowerCase().contains(_searchQuery);
        return titleMatch || tagMatch || previewMatch || searchTextMatch || contentMatch;
      });
    }

    _filteredNotes = result.toList();
  }

  void _persistSelectedTags() {
    SharedPreferences.getInstance().then((prefs) {
      prefs.setStringList('lastActiveTags', _selectedTags.toList());
      prefs.setString('lastActiveTag', _selectedTags.isEmpty ? 'All' : _selectedTags.first);
    });
  }

  /// Sets single tag filter (for backward compatibility). Passing 'All' clears all tags.
  void setTag(String tag) {
    if (tag == 'All') {
      _selectedTags.clear();
    } else {
      _selectedTags = {tag};
    }
    notifyListeners();
    _persistSelectedTags();
    refreshNotes();
  }

  /// Toggles an individual tag in multi-select mode.
  /// Tapping 'All' resets selection to empty (showing all notes).
  /// Tapping an inactive tag adds it to the active filter set.
  /// Tapping an already active tag removes it from the filter set.
  void toggleTag(String tag) {
    if (tag == 'All') {
      _selectedTags.clear();
      _filterChecklistsOnly = false;
    } else {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
      }
    }
    notifyListeners();
    _persistSelectedTags();
    refreshNotes();
  }

  /// Clears all tag filters.
  void clearSelectedTags() {
    if (_selectedTags.isEmpty) return;
    _selectedTags.clear();
    notifyListeners();
    _persistSelectedTags();
    refreshNotes();
  }

  Future<void> loadMoreNotes() async {
    if (_isLoadingMore || !_hasMoreNotes) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final currentOffset = _notes.length;
      final moreNotes = await _noteRepository.readAllNotes(
        limit: _pageSize,
        offset: currentOffset,
        tags: _selectedTags.isEmpty ? null : _selectedTags.toList(),
        isArchived: _selectedTags.contains('Archived'),
        isTrashed: _selectedTags.contains('Trash'),
        checklistsOnly: _filterChecklistsOnly,
        sortMode: _sortMode,
        folder: _filterChecklistsOnly ? 'All Notes' : _selectedFolder,
      );

      if (moreNotes.length < _pageSize) {
        _hasMoreNotes = false;
      }

      // Avoid duplicates
      final existingIds = _notes.map((n) => n.id).toSet();
      final newNotes = moreNotes.where((n) => !existingIds.contains(n.id)).toList();
      
      _notes.addAll(newNotes);
      _applySearchFilter();
    } catch (e) {
      debugPrint('Error loading more notes: $e');
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  // Selection Logic
  void toggleSelection(String id) {
    if (_selectedNoteIds.contains(id)) {
      _selectedNoteIds.remove(id);
    } else {
      _selectedNoteIds.add(id);
    }
    _isSelectionMode = _selectedNoteIds.isNotEmpty;
    notifyListeners();
  }

  void clearSelection() {
    _selectedNoteIds.clear();
    _isSelectionMode = false;
    notifyListeners();
  }

  void selectAll() {
    _selectedNoteIds.addAll(_notes.map((n) => n.id));
    _isSelectionMode = _selectedNoteIds.isNotEmpty;
    notifyListeners();
  }

  // Bulk Actions
  /// Pins the selection; if every selected note is already pinned, unpins.
  Future<void> bulkTogglePin() async {
    final ids = _selectedNoteIds.toList();
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    final selected = _notes.where((n) => idSet.contains(n.id));
    final allPinned =
        selected.isNotEmpty && selected.every((n) => n.isPinned);
    final nextPinned = !allPinned;
    _notes = _notes
        .map((n) => idSet.contains(n.id) ? n.copyWith(isPinned: nextPinned) : n)
        .toList();
    _applySearchFilter();
    clearSelection();
    await _noteRepository.bulkSetPinned(ids, nextPinned);
    await refreshNotes();
  }

  Future<void> bulkArchive() async {
    final ids = _selectedNoteIds.toList();
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    _notes.removeWhere((n) => idSet.contains(n.id));
    _filteredNotes.removeWhere((n) => idSet.contains(n.id));
    clearSelection();
    await _noteRepository.bulkArchive(ids, true);
    await refreshNotes();
  }

  /// Moves the selection to trash and returns the affected ids so callers
  /// can offer an undo.
  Future<List<String>> bulkDelete() async {
    final ids = _selectedNoteIds.toList();
    if (ids.isEmpty) return ids;
    final idSet = ids.toSet();
    _notes.removeWhere((n) => idSet.contains(n.id));
    _filteredNotes.removeWhere((n) => idSet.contains(n.id));
    clearSelection();
    await _noteRepository.bulkDelete(ids);
    await refreshNotes();
    return ids;
  }

  Future<void> bulkTag(List<String> selectedTags) async {
    final ids = _selectedNoteIds.toList();
    if (ids.isEmpty) return;
    clearSelection();
    await _noteRepository.bulkTag(ids, selectedTags);
    await refreshNotes();
  }

  // Tag Management
  Future<void> editTag(String oldTag, String newTag) async {
    if (newTag.isEmpty || newTag == oldTag || newTag.toLowerCase() == 'all') return;

    try {
      await _noteRepository.renameTag(oldTag, newTag);
      if (_selectedTags.contains(oldTag)) {
        _selectedTags.remove(oldTag);
        _selectedTags.add(newTag);
        _persistSelectedTags();
      }
      await refreshNotes();
    } catch (e) {
      debugPrint('Error renaming tag: $e');
    }
  }

  Future<void> createTag(String tag, {int color = 0xFF607D8B}) async {
    final cleaned = tag.trim();
    if (cleaned.isEmpty || cleaned.toLowerCase() == 'all') return;
    try {
      await _noteRepository.createTag(cleaned, color: color);
      await refreshNotes();
    } catch (e) {
      debugPrint('Error creating tag: $e');
    }
  }

  Future<void> deleteTag(String tag) async {
    try {
      await _noteRepository.deleteTag(tag);
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
        _persistSelectedTags();
      }
      await refreshNotes();
    } catch (e) {
      debugPrint('Error deleting tag: $e');
    }
  }

  /// Toggles an individual checklist item directly from a note card preview.
  Future<void> toggleChecklistItem(Note note, int lineIndex, String expectedText) async {
    if (note.isLocked) return;
    try {
      AppHaptics.lightImpact();
      final delta = RichTextUtils.contentToDelta(note.content);
      final doc = Document.fromDelta(delta);
      final items = QuillChecklistHelper.extractChecklistData(doc);
      ChecklistItemData? target;
      for (final item in items) {
        if (item.lineIndex == lineIndex) {
          target = item;
          break;
        }
      }
      target ??= items.where((i) => i.text.trim() == expectedText.trim()).firstOrNull;
      final nextDone = !(target?.isDone ?? false);
      final toggled = QuillChecklistHelper.toggleChecklistLine(
        doc,
        lineIndex,
        nextDone,
        expectedText: expectedText,
      );
      if (!toggled) return;

      final updatedContent = jsonEncode(doc.toDelta().toJson());
      final updatedNote = _noteRepository.enrichNoteWithPreview(
        note.copyWith(
          content: updatedContent,
          dateModified: DateTime.now(),
        ),
      );
      updateNoteInMemory(updatedNote);
      await _noteRepository.updateNote(updatedNote);
      _checklistNotesCount = await _noteRepository.getChecklistNotesCount(folder: 'All Notes');
      _hasLoadedChecklistCount = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error toggling checklist item inline: $e');
    }
  }

  Future<int> emptyTrash() async {
    final count = await _noteRepository.emptyTrash();
    await refreshNotes();
    return count;
  }
}
