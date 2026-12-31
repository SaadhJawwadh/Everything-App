import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../../../data/database_helper.dart';
import '../../../data/note_model.dart';
import '../../../data/database_constants.dart';
import '../../../utils/rich_text_utils.dart';
import '../../../utils/widget_helper.dart';
import '../../../services/notification_service.dart';
import '../../sync/providers/p2p_sync_provider.dart';

class NoteRepository {
  static final NoteRepository instance = NoteRepository._init();
  NoteRepository._init();
  factory NoteRepository() => instance;

  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Future<Database> get _db async => await _dbHelper.database;

  Future<void> createNote(Note note) async {
    final enrichedNote = enrichNoteWithPreview(note);
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert(TableNames.notes, enrichedNote.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete('note_tags', where: 'note_id = ?', whereArgs: [enrichedNote.id]);
      for (final tag in enrichedNote.tags) {
        await txn.insert('note_tags', {'note_id': enrichedNote.id, 'tag_name': tag}, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      final cat = enrichedNote.category.trim();
      if (cat.isNotEmpty && cat != 'Notes' && cat != 'All Notes') {
        await txn.insert(
          TableNames.folders,
          {
            FolderFields.name: cat,
            FolderFields.color: 0,
            FolderFields.sortOrder: 0,
            FolderFields.createdAt: nowIso,
            FolderFields.updatedAt: nowIso,
            FolderFields.deletedAt: null,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<Note?> readNote(String id) async {
    final db = await _db;
    final maps = await db.query(TableNames.notes, where: '${NoteFields.id} = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return await _populateNoteTags(Note.fromMap(maps.first));
  }

  Future<List<Note>> readAllNotes({
    int? limit,
    int? offset,
    String? tag,
    List<String>? tags,
    bool isArchived = false,
    bool isTrashed = false,
    bool checklistsOnly = false,
    String sortMode = 'modified',
    String? folder,
  }) async {
    final db = await _db;
    
    String whereClause = '';
    List<dynamic> whereArgs = [];

    if (isTrashed) {
      whereClause = '${NoteFields.deletedAt} IS NOT NULL';
    } else {
      whereClause = '${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = ?';
      whereArgs.add(isArchived ? 1 : 0);

      if (checklistsOnly) {
        whereClause +=
            ' AND (${NoteFields.content} LIKE \'%"list"%"checked"%\' OR '
            '${NoteFields.content} LIKE \'%"list"%"unchecked"%\' OR '
            '${NoteFields.content} LIKE \'%- [ ]%\' OR '
            '${NoteFields.content} LIKE \'%- [x]%\' OR '
            '${NoteFields.content} LIKE \'%- [X]%\')';
      }

      final effectiveTags = <String>{};
      if (tag != null && tag != 'All') effectiveTags.add(tag);
      if (tags != null) {
        effectiveTags.addAll(tags.where((t) => t != 'All' && t.trim().isNotEmpty));
      }

      if (effectiveTags.isNotEmpty) {
        for (final t in effectiveTags) {
          whereClause += ' AND ${NoteFields.id} IN (SELECT note_id FROM note_tags WHERE tag_name = ?)';
          whereArgs.add(t);
        }
      }

      if (folder != null && folder != 'All Notes') {
        if (folder == 'Notes') {
          whereClause += ' AND (${NoteFields.category} IS NULL OR ${NoteFields.category} = ? OR ${NoteFields.category} = ? OR ${NoteFields.category} = ?)';
          whereArgs.addAll(['Notes', 'All Notes', '']);
        } else {
          whereClause += ' AND ${NoteFields.category} = ?';
          whereArgs.add(folder);
        }
      }
    }

    final result = await db.query(
      TableNames.notes,
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: isTrashed
          ? '${NoteFields.deletedAt} DESC, ${NoteFields.dateModified} DESC'
          : switch (sortMode) {
              'created' => '${NoteFields.isPinned} DESC, ${NoteFields.dateCreated} DESC',
              'title' => '${NoteFields.isPinned} DESC, LOWER(${NoteFields.title}) ASC',
              'color' => '${NoteFields.isPinned} DESC, ${NoteFields.color} ASC, ${NoteFields.dateModified} DESC',
              _ => '${NoteFields.isPinned} DESC, ${NoteFields.dateModified} DESC',
            },
      limit: limit,
      offset: offset,
    );
    return await _populateNotesTags(result.map((json) => Note.fromMap(json)).toList());
  }

  static String _escapeLikeQuery(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  Future<List<Note>> searchNotes(
    String keyword, {
    String? folderId,
    bool isArchived = false,
  }) async {
    final db = await _db;
    final escaped = _escapeLikeQuery(keyword);
    final like = '%$escaped%';
    final whereParts = <String>[
      "((${NoteFields.isLocked} = 0 AND (COALESCE(${NoteFields.searchText}, '') LIKE ? ESCAPE '\\' OR ${NoteFields.previewText} LIKE ? ESCAPE '\\')) OR ${NoteFields.title} LIKE ? ESCAPE '\\' OR ${NoteFields.id} IN (SELECT note_id FROM note_tags WHERE tag_name LIKE ? ESCAPE '\\'))",
      '${NoteFields.deletedAt} IS NULL',
      '${NoteFields.isArchived} = ?',
    ];
    final whereArgs = <dynamic>[like, like, like, like, isArchived ? 1 : 0];

    if (folderId != null && folderId != 'All Notes') {
      if (folderId == 'Notes') {
        whereParts.add('(${NoteFields.category} IS NULL OR ${NoteFields.category} = ? OR ${NoteFields.category} = ? OR ${NoteFields.category} = ?)');
        whereArgs.addAll(['Notes', 'All Notes', '']);
      } else {
        whereParts.add('${NoteFields.category} = ?');
        whereArgs.add(folderId);
      }
    }

    final result = await db.query(
      TableNames.notes,
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
      orderBy: '${NoteFields.dateModified} DESC',
    );
    return await _populateNotesTags(result.map((json) => Note.fromMap(json)).toList());
  }

  Future<int> updateNote(Note note) async {
    final enrichedNote = enrichNoteWithPreview(note);
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    final res = await db.transaction((txn) async {
      final res = await txn.update(TableNames.notes, enrichedNote.toMap(), where: '${NoteFields.id} = ?', whereArgs: [enrichedNote.id]);
      if (res > 0) {
        await txn.delete('note_tags', where: 'note_id = ?', whereArgs: [enrichedNote.id]);
        for (final tag in enrichedNote.tags) {
          await txn.insert('note_tags', {'note_id': enrichedNote.id, 'tag_name': tag}, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
      final cat = enrichedNote.category.trim();
      if (cat.isNotEmpty && cat != 'Notes' && cat != 'All Notes') {
        await txn.insert(
          TableNames.folders,
          {
            FolderFields.name: cat,
            FolderFields.color: 0,
            FolderFields.sortOrder: 0,
            FolderFields.createdAt: nowIso,
            FolderFields.updatedAt: nowIso,
            FolderFields.deletedAt: null,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      return res;
    });
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return res;
  }

  Future<int> deleteNote(String id) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final targetRows = await db.query(
      TableNames.notes,
      columns: [NoteFields.imagePath, NoteFields.content],
      where: '${NoteFields.id} = ?',
      whereArgs: [id],
    );
    final candidatePaths = <String>{};
    for (final row in targetRows) {
      _collectNoteImagePaths(
        row[NoteFields.imagePath] as String?,
        row[NoteFields.content] as String?,
        candidatePaths,
      );
    }

    final res = await db.transaction((txn) async {
      await txn.delete('note_tags', where: 'note_id = ?', whereArgs: [id]);
      await txn.insert('deleted_notes', {'id': id, 'deletedAt': now}, conflictAlgorithm: ConflictAlgorithm.replace);
      return await txn.delete(TableNames.notes, where: '${NoteFields.id} = ?', whereArgs: [id]);
    });

    await _deleteOrphanedNoteImages(db, candidatePaths);
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return res;
  }

  Future<int> archiveNote(String id, bool archive) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final res = await db.update(
      TableNames.notes,
      {
        NoteFields.isArchived: archive ? 1 : 0,
        NoteFields.dateModified: now,
      },
      where: '${NoteFields.id} = ?',
      whereArgs: [id],
    );
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return res;
  }

  Future<int> softDeleteNote(String id) async {
    await NotificationService.cancelNoteReminder(id);
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final res = await db.update(
      TableNames.notes,
      {
        NoteFields.deletedAt: now,
        NoteFields.dateModified: now,
      },
      where: '${NoteFields.id} = ?',
      whereArgs: [id],
    );
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return res;
  }

  Future<int> restoreNote(String id) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final res = await db.update(
      TableNames.notes,
      {
        NoteFields.deletedAt: null,
        NoteFields.dateModified: now,
      },
      where: '${NoteFields.id} = ?',
      whereArgs: [id],
    );
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return res;
  }

  Future<List<String>> getAllFolders() async {
    final db = await _db;
    try {
      final rows = await db.rawQuery(
        "SELECT ${FolderFields.name} AS c FROM ${TableNames.folders} "
        "WHERE ${FolderFields.deletedAt} IS NULL AND ${FolderFields.name} NOT IN ('All Notes', 'Notes', '') "
        "UNION "
        "SELECT DISTINCT ${NoteFields.category} AS c FROM ${TableNames.notes} "
        "WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.category} IS NOT NULL "
        "AND ${NoteFields.category} NOT IN ('All Notes', 'Notes', '') "
        "ORDER BY c COLLATE NOCASE",
      );
      return rows.map((r) => r['c'] as String).toList();
    } catch (_) {
      final rows = await db.rawQuery(
          "SELECT DISTINCT ${NoteFields.category} AS c FROM ${TableNames.notes} "
          "WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.category} IS NOT NULL "
          "AND ${NoteFields.category} != 'All Notes' AND ${NoteFields.category} != 'Notes' AND ${NoteFields.category} != '' ORDER BY c COLLATE NOCASE");
      return rows.map((r) => r['c'] as String).toList();
    }
  }

  Future<void> createFolder(String name, {int color = 0}) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty || cleaned == 'All Notes' || cleaned == 'Notes' || cleaned == 'All folders') return;
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    await db.insert(
      TableNames.folders,
      {
        FolderFields.name: cleaned,
        FolderFields.color: color,
        FolderFields.sortOrder: 0,
        FolderFields.createdAt: nowIso,
        FolderFields.updatedAt: nowIso,
        FolderFields.deletedAt: null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> renameFolder(String oldName, String newName) async {
    final oldCleaned = oldName.trim();
    final newCleaned = newName.trim();
    if (oldCleaned.isEmpty ||
        newCleaned.isEmpty ||
        oldCleaned == newCleaned ||
        oldCleaned == 'Notes' ||
        oldCleaned == 'All Notes' ||
        newCleaned == 'All Notes') {
      return;
    }
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        TableNames.notes,
        {
          NoteFields.category: newCleaned,
          NoteFields.dateModified: nowIso,
        },
        where: '${NoteFields.category} = ?',
        whereArgs: [oldCleaned],
      );
      await txn.update(
        TableNames.folders,
        {
          FolderFields.deletedAt: nowIso,
          FolderFields.updatedAt: nowIso,
        },
        where: '${FolderFields.name} = ?',
        whereArgs: [oldCleaned],
      );
      if (newCleaned != 'Notes') {
        await txn.insert(
          TableNames.folders,
          {
            FolderFields.name: newCleaned,
            FolderFields.color: 0,
            FolderFields.sortOrder: 0,
            FolderFields.createdAt: nowIso,
            FolderFields.updatedAt: nowIso,
            FolderFields.deletedAt: null,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> deleteFolder(String name) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty || cleaned == 'Notes' || cleaned == 'All Notes') return;
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        TableNames.notes,
        {
          NoteFields.category: 'Notes',
          NoteFields.dateModified: nowIso,
        },
        where: '${NoteFields.category} = ?',
        whereArgs: [cleaned],
      );
      await txn.update(
        TableNames.folders,
        {
          FolderFields.deletedAt: nowIso,
          FolderFields.updatedAt: nowIso,
        },
        where: '${FolderFields.name} = ?',
        whereArgs: [cleaned],
      );
    });
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<Map<String, int>> getTagCounts() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT nt.tag_name AS tag, COUNT(*) AS cnt
      FROM note_tags nt
      JOIN ${TableNames.notes} n ON n.${NoteFields.id} = nt.note_id
      WHERE n.${NoteFields.deletedAt} IS NULL AND n.${NoteFields.isArchived} = 0
      GROUP BY nt.tag_name
    ''');
    final counts = <String, int>{
      for (final r in rows) r['tag'] as String: r['cnt'] as int,
    };
    final total = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM ${TableNames.notes} WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0'));
    counts['All'] = total ?? 0;
    return counts;
  }

  Future<Map<String, int>> getFolderCounts() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT ${NoteFields.category} AS folder, COUNT(*) AS cnt
      FROM ${TableNames.notes}
      WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0 AND ${NoteFields.category} IS NOT NULL
      GROUP BY ${NoteFields.category}
    ''');
    final map = <String, int>{};
    for (final r in rows) {
      final f = r['folder'] as String;
      final cnt = r['cnt'] as int;
      if (f != 'All Notes' && f != 'Notes' && f != '') {
        map[f] = cnt;
      }
    }
    final defaultTotal = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT COUNT(*) FROM ${TableNames.notes} WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0 AND (${NoteFields.category} IS NULL OR ${NoteFields.category} = 'All Notes' OR ${NoteFields.category} = 'Notes' OR ${NoteFields.category} = '')"
    ));
    final allTotal = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT COUNT(*) FROM ${TableNames.notes} WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0"
    ));

    map['Notes'] = defaultTotal ?? 0;
    map['All Notes'] = allTotal ?? 0;
    return map;
  }

  Future<int> getArchivedCount() async {
    final db = await _db;
    final count = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM ${TableNames.notes} WHERE ${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 1',
    ));
    return count ?? 0;
  }

  Future<int> getTrashCount() async {
    final db = await _db;
    final count = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM ${TableNames.notes} WHERE ${NoteFields.deletedAt} IS NOT NULL',
    ));
    return count ?? 0;
  }

  Future<int> getChecklistNotesCount({String? folder}) async {
    final db = await _db;
    String where = '${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0 AND ('
        "${NoteFields.content} LIKE '%\"list\"%\"checked\"%' OR "
        "${NoteFields.content} LIKE '%\"list\"%\"unchecked\"%' OR "
        "${NoteFields.content} LIKE '%- [ ]%' OR "
        "${NoteFields.content} LIKE '%- [x]%' OR "
        "${NoteFields.content} LIKE '%- [X]%')";
    final List<dynamic> whereArgs = [];

    if (folder != null && folder.isNotEmpty && folder != 'All Notes') {
      if (folder == 'Notes') {
        where += ' AND (${NoteFields.category} IS NULL OR ${NoteFields.category} = ? OR ${NoteFields.category} = ? OR ${NoteFields.category} = ?)';
        whereArgs.addAll(['Notes', 'All Notes', '']);
      } else {
        where += ' AND ${NoteFields.category} = ?';
        whereArgs.add(folder);
      }
    }

    final result = await db.rawQuery('SELECT COUNT(*) as count FROM ${TableNames.notes} WHERE $where', whereArgs);
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Queries only active, unlocked notes that contain checklist markers so the launcher
  /// widget never has to load or parse plain-text notes.
  Future<List<Note>> readActiveChecklistNotes() async {
    final db = await _db;
    const where = '${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0 '
        'AND ${NoteFields.isLocked} = 0 AND ('
        "${NoteFields.content} LIKE '%\"list\"%\"checked\"%' OR "
        "${NoteFields.content} LIKE '%\"list\"%\"unchecked\"%' OR "
        "${NoteFields.content} LIKE '%- [ ]%' OR "
        "${NoteFields.content} LIKE '%- [x]%' OR "
        "${NoteFields.content} LIKE '%- [X]%')";
    final rows = await db.query(
      TableNames.notes,
      where: where,
      orderBy: '${NoteFields.isPinned} DESC, ${NoteFields.dateModified} DESC',
    );
    return rows.map((json) => Note.fromMap(json)).toList();
  }

  Future<void> bulkSetPinned(List<String> ids, bool pinned) async {
    if (ids.isEmpty) return;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        TableNames.notes,
        {
          NoteFields.isPinned: pinned ? 1 : 0,
          NoteFields.dateModified: now,
        },
        where: '${NoteFields.id} = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> bulkArchive(List<String> ids, bool archive) async {
    if (ids.isEmpty) return;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        TableNames.notes,
        {
          NoteFields.isArchived: archive ? 1 : 0,
          NoteFields.dateModified: now,
        },
        where: '${NoteFields.id} = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> bulkDelete(List<String> ids) async {
    if (ids.isEmpty) return;
    for (final id in ids) {
      await NotificationService.cancelNoteReminder(id);
    }
    final db = await _db;
    final batch = db.batch();
    final now = DateTime.now().toIso8601String();
    for (final id in ids) {
      batch.update(
        TableNames.notes,
        {
          NoteFields.deletedAt: now,
          NoteFields.dateModified: now,
        },
        where: '${NoteFields.id} = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> bulkTag(List<String> ids, List<String> tags) async {
    if (ids.isEmpty || tags.isEmpty) return;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final placeholders = List.filled(ids.length, '?').join(',');
      final currentTagsResult = await txn.query(
        'note_tags',
        columns: ['note_id', 'tag_name'],
        where: 'note_id IN ($placeholders)',
        whereArgs: ids,
      );

      final Map<String, Set<String>> tagsByNote = {};
      for (final r in currentTagsResult) {
        final noteId = r['note_id'] as String;
        final tagName = r['tag_name'] as String;
        tagsByNote.putIfAbsent(noteId, () => {}).add(tagName);
      }

      final batch = txn.batch();
      for (final id in ids) {
        final currentTags = tagsByNote[id] ?? const {};
        bool addedAny = false;
        for (final tag in tags) {
          if (!currentTags.contains(tag)) {
            batch.insert('note_tags', {'note_id': id, 'tag_name': tag}, conflictAlgorithm: ConflictAlgorithm.ignore);
            addedAny = true;
          }
        }
        if (addedAny) {
          batch.update(
            TableNames.notes,
            {NoteFields.dateModified: now},
            where: '${NoteFields.id} = ?',
            whereArgs: [id],
          );
        }
      }
      await batch.commit(noResult: true);
    });
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> bulkMoveNotesToFolder(List<String> ids, String folder) async {
    if (ids.isEmpty) return;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final effectiveFolder = (folder == 'All Notes' || folder == 'Notes') ? '' : folder;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.rawUpdate(
      'UPDATE ${TableNames.notes} SET ${NoteFields.category} = ?, ${NoteFields.dateModified} = ? WHERE ${NoteFields.id} IN ($placeholders)',
      [effectiveFolder, now, ...ids],
    );
    unawaited(WidgetHelper.updateTodoWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<List<Note>> readTrashedNotes() async {
    final db = await _db;
    final result = await db.query(TableNames.notes, where: '${NoteFields.deletedAt} IS NOT NULL', orderBy: '${NoteFields.deletedAt} DESC');
    return await _populateNotesTags(result.map((json) => Note.fromMap(json)).toList());
  }

  Future<List<Note>> readNotesByCategory(String category) async {
    final db = await _db;
    final result = await db.query(TableNames.notes, where: '${NoteFields.category} = ? AND ${NoteFields.deletedAt} IS NULL AND ${NoteFields.isArchived} = 0', whereArgs: [category], orderBy: '${NoteFields.dateModified} DESC');
    return await _populateNotesTags(result.map((json) => Note.fromMap(json)).toList());
  }

  Note enrichNoteWithPreview(Note note) {
    final preview = RichTextUtils.contentToPlainText(note.content, maxLines: 6);
    final fullSearchText = RichTextUtils.contentToSearchText(note.content);
    return note.copyWith(previewText: preview, searchText: fullSearchText);
  }

  Future<List<String>> getAllTags() async {
    final db = await _db;
    final result = await db.rawQuery('SELECT DISTINCT tag_name FROM note_tags ORDER BY tag_name ASC');
    return result.map((row) => row['tag_name'] as String).toList();
  }

  Future<Map<String, int>> getAllTagColors() async {
    final db = await _db;
    final result = await db.query(TableNames.tags);
    return {for (var e in result) e[TagFields.name] as String: e[TagFields.color] as int};
  }

  Future<int?> getTagColor(String tagName) async {
    final db = await _db;
    final result = await db.query(TableNames.tags, columns: [TagFields.color], where: '${TagFields.name} = ?', whereArgs: [tagName]);
    return result.isNotEmpty ? result.first[TagFields.color] as int : null;
  }

  Future<void> createTag(String tagName, {int color = 0xFF607D8B}) async {
    final cleaned = tagName.trim();
    if (cleaned.isEmpty || cleaned.toLowerCase() == 'all') return;
    final db = await _db;
    await db.insert(
      TableNames.tags,
      {TagFields.name: cleaned, TagFields.color: color},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> setTagColor(String tagName, int color) async {
    final db = await _db;
    await db.insert(TableNames.tags, {TagFields.name: tagName, TagFields.color: color}, conflictAlgorithm: ConflictAlgorithm.replace);
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> renameTag(String oldTag, String newTag) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.rawDelete('''
        DELETE FROM note_tags 
        WHERE tag_name = ? 
        AND note_id IN (SELECT note_id FROM note_tags WHERE tag_name = ?)
      ''', [oldTag, newTag]);
      await txn.update('note_tags', {'tag_name': newTag}, where: 'tag_name = ?', whereArgs: [oldTag]);
      final colorRows = await txn.query(TableNames.tags, columns: [TagFields.color], where: '${TagFields.name} = ?', whereArgs: [oldTag]);
      if (colorRows.isNotEmpty) {
        await txn.insert(TableNames.tags, {TagFields.name: newTag, TagFields.color: colorRows.first[TagFields.color] as int}, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete(TableNames.tags, where: '${TagFields.name} = ?', whereArgs: [oldTag]);
      }
    });
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> deleteTag(String tag) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('note_tags', where: 'tag_name = ?', whereArgs: [tag]);
      await txn.delete(TableNames.tags, where: '${TagFields.name} = ?', whereArgs: [tag]);
    });
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<int> emptyTrash() async {
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    int purgedCount = 0;
    final candidatePaths = <String>{};
    await db.transaction((txn) async {
      final trashed = await txn.query(
        TableNames.notes,
        columns: [NoteFields.id, NoteFields.imagePath, NoteFields.content],
        where: '${NoteFields.deletedAt} IS NOT NULL',
      );
      purgedCount = trashed.length;
      for (final row in trashed) {
        _collectNoteImagePaths(
          row[NoteFields.imagePath] as String?,
          row[NoteFields.content] as String?,
          candidatePaths,
        );
        final id = row[NoteFields.id] as String;
        await NotificationService.cancelNoteReminder(id);
        await txn.delete('note_tags', where: 'note_id = ?', whereArgs: [id]);
        await txn.insert('deleted_notes', {'id': id, 'deletedAt': nowIso}, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete(TableNames.notes, where: '${NoteFields.id} = ?', whereArgs: [id]);
      }
    });
    await _deleteOrphanedNoteImages(db, candidatePaths);
    if (purgedCount > 0) {
      unawaited(WidgetHelper.updateTodoWidgetData());
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return purgedCount;
  }

  // --- Note Version History (v29) ---

  Future<void> saveNoteVersion(Note note, {int maxVersions = 10}) async {
    final db = await _db;
    final latest = await db.query(
      TableNames.noteVersions,
      where: '${NoteVersionFields.noteId} = ?',
      whereArgs: [note.id],
      orderBy: '${NoteVersionFields.savedAt} DESC',
      limit: 1,
    );
    if (latest.isNotEmpty &&
        latest.first[NoteVersionFields.title] == note.title &&
        latest.first[NoteVersionFields.content] == note.content) {
      return;
    }
    final now = DateTime.now();
    await db.insert(
      TableNames.noteVersions,
      {
        NoteVersionFields.id: '${note.id}_${now.microsecondsSinceEpoch}',
        NoteVersionFields.noteId: note.id,
        NoteVersionFields.title: note.title,
        NoteVersionFields.content: note.content,
        NoteVersionFields.savedAt: now.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.rawDelete('''
      DELETE FROM ${TableNames.noteVersions}
      WHERE ${NoteVersionFields.noteId} = ?
      AND ${NoteVersionFields.id} NOT IN (
        SELECT ${NoteVersionFields.id} FROM ${TableNames.noteVersions}
        WHERE ${NoteVersionFields.noteId} = ?
        ORDER BY ${NoteVersionFields.savedAt} DESC
        LIMIT ?
      )
    ''', [note.id, note.id, maxVersions]);
  }

  Future<List<NoteVersion>> getNoteVersions(String noteId) async {
    final db = await _db;
    final rows = await db.query(
      TableNames.noteVersions,
      where: '${NoteVersionFields.noteId} = ?',
      whereArgs: [noteId],
      orderBy: '${NoteVersionFields.savedAt} DESC',
    );
    return rows.map(NoteVersion.fromMap).toList();
  }

  // --- Note Templates (v29) ---

  Future<void> saveTemplate(SavedNoteTemplate template) async {
    final db = await _db;
    await db.insert(
      TableNames.noteTemplates,
      template.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<List<SavedNoteTemplate>> getTemplates() async {
    final db = await _db;
    final rows = await db.query(
      TableNames.noteTemplates,
      where: '${NoteTemplateFields.deletedAt} IS NULL',
      orderBy: '${NoteTemplateFields.createdAt} DESC',
    );
    return rows.map(SavedNoteTemplate.fromMap).toList();
  }

  Future<void> deleteTemplate(String id) async {
    final db = await _db;
    final nowIso = DateTime.now().toIso8601String();
    await db.update(
      TableNames.noteTemplates,
      {
        NoteTemplateFields.deletedAt: nowIso,
        NoteTemplateFields.updatedAt: nowIso,
      },
      where: '${NoteTemplateFields.id} = ?',
      whereArgs: [id],
    );
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<int> clearOldTrash([int days = 7]) async {
    if (days <= 0) return 0; // Disabled
    final db = await _db;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final nowIso = DateTime.now().toIso8601String();
    int purgedCount = 0;
    final candidatePaths = <String>{};
    await db.transaction((txn) async {
      final oldNotes = await txn.query(
        TableNames.notes,
        columns: [NoteFields.id, NoteFields.imagePath, NoteFields.content],
        where: '${NoteFields.deletedAt} IS NOT NULL AND ${NoteFields.deletedAt} < ?',
        whereArgs: [cutoff.toIso8601String()],
      );
      purgedCount = oldNotes.length;
      for (final row in oldNotes) {
        _collectNoteImagePaths(
          row[NoteFields.imagePath] as String?,
          row[NoteFields.content] as String?,
          candidatePaths,
        );
        final id = row[NoteFields.id] as String;
        await NotificationService.cancelNoteReminder(id);
        await txn.delete('note_tags', where: 'note_id = ?', whereArgs: [id]);
        await txn.insert('deleted_notes', {'id': id, 'deletedAt': nowIso}, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete(TableNames.notes, where: '${NoteFields.id} = ?', whereArgs: [id]);
      }
    });
    await _deleteOrphanedNoteImages(db, candidatePaths);
    if (purgedCount > 0) {
      unawaited(WidgetHelper.updateTodoWidgetData());
    }
    return purgedCount;
  }

  static bool _isNoteImagesPath(String path) =>
      path.contains('/note_images/') || path.contains('\\note_images\\');

  static void _collectNoteImagePaths(
    String? imagePath,
    String? content,
    Set<String> out,
  ) {
    if (imagePath != null && imagePath.isNotEmpty && _isNoteImagesPath(imagePath)) {
      out.add(imagePath);
    }
    if (content == null || !content.trimLeft().startsWith('[')) return;
    try {
      final decoded = jsonDecode(content);
      if (decoded is! List) return;
      for (final op in decoded) {
        if (op is Map) {
          final insert = op['insert'];
          if (insert is Map) {
            final img = insert['image'];
            if (img is String && img.isNotEmpty && _isNoteImagesPath(img)) {
              out.add(img);
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _deleteOrphanedNoteImages(
    Database db,
    Set<String> candidatePaths,
  ) async {
    if (candidatePaths.isEmpty) return;
    final remainingRows = await db.query(
      TableNames.notes,
      columns: [NoteFields.imagePath, NoteFields.content],
    );
    final referencedPaths = <String>{};
    for (final row in remainingRows) {
      _collectNoteImagePaths(
        row[NoteFields.imagePath] as String?,
        row[NoteFields.content] as String?,
        referencedPaths,
      );
    }
    for (final path in candidatePaths) {
      if (referencedPaths.contains(path)) continue;
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } on FileSystemException catch (_) {}
    }
  }

  Future<Note> _populateNoteTags(Note note) async {
    final db = await _db;
    final result = await db.query('note_tags', where: 'note_id = ?', whereArgs: [note.id]);
    note.tags = result.map((row) => row['tag_name'] as String).toList();
    return note;
  }

  Future<List<Note>> _populateNotesTags(List<Note> notes) async {
    if (notes.isEmpty) return notes;
    final db = await _db;
    final placeholders = List.filled(notes.length, '?').join(',');
    final results = await db.rawQuery(
      'SELECT note_id, tag_name FROM note_tags WHERE note_id IN ($placeholders)',
      notes.map((n) => n.id).toList(),
    );
    final tagMap = <String, List<String>>{};
    for (var row in results) {
      final id = row['note_id'] as String;
      final tag = row['tag_name'] as String;
      tagMap.putIfAbsent(id, () => []).add(tag);
    }
    for (var note in notes) {
      note.tags = tagMap[note.id] ?? [];
    }
    return notes;
  }
}

class NoteVersion {
  final String id;
  final String noteId;
  final String title;
  final String content;
  final DateTime savedAt;

  const NoteVersion({
    required this.id,
    required this.noteId,
    required this.title,
    required this.content,
    required this.savedAt,
  });

  factory NoteVersion.fromMap(Map<String, dynamic> map) {
    return NoteVersion(
      id: map[NoteVersionFields.id] as String,
      noteId: map[NoteVersionFields.noteId] as String,
      title: map[NoteVersionFields.title] as String? ?? '',
      content: map[NoteVersionFields.content] as String? ?? '',
      savedAt: DateTime.tryParse(map[NoteVersionFields.savedAt]?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class SavedNoteTemplate {
  final String id;
  final String name;
  final String content;
  final String category;
  final int color;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const SavedNoteTemplate({
    required this.id,
    required this.name,
    required this.content,
    this.category = 'Notes',
    this.color = 0,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        NoteTemplateFields.id: id,
        NoteTemplateFields.name: name,
        NoteTemplateFields.content: content,
        NoteTemplateFields.category: category,
        NoteTemplateFields.color: color,
        NoteTemplateFields.createdAt: createdAt.toIso8601String(),
        NoteTemplateFields.updatedAt: (updatedAt ?? createdAt).toIso8601String(),
      };

  factory SavedNoteTemplate.fromMap(Map<String, dynamic> map) {
    return SavedNoteTemplate(
      id: map[NoteTemplateFields.id] as String,
      name: map[NoteTemplateFields.name] as String? ?? '',
      content: map[NoteTemplateFields.content] as String? ?? '',
      category: map[NoteTemplateFields.category] as String? ?? 'Notes',
      color: (map[NoteTemplateFields.color] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(map[NoteTemplateFields.createdAt]?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map[NoteTemplateFields.updatedAt]?.toString() ?? ''),
    );
  }
}
