import 'package:sqflite_sqlcipher/sqflite.dart';
import '../data/database_helper.dart';
import '../data/transaction_category.dart';
import '../utils/rich_text_utils.dart';
import '../utils/widget_helper.dart';
import 'notification_service.dart';
import 'sms_service.dart';

class SyncMergeResult {
  final int notesMerged;
  final int transactionsMerged;
  final int periodLogsMerged;
  final int categoriesMerged;
  final int splitBillsMerged;
  final int savingsGoalsMerged;
  final int foldersMerged;
  final int noteTemplatesMerged;
  final int dailyHealthLogsMerged;

  SyncMergeResult({
    this.notesMerged = 0,
    this.transactionsMerged = 0,
    this.periodLogsMerged = 0,
    this.categoriesMerged = 0,
    this.splitBillsMerged = 0,
    this.savingsGoalsMerged = 0,
    this.foldersMerged = 0,
    this.noteTemplatesMerged = 0,
    this.dailyHealthLogsMerged = 0,
  });

  int get totalMerged =>
      notesMerged +
      transactionsMerged +
      periodLogsMerged +
      categoriesMerged +
      splitBillsMerged +
      savingsGoalsMerged +
      foldersMerged +
      noteTemplatesMerged +
      dailyHealthLogsMerged;
}

class SyncMergeService {
  static final SyncMergeService instance = SyncMergeService._init();
  SyncMergeService._init();
  factory SyncMergeService() => instance;

  /// Performs an atomic, non-destructive bi-directional Last-Write-Wins (LWW) merge.
  Future<SyncMergeResult> mergeRemoteData(
    Map<String, dynamic> remoteData, {
    DateTime? conflictBaseline,
  }) async {
    final effectiveBaseline = conflictBaseline ??
        (remoteData['lastSyncedAt'] != null
            ? DateTime.tryParse(remoteData['lastSyncedAt'].toString())
            : null);
    // Automatically capture a pre-sync local rolling snapshot before executing remote merge
    await DatabaseHelper.instance.createPreSyncSnapshot();

    final db = await DatabaseHelper.instance.database;

    int notesMerged = 0;
    int transactionsMerged = 0;
    int periodLogsMerged = 0;
    int categoriesMerged = 0;
    int splitBillsMerged = 0;
    int savingsGoalsMerged = 0;
    int foldersMerged = 0;
    int noteTemplatesMerged = 0;
    int dailyHealthLogsMerged = 0;

    await db.transaction((txn) async {
      Future<Set<String>> allowedCols(String table) async {
        try {
          final info = await txn.rawQuery('PRAGMA table_info($table)');
          return info.map((c) => c['name']?.toString()).whereType<String>().toSet();
        } catch (_) {
          return {};
        }
      }

      Map<String, Object?> filterCols(Map<String, Object?> map, Set<String> cols) {
        if (cols.isNotEmpty) {
          map.removeWhere((k, _) => !cols.contains(k));
        }
        return map;
      }

      // 0. Merge Tombstones (deleted_notes, deleted_transaction_sms_ids, deleted_transaction_uuids, deleted_period_logs)
      final Set<String> tombstoneIds = {};
      try {
        final existingTombstones = await txn.query('deleted_notes');
        for (final row in existingTombstones) {
          final id = row['id'] as String?;
          if (id != null) tombstoneIds.add(id);
        }

        if (remoteData.containsKey('deletedNotes') && remoteData['deletedNotes'] is List) {
          final cols = await allowedCols('deleted_notes');
          final batch = txn.batch();
          for (final item in remoteData['deletedNotes'] as List) {
            if (item is Map && item['id'] != null) {
              final tid = item['id'].toString();
              tombstoneIds.add(tid);
              batch.insert(
                'deleted_notes',
                filterCols(Map<String, Object?>.from(item), cols),
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          }
          await batch.commit(noResult: true);
        }
      } catch (_) {}

      final Set<String> tombstoneSmsIds = {};
      try {
        final existingTxTombstones = await txn.query('deleted_transaction_sms_ids');
        for (final row in existingTxTombstones) {
          final sid = row['smsId'] as String?;
          if (sid != null) tombstoneSmsIds.add(sid);
        }

        if (remoteData.containsKey('deletedTransactionSmsIds') && remoteData['deletedTransactionSmsIds'] is List) {
          final cols = await allowedCols('deleted_transaction_sms_ids');
          final batch = txn.batch();
          for (final item in remoteData['deletedTransactionSmsIds'] as List) {
            if (item is Map && item['smsId'] != null) {
              final sid = item['smsId'].toString();
              tombstoneSmsIds.add(sid);
              batch.insert(
                'deleted_transaction_sms_ids',
                filterCols(Map<String, Object?>.from(item), cols),
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          }
          await batch.commit(noResult: true);
        }
      } catch (_) {}

      final Set<String> tombstoneUuidIds = {};
      try {
        final existingUuidTombstones = await txn.query('deleted_transaction_uuids');
        for (final row in existingUuidTombstones) {
          final uid = row['uuid'] as String?;
          if (uid != null && uid.isNotEmpty) tombstoneUuidIds.add(uid);
        }

        if (remoteData.containsKey('deletedTransactionUuids') && remoteData['deletedTransactionUuids'] is List) {
          final cols = await allowedCols('deleted_transaction_uuids');
          final batch = txn.batch();
          for (final item in remoteData['deletedTransactionUuids'] as List) {
            if (item is Map && item['uuid'] != null) {
              final uid = item['uuid'].toString();
              if (uid.isNotEmpty) {
                tombstoneUuidIds.add(uid);
                batch.insert(
                  'deleted_transaction_uuids',
                  filterCols(Map<String, Object?>.from(item), cols),
                  conflictAlgorithm: ConflictAlgorithm.ignore,
                );
              }
            }
          }
          await batch.commit(noResult: true);
        }
      } catch (_) {}

      final Set<String> tombstonePeriodLogIds = {};
      try {
        final existingPeriodTombstones = await txn.query('deleted_period_logs');
        for (final row in existingPeriodTombstones) {
          final pid = row['id'] as String?;
          if (pid != null) tombstonePeriodLogIds.add(pid);
        }

        if (remoteData.containsKey('deletedPeriodLogs') && remoteData['deletedPeriodLogs'] is List) {
          final cols = await allowedCols('deleted_period_logs');
          final batch = txn.batch();
          for (final item in remoteData['deletedPeriodLogs'] as List) {
            if (item is Map && item['id'] != null) {
              final pid = item['id'].toString();
              tombstonePeriodLogIds.add(pid);
              batch.insert(
                'deleted_period_logs',
                filterCols(Map<String, Object?>.from(item), cols),
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          }
          await batch.commit(noResult: true);
        }
      } catch (_) {}

      // 1. Merge Notes
      final Set<String> winningNoteIds = {};
      final Set<String> losingRemoteNoteIds = {};
      if (remoteData.containsKey('notes') && remoteData['notes'] is List) {
        final allowedNoteCols = await allowedCols('notes');
        final List remoteNotes = remoteData['notes'] as List;
        final localNotesRows = await txn.query('notes');
        final Map<String, Map<String, dynamic>> localNotesMap = {};
        for (final row in localNotesRows) {
          final id = row['id'] as String?;
          if (id != null) localNotesMap[id] = Map<String, dynamic>.from(row);
        }

        final batch = txn.batch();

        for (final item in remoteNotes) {
          if (item is! Map) continue;
          final remoteRow = Map<String, Object?>.from(item)..remove('tags');
          final id = remoteRow['id'] as String?;
          if (id == null || id.isEmpty) continue;

          // Guard Rail: If this note was permanently purged (tombstoned), do not resurrect it!
          if (tombstoneIds.contains(id)) {
            if (localNotesMap.containsKey(id)) {
              batch.delete('notes', where: 'id = ?', whereArgs: [id]);
            }
            continue;
          }

          // Convert boolean attributes to integer for SQLite compatibility
          if (remoteRow['isArchived'] is bool) {
            remoteRow['isArchived'] = (remoteRow['isArchived'] as bool) ? 1 : 0;
          }
          if (remoteRow['isPinned'] is bool) {
            remoteRow['isPinned'] = (remoteRow['isPinned'] as bool) ? 1 : 0;
          }
          if (remoteRow['isLocked'] is bool) {
            remoteRow['isLocked'] = (remoteRow['isLocked'] as bool) ? 1 : 0;
          }
          if (!remoteRow.containsKey('previewText') || remoteRow['previewText'] == null) {
            final content = remoteRow['content'] as String? ?? '';
            remoteRow['previewText'] = RichTextUtils.contentToPlainText(content, maxLines: 6);
          }
          if (!remoteRow.containsKey('category') || remoteRow['category'] == null || (remoteRow['category'] as String).isEmpty) {
            remoteRow['category'] = 'Notes';
          }
          if (!remoteRow.containsKey('color') || remoteRow['color'] == null) {
            remoteRow['color'] = 0;
          }
          remoteRow['title'] ??= '';
          remoteRow['content'] ??= '';
          remoteRow['dateCreated'] ??= remoteRow['dateModified'] ?? DateTime.now().toIso8601String();
          remoteRow['dateModified'] ??= remoteRow['dateCreated'];
          remoteRow['isPinned'] ??= 0;
          remoteRow['isArchived'] ??= 0;
          remoteRow['isLocked'] ??= 0;
          if (!remoteRow.containsKey('searchText') || remoteRow['searchText'] == null) {
            final content = remoteRow['content'] as String? ?? '';
            remoteRow['searchText'] = RichTextUtils.contentToSearchText(content);
          }
          filterCols(remoteRow, allowedNoteCols);

          final localRow = localNotesMap[id];
          if (localRow == null) {
            // New remote note: insert locally
            batch.insert('notes', remoteRow, conflictAlgorithm: ConflictAlgorithm.replace);
            winningNoteIds.add(id);
            notesMerged++;
          } else {
            // Existing note on both devices: Last-Write-Wins comparison
            final localModStr = localRow['dateModified'] as String? ?? localRow['dateCreated'] as String? ?? '';
            final remoteModStr = remoteRow['dateModified'] as String? ?? remoteRow['dateCreated'] as String? ?? '';

            final localMod = DateTime.tryParse(localModStr) ?? DateTime.fromMillisecondsSinceEpoch(0);
            final remoteMod = DateTime.tryParse(remoteModStr) ?? DateTime.fromMillisecondsSinceEpoch(0);

            final localDeletedAt = localRow['deletedAt'] as String?;
            final remoteDeletedAt = remoteRow['deletedAt'] as String?;

            // If remote note was soft-deleted and local note was active
            if (remoteDeletedAt != null && localDeletedAt == null) {
              final remoteDelDate = DateTime.tryParse(remoteDeletedAt) ?? remoteMod;
              if (remoteDelDate.isAfter(localMod) ||
                  remoteDelDate.isAtSameMomentAs(localMod) ||
                  remoteMod.isAfter(localMod) ||
                  remoteMod.difference(localMod).inSeconds.abs() <= 5) {
                batch.update(
                  'notes',
                  remoteRow,
                  where: 'id = ?',
                  whereArgs: [id],
                );
                winningNoteIds.add(id);
                notesMerged++;
                continue;
              }
            }

            // If local note was soft-deleted and remote note is active:
            // Only restore local note if remote modification date is strictly AFTER local deletedAt date!
            if (localDeletedAt != null && remoteDeletedAt == null) {
              final localDelDate = DateTime.tryParse(localDeletedAt) ?? localMod;
              if (!remoteMod.isAfter(localDelDate)) {
                // Keep local note in Trash
                losingRemoteNoteIds.add(id);
                continue;
              }
            }

            final shouldUpdate = remoteMod.isAfter(localMod) ||
                (remoteMod.difference(localMod).inSeconds.abs() <= 5 &&
                    remoteRow['isArchived'] != localRow['isArchived']) ||
                (remoteMod.isAtSameMomentAs(localMod) &&
                    remoteRow['content'] != localRow['content'] &&
                    remoteRow['content'].toString().compareTo(localRow['content'].toString()) > 0);

            // Preserve a Conflict Copy when both local and remote active notes were
            // concurrently edited since the last sync baseline with differing content.
            if (localDeletedAt == null &&
                remoteDeletedAt == null &&
                effectiveBaseline != null &&
                localMod.isAfter(effectiveBaseline) &&
                remoteMod.isAfter(effectiveBaseline) &&
                remoteMod.difference(localMod).inSeconds.abs() > 5 &&
                (remoteRow['content']?.toString() ?? '') !=
                    (localRow['content']?.toString() ?? '')) {
              final Map<String, Object?> losingSource = shouldUpdate
                  ? Map<String, Object?>.from(localRow)
                  : Map<String, Object?>.from(remoteRow);
              final losingMod = shouldUpdate ? localMod : remoteMod;
              final conflictId =
                  '${id}_conflict_${losingMod.millisecondsSinceEpoch}';
              if (!localNotesMap.containsKey(conflictId)) {
                final baseTitle =
                    (losingSource['title']?.toString() ?? '').trim();
                losingSource['id'] = conflictId;
                losingSource['title'] =
                    '${baseTitle.isEmpty ? 'Untitled' : baseTitle} (Conflict Copy)';
                losingSource['dateModified'] = DateTime.now().toIso8601String();
                filterCols(losingSource, allowedNoteCols);
                batch.insert(
                  'notes',
                  losingSource,
                  conflictAlgorithm: ConflictAlgorithm.ignore,
                );
                localNotesMap[conflictId] = losingSource;
                notesMerged++;
              }
            }

            if (shouldUpdate) {
              batch.update(
                'notes',
                remoteRow,
                where: 'id = ?',
                whereArgs: [id],
              );
              winningNoteIds.add(id);
              notesMerged++;
            } else {
              losingRemoteNoteIds.add(id);
            }
          }
        }
        await batch.commit(noResult: true);
      }

      // 2. Merge Tags & Note-Tags
      if (remoteData.containsKey('tags') && remoteData['tags'] is List) {
        final allowedTagCols = await allowedCols('tags');
        final batch = txn.batch();
        for (final item in remoteData['tags'] as List) {
          if (item is Map && item['name'] != null) {
            batch.insert(
              'tags',
              filterCols(Map<String, Object?>.from(item), allowedTagCols),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
        await batch.commit(noResult: true);
      }

      if (remoteData.containsKey('noteTags') && remoteData['noteTags'] is List) {
        final allowedNtCols = await allowedCols('note_tags');
        final existingNoteRows = await txn.query('notes', columns: ['id']);
        final existingNoteIds = existingNoteRows
            .map((r) => r['id']?.toString())
            .whereType<String>()
            .toSet();
        final batch = txn.batch();
        for (final nId in winningNoteIds) {
          batch.delete('note_tags', where: 'note_id = ?', whereArgs: [nId]);
        }
        for (final item in remoteData['noteTags'] as List) {
          if (item is Map) {
            final map = filterCols(Map<String, Object?>.from(item), allowedNtCols);
            final noteId = map['note_id']?.toString();
            final tagName = map['tag_name']?.toString();
            if (noteId == null || noteId.isEmpty || tagName == null || tagName.isEmpty) {
              continue;
            }
            if (!existingNoteIds.contains(noteId) || losingRemoteNoteIds.contains(noteId)) {
              continue;
            }
            batch.insert('tags', {'name': tagName, 'color': 0xFF607D8B}, conflictAlgorithm: ConflictAlgorithm.ignore);
            batch.insert('note_tags', map, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
        await batch.commit(noResult: true);
      }

      // 3. Merge Transactions
      final Map<int, int> txRemoteIdToLocalId = {};
      final Map<String, int> txUuidToLocalId = {};
      if (remoteData.containsKey('transactions') && remoteData['transactions'] is List) {
        final allowedTxCols = await allowedCols('transactions');
        final List remoteTxList = remoteData['transactions'] as List;
        final localTxRows = await txn.query('transactions');
        final Map<String, Map<String, dynamic>> localSmsMap = {};
        final Map<String, Map<String, dynamic>> localUuidMap = {};
        final Map<String, Map<String, dynamic>> localFingerprintMap = {};

        for (final row in localTxRows) {
          final smsId = row['smsId'] as String?;
          if (smsId != null && smsId.isNotEmpty) {
            localSmsMap[smsId] = Map<String, dynamic>.from(row);
          }
          final uuid = row['uuid'] as String?;
          if (uuid != null && uuid.isNotEmpty) {
            localUuidMap[uuid] = Map<String, dynamic>.from(row);
            final lid = row['_id'];
            final int? parsedLid = lid is int ? lid : int.tryParse(lid?.toString() ?? '');
            if (parsedLid != null) {
              txUuidToLocalId[uuid] = parsedLid;
            }
          }
          final date = row['date'] as String? ?? '';
          final amt = row['amount']?.toString() ?? '';
          final desc = row['description'] as String? ?? '';
          localFingerprintMap['$date|$amt|$desc'] = Map<String, dynamic>.from(row);
        }

        for (final item in remoteTxList) {
          if (item is! Map) continue;
          final rawMap = Map<String, Object?>.from(item);
          final rawOldId = rawMap['_id'];
          final int? remoteOldId =
              rawOldId is int ? rawOldId : int.tryParse(rawOldId?.toString() ?? '');
          final remoteMap = Map<String, Object?>.from(rawMap)..remove('_id');

          if (remoteMap['isExpense'] is bool) {
            remoteMap['isExpense'] = (remoteMap['isExpense'] as bool) ? 1 : 0;
          }
          if (remoteMap['isAiRefined'] is bool) {
            remoteMap['isAiRefined'] = (remoteMap['isAiRefined'] as bool) ? 1 : 0;
          }
          if (!remoteMap.containsKey('category') || remoteMap['category'] == null) {
            remoteMap['category'] = 'Other';
          }
          filterCols(remoteMap, allowedTxCols);

          final smsId = remoteMap['smsId'] as String?;
          final uuid = remoteMap['uuid'] as String?;

          // Check if transaction matches an existing local record
          Map<String, dynamic>? localTx;
          if (smsId != null && smsId.isNotEmpty) {
            localTx = localSmsMap[smsId];
          }
          if (localTx == null && uuid != null && uuid.isNotEmpty) {
            localTx = localUuidMap[uuid];
          }
          if (localTx == null && (smsId == null || smsId.isEmpty)) {
            final date = remoteMap['date'] as String? ?? '';
            final amt = remoteMap['amount']?.toString() ?? '';
            final desc = remoteMap['description'] as String? ?? '';
            localTx = localFingerprintMap['$date|$amt|$desc'];
          }

          // Case A: SMS transaction tombstone guard
          if (smsId != null && smsId.isNotEmpty && tombstoneSmsIds.contains(smsId)) {
            if (localTx != null) {
              await txn.delete('transactions', where: 'smsId = ?', whereArgs: [smsId]);
            }
            continue;
          }

          // Case B: Manual transaction UUID tombstone guard
          if (uuid != null && uuid.isNotEmpty && tombstoneUuidIds.contains(uuid)) {
            if (localTx != null) {
              await txn.delete('transactions', where: 'uuid = ?', whereArgs: [uuid]);
            }
            continue;
          }

          if (localTx == null) {
            // New transaction: insert locally and capture assigned SQLite ID for split FK remapping
            final newId = await txn.insert(
              'transactions',
              remoteMap,
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            if (newId > 0) {
              transactionsMerged++;
              if (remoteOldId != null) {
                txRemoteIdToLocalId[remoteOldId] = newId;
              }
              if (uuid != null && uuid.isNotEmpty) {
                txUuidToLocalId[uuid] = newId;
              }
              final insertedRecord = Map<String, dynamic>.from(remoteMap)..['_id'] = newId;
              if (smsId != null && smsId.isNotEmpty) {
                localSmsMap[smsId] = insertedRecord;
              }
              if (uuid != null && uuid.isNotEmpty) {
                localUuidMap[uuid] = insertedRecord;
              }
              final date = remoteMap['date'] as String? ?? '';
              final amt = remoteMap['amount']?.toString() ?? '';
              final desc = remoteMap['description'] as String? ?? '';
              localFingerprintMap['$date|$amt|$desc'] = insertedRecord;
            }
          } else {
            // Existing transaction: Apply Last-Write-Wins (LWW) comparison
            final localIdRaw = localTx['_id'];
            final int? localId =
                localIdRaw is int ? localIdRaw : int.tryParse(localIdRaw?.toString() ?? '');
            if (localId != null) {
              if (remoteOldId != null) {
                txRemoteIdToLocalId[remoteOldId] = localId;
              }
              final effectiveUuid =
                  (uuid != null && uuid.isNotEmpty) ? uuid : localTx['uuid']?.toString();
              if (effectiveUuid != null && effectiveUuid.isNotEmpty) {
                txUuidToLocalId[effectiveUuid] = localId;
              }
            }

            final localModStr = localTx['dateModified'] as String? ?? localTx['date'] as String? ?? '';
            final remoteModStr = remoteMap['dateModified'] as String? ?? remoteMap['date'] as String? ?? '';
            final localMod = DateTime.tryParse(localModStr) ?? DateTime.fromMillisecondsSinceEpoch(0);
            final remoteMod = DateTime.tryParse(remoteModStr) ?? DateTime.fromMillisecondsSinceEpoch(0);

            final localDeletedAt = localTx['deletedAt'] as String?;
            final remoteDeletedAt = remoteMap['deletedAt'] as String?;

            // 1. Soft-delete LWW handling
            if (remoteDeletedAt != null && localDeletedAt == null) {
              final remoteDelDate = DateTime.tryParse(remoteDeletedAt) ?? remoteMod;
              if (remoteDelDate.isAfter(localMod) ||
                  remoteDelDate.isAtSameMomentAs(localMod) ||
                  remoteMod.isAfter(localMod) ||
                  remoteMod.difference(localMod).inSeconds.abs() <= 5) {
                await txn.update(
                  'transactions',
                  {'deletedAt': remoteDeletedAt, 'dateModified': remoteModStr},
                  where: '_id = ?',
                  whereArgs: [localId],
                );
                transactionsMerged++;
                continue;
              }
            }

            // If locally soft-deleted, only restore if remote edit is strictly AFTER local deletion
            if (localDeletedAt != null && remoteDeletedAt == null) {
              final localDelDate = DateTime.tryParse(localDeletedAt) ?? localMod;
              if (!remoteMod.isAfter(localDelDate)) {
                // Keep local transaction deleted
                continue;
              }
            }

            // 2. Data field LWW update with deterministic same-window tie-breaker
            final hasDiff = remoteMap['category'] != localTx['category'] ||
                remoteMap['account'] != localTx['account'] ||
                remoteMap['isAiRefined'] != localTx['isAiRefined'] ||
                remoteMap['description'] != localTx['description'] ||
                remoteMap['amount'] != localTx['amount'] ||
                remoteMap['deletedAt'] != localTx['deletedAt'];
            final remoteAi = (remoteMap['isAiRefined'] as num?)?.toInt() ?? 0;
            final localAi = (localTx['isAiRefined'] as num?)?.toInt() ?? 0;
            final remoteCat = remoteMap['category']?.toString() ?? 'Other';
            final localCat = localTx['category']?.toString() ?? 'Other';
            final withinSkew = remoteMod.difference(localMod).inSeconds.abs() <= 5;
            final remoteDigest =
                '${remoteMap['category']}|${remoteMap['account']}|${remoteMap['description']}|${remoteMap['amount']}|${remoteMap['isAiRefined']}';
            final localDigest =
                '${localTx['category']}|${localTx['account']}|${localTx['description']}|${localTx['amount']}|${localTx['isAiRefined']}';
            bool tieBreakWins = false;
            if (withinSkew && hasDiff) {
              if (remoteAi != localAi) {
                tieBreakWins = remoteAi > localAi;
              } else if (localCat == 'Other' && remoteCat != 'Other') {
                tieBreakWins = true;
              } else if (remoteCat == 'Other' && localCat != 'Other') {
                tieBreakWins = false;
              } else if (remoteMod.isAfter(localMod)) {
                tieBreakWins = true;
              } else if (remoteMod.isAtSameMomentAs(localMod)) {
                tieBreakWins = remoteDigest.compareTo(localDigest) > 0;
              }
            }
            final shouldUpdate = remoteMod.isAfter(localMod) || tieBreakWins;

            if (shouldUpdate) {
              final updatePayload = <String, Object?>{
                'amount': remoteMap['amount'],
                'description': remoteMap['description'],
                'date': remoteMap['date'],
                'isExpense': remoteMap['isExpense'],
                'category': remoteMap['category'],
                'account': remoteMap['account'],
                'isAiRefined': remoteMap['isAiRefined'],
                'deletedAt': remoteMap['deletedAt'],
                'dateModified': remoteModStr,
                if (uuid != null && uuid.isNotEmpty) 'uuid': uuid,
              };
              filterCols(updatePayload, allowedTxCols);
              await txn.update(
                'transactions',
                updatePayload,
                where: '_id = ?',
                whereArgs: [localId],
              );
              transactionsMerged++;
            }
          }
        }
      }

      // 4. Merge Category Definitions
      if (remoteData.containsKey('categoryDefinitions') && remoteData['categoryDefinitions'] is List) {
        final allowedCatCols = await allowedCols('category_definitions');
        final existingCats = await txn.query('category_definitions');
        final existingCatMap = {
          for (final c in existingCats)
            if (c['name'] != null) c['name'].toString(): c,
        };
        final batch = txn.batch();
        for (final item in remoteData['categoryDefinitions'] as List) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (map['isBuiltIn'] is bool) {
              map['isBuiltIn'] = (map['isBuiltIn'] as bool) ? 1 : 0;
            }
            filterCols(map, allowedCatCols);
            final name = map['name']?.toString();
            if (name == null || name.isEmpty) continue;
            final localCat = existingCatMap[name];
            if (localCat == null) {
              batch.insert('category_definitions', map, conflictAlgorithm: ConflictAlgorithm.ignore);
              existingCatMap[name] = map;
              categoriesMerged++;
            } else if ((localCat['isBuiltIn'] as num?)?.toInt() != 1 &&
                (localCat['keywords'] != map['keywords'] ||
                    localCat['color'] != map['color'] ||
                    localCat['iconCodePoint'] != map['iconCodePoint'])) {
              batch.update('category_definitions', map, where: 'name = ?', whereArgs: [name]);
              existingCatMap[name] = map;
              categoriesMerged++;
            }
          }
        }
        await batch.commit(noResult: true);
      }

      // 5. Merge SMS Contacts
      if (remoteData.containsKey('smsContacts') && remoteData['smsContacts'] is List) {
        final allowedSmsCols = await allowedCols('sms_contacts');
        final existingContacts = await txn.query('sms_contacts');
        final existingContactMap = {
          for (final c in existingContacts)
            if (c['id'] != null) c['id'].toString(): c,
        };
        final batch = txn.batch();
        for (final item in remoteData['smsContacts'] as List) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (map['isBuiltIn'] is bool) {
              map['isBuiltIn'] = (map['isBuiltIn'] as bool) ? 1 : 0;
            }
            if (map['isBlocked'] is bool) {
              map['isBlocked'] = (map['isBlocked'] as bool) ? 1 : 0;
            }
            filterCols(map, allowedSmsCols);
            final id = map['id']?.toString();
            if (id == null || id.isEmpty) continue;
            final localContact = existingContactMap[id];
            if (localContact == null) {
              batch.insert('sms_contacts', map, conflictAlgorithm: ConflictAlgorithm.ignore);
              existingContactMap[id] = map;
            } else if (localContact['isBlocked'] != map['isBlocked'] ||
                localContact['label'] != map['label'] ||
                localContact['senderIds'] != map['senderIds']) {
              batch.update('sms_contacts', map, where: 'id = ?', whereArgs: [id]);
              existingContactMap[id] = map;
            }
          }
        }
        await batch.commit(noResult: true);
      }

      // 6. Merge Period Logs
      if (tombstonePeriodLogIds.isNotEmpty) {
        for (final tid in tombstonePeriodLogIds) {
          await txn.delete('period_logs', where: 'id = ?', whereArgs: [tid]);
        }
      }

      if (remoteData.containsKey('periodLogs') && remoteData['periodLogs'] is List) {
        final periodColsInfo = await txn.rawQuery('PRAGMA table_info(period_logs)');
        final allowedPeriodCols = periodColsInfo.map((c) => c['name']?.toString()).whereType<String>().toSet();
        final localLogs = await txn.query('period_logs');
        final localLogMap = {
          for (final l in localLogs)
            if (l['id'] != null) l['id'].toString(): l,
        };
        final batch = txn.batch();
        for (final item in remoteData['periodLogs'] as List) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (allowedPeriodCols.isNotEmpty) {
              map.removeWhere((k, _) => !allowedPeriodCols.contains(k));
            }
            final logId = map['id']?.toString();
            if (logId != null && tombstonePeriodLogIds.contains(logId)) {
              continue; // Skip resurrecting deleted period log
            }
            final local = logId != null ? localLogMap[logId] : null;
            if (local == null) {
              batch.insert('period_logs', map, conflictAlgorithm: ConflictAlgorithm.replace);
              periodLogsMerged++;
            } else {
              final localModStr = local['dateModified']?.toString() ??
                  local['updatedAt']?.toString() ??
                  local['endDate']?.toString() ??
                  local['startDate']?.toString() ??
                  '';
              final remoteModStr = map['dateModified']?.toString() ??
                  map['updatedAt']?.toString() ??
                  map['endDate']?.toString() ??
                  map['startDate']?.toString() ??
                  '';
              final localMod = DateTime.tryParse(localModStr) ?? DateTime.fromMillisecondsSinceEpoch(0);
              final remoteMod = DateTime.tryParse(remoteModStr) ?? DateTime.fromMillisecondsSinceEpoch(0);
              if (remoteMod.isAfter(localMod)) {
                batch.update('period_logs', map, where: 'id = ?', whereArgs: [logId]);
                periodLogsMerged++;
              }
            }
          }
        }
        await batch.commit(noResult: true);
      }

      // 7. Merge Recurring Rules
      if (remoteData.containsKey('recurringRules') && remoteData['recurringRules'] is List) {
        final allowedRuleCols = await allowedCols('recurring_rules');
        final localRules = await txn.query('recurring_rules');
        final localRuleMap = {
          for (final r in localRules)
            if (r['id'] != null) r['id'].toString(): r,
        };
        final batch = txn.batch();
        for (final item in remoteData['recurringRules'] as List) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (map['isExpense'] is bool) {
              map['isExpense'] = (map['isExpense'] as bool) ? 1 : 0;
            }
            filterCols(map, allowedRuleCols);
            final idKey = map['id']?.toString();
            final local = idKey != null ? localRuleMap[idKey] : null;
            if (local == null) {
              batch.insert('recurring_rules', map, conflictAlgorithm: ConflictAlgorithm.replace);
            } else {
              final localUpdated = DateTime.tryParse(local['updatedAt']?.toString() ?? '');
              final remoteUpdated = DateTime.tryParse(map['updatedAt']?.toString() ?? '');
              final localNextDue = DateTime.tryParse(local['nextDue']?.toString() ?? '');
              final remoteNextDue = DateTime.tryParse(map['nextDue']?.toString() ?? '');
              final laterNextDue = (localNextDue != null &&
                      (remoteNextDue == null || localNextDue.isAfter(remoteNextDue)))
                  ? local['nextDue']
                  : map['nextDue'];

              if (localUpdated != null &&
                  (remoteUpdated == null || localUpdated.isAfter(remoteUpdated))) {
                if (laterNextDue != local['nextDue'] && idKey != null) {
                  batch.update(
                    'recurring_rules',
                    {'nextDue': laterNextDue},
                    where: 'id = ?',
                    whereArgs: [idKey],
                  );
                }
              } else {
                map['nextDue'] = laterNextDue;
                batch.insert('recurring_rules', map, conflictAlgorithm: ConflictAlgorithm.replace);
              }
            }
          }
        }
        await batch.commit(noResult: true);
      }

      // 8. Merge Split Bills, Participants & Contacts
      if (remoteData.containsKey('splitBills') && remoteData['splitBills'] is List) {
        final allowedBillCols = await allowedCols('split_bills');
        final localBills = await txn.query('split_bills');
        final localBillMap = {for (final b in localBills) b['id'] as String: b};
        final batch = txn.batch();
        for (final item in remoteData['splitBills'] as List) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (map['isPayerUser'] is bool) {
              map['isPayerUser'] = (map['isPayerUser'] as bool) ? 1 : 0;
            }
            final rawTxId = map['transactionId'];
            final int? oldTxId =
                rawTxId is int ? rawTxId : int.tryParse(rawTxId?.toString() ?? '');
            final txUuid = map['transactionUuid']?.toString();
            final remappedTxId =
                (txUuid != null && txUuid.isNotEmpty ? txUuidToLocalId[txUuid] : null) ??
                (oldTxId != null ? txRemoteIdToLocalId[oldTxId] : null);
            map['transactionId'] = remappedTxId;
            filterCols(map, allowedBillCols);

            final id = map['id']?.toString();
            if (id == null || id.isEmpty) continue;

            final local = localBillMap[id];
            if (local == null) {
              batch.insert('split_bills', map, conflictAlgorithm: ConflictAlgorithm.replace);
              localBillMap[id] = map;
              splitBillsMerged++;
            } else {
              if (map['transactionId'] == null &&
                  local['transactionId'] != null &&
                  map['isPayerUser'] == local['isPayerUser'] &&
                  (txUuid == null || txUuid == local['transactionUuid']?.toString())) {
                map['transactionId'] = local['transactionId'];
              }
              final localDeleted = local['deletedAt'] as String?;
              final remoteDeleted = map['deletedAt'] as String?;
              final localUpdated = DateTime.tryParse(
                local['updatedAt']?.toString() ?? local['dateModified']?.toString() ?? '',
              );
              final remoteUpdated = DateTime.tryParse(
                map['updatedAt']?.toString() ?? map['dateModified']?.toString() ?? '',
              );

              if (localDeleted != null && remoteDeleted == null) {
                final localDelDate = DateTime.tryParse(localDeleted);
                if (remoteUpdated != null &&
                    localDelDate != null &&
                    remoteUpdated.isAfter(localDelDate)) {
                  batch.update('split_bills', map, where: 'id = ?', whereArgs: [id]);
                  splitBillsMerged++;
                }
                continue;
              } else if (remoteDeleted != null && localDeleted == null) {
                final remoteDelDate = DateTime.tryParse(remoteDeleted);
                if (localUpdated != null &&
                    remoteDelDate != null &&
                    localUpdated.isAfter(remoteDelDate)) {
                  continue;
                }
                batch.update(
                  'split_bills',
                  {
                    'deletedAt': remoteDeleted,
                    if (map.containsKey('updatedAt')) 'updatedAt': map['updatedAt'],
                  },
                  where: 'id = ?',
                  whereArgs: [id],
                );
                splitBillsMerged++;
              } else {
                final localMod = localUpdated ??
                    DateTime.tryParse(local['createdAt']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                final remoteMod = remoteUpdated ??
                    DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                final remoteIsNewerOrSameWindow = remoteMod.isAfter(localMod) ||
                    remoteMod.difference(localMod).inSeconds.abs() <= 5;
                const statusRank = {'unsettled': 0, 'partial': 1, 'settled': 2};
                final localRank = statusRank[local['status']?.toString() ?? 'unsettled'] ?? 0;
                final remoteRank = statusRank[map['status']?.toString() ?? 'unsettled'] ?? 0;
                if (!remoteIsNewerOrSameWindow) {
                  if (remoteRank > localRank) {
                    batch.update('split_bills', {'status': map['status']}, where: 'id = ?', whereArgs: [id]);
                    splitBillsMerged++;
                  }
                  continue;
                }
                if (localRank > remoteRank &&
                    (remoteUpdated == null || localUpdated == null || !remoteUpdated.isAfter(localUpdated))) {
                  map['status'] = local['status'];
                }
                batch.update('split_bills', map, where: 'id = ?', whereArgs: [id]);
                splitBillsMerged++;
              }
            }
          }
        }
        await batch.commit(noResult: true);
      }
      if (remoteData.containsKey('splitParticipants') && remoteData['splitParticipants'] is List) {
        final allowedPartCols = await allowedCols('split_participants');
        final existingBillRows = await txn.query('split_bills', columns: ['id']);
        final existingBillIds = existingBillRows
            .map((r) => r['id']?.toString())
            .whereType<String>()
            .toSet();
        final localParticipants = await txn.query('split_participants');
        final localPartMap = {for (final p in localParticipants) p['id'] as String: p};
        final batch = txn.batch();
        for (final item in remoteData['splitParticipants'] as List) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (map['hasPaid'] is bool) {
              map['hasPaid'] = (map['hasPaid'] as bool) ? 1 : 0;
            }
            final rawSettleId = map['settlementTransactionId'];
            final int? oldSettleId =
                rawSettleId is int ? rawSettleId : int.tryParse(rawSettleId?.toString() ?? '');
            final settleUuid = map['settlementTransactionUuid']?.toString();
            final remappedSettleId =
                (settleUuid != null && settleUuid.isNotEmpty ? txUuidToLocalId[settleUuid] : null) ??
                (oldSettleId != null ? txRemoteIdToLocalId[oldSettleId] : null);
            map['settlementTransactionId'] = remappedSettleId;
            filterCols(map, allowedPartCols);

            final id = map['id']?.toString();
            final billId = map['billId']?.toString();
            if (id == null || id.isEmpty || billId == null || billId.isEmpty) continue;
            if (!existingBillIds.contains(billId)) continue;

            final local = localPartMap[id];
            if (local == null) {
              batch.insert('split_participants', map, conflictAlgorithm: ConflictAlgorithm.replace);
            } else {
              if (map['settlementTransactionId'] == null &&
                  local['settlementTransactionId'] != null &&
                  (map['hasPaid'] as num?)?.toInt() == 1 &&
                  (settleUuid == null || settleUuid == local['settlementTransactionUuid']?.toString())) {
                map['settlementTransactionId'] = local['settlementTransactionId'];
              }
              final localUpdated = DateTime.tryParse(local['updatedAt']?.toString() ?? '');
              final remoteUpdated = DateTime.tryParse(map['updatedAt']?.toString() ?? '');
              final localPaid = (local['hasPaid'] as num?)?.toInt() == 1;
              final remotePaid = (map['hasPaid'] as num?)?.toInt() == 1;

              if (localUpdated != null && remoteUpdated != null) {
                if (remoteUpdated.isAfter(localUpdated)) {
                  batch.update('split_participants', map, where: 'id = ?', whereArgs: [id]);
                } else if (remoteUpdated.isAtSameMomentAs(localUpdated) && remotePaid && !localPaid) {
                  batch.update('split_participants', map, where: 'id = ?', whereArgs: [id]);
                }
              } else if (remoteUpdated != null && localUpdated == null) {
                batch.update('split_participants', map, where: 'id = ?', whereArgs: [id]);
              } else {
                if (remotePaid && !localPaid) {
                  batch.update('split_participants', map, where: 'id = ?', whereArgs: [id]);
                } else if (!remotePaid && localPaid) {
                  continue;
                } else {
                  batch.update('split_participants', map, where: 'id = ?', whereArgs: [id]);
                }
              }
            }
          }
        }
        await batch.commit(noResult: true);
      }
      if (remoteData.containsKey('splitContacts') && remoteData['splitContacts'] is List) {
        final allowedContactCols = await allowedCols('split_contacts');
        final existingContacts = await txn.query('split_contacts');
        final existingMap = {
          for (final c in existingContacts)
            if (c['name'] != null) c['name'].toString().trim().toLowerCase(): c,
        };
        final batch = txn.batch();
        for (final item in remoteData['splitContacts'] as List) {
          if (item is Map) {
            final map = filterCols(Map<String, Object?>.from(item), allowedContactCols);
            final nameKey = map['name']?.toString().trim().toLowerCase();
            if (nameKey == null || nameKey.isEmpty) continue;
            final local = existingMap[nameKey];
            if (local != null) {
              if ((map['phoneNumber'] == null || map['phoneNumber'].toString().trim().isEmpty) &&
                  local['phoneNumber'] != null) {
                map['phoneNumber'] = local['phoneNumber'];
              }
              map['colorValue'] ??= local['colorValue'];
              final localName = local['name']?.toString();
              if (localName != null) {
                batch.update('split_contacts', map, where: 'name = ?', whereArgs: [localName]);
              }
            } else {
              batch.insert('split_contacts', map, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
        await batch.commit(noResult: true);
      }
      // 9. Merge Savings Goals
      final savingsList = remoteData['savingsGoals'] ?? remoteData['savings_goals'];
      if (savingsList is List) {
        final allowedGoalCols = await allowedCols('savings_goals');
        final localGoals = await txn.query('savings_goals');
        final localGoalMap = {for (final g in localGoals) g['id'] as String: g};
        final batch = txn.batch();
        for (final item in savingsList) {
          if (item is Map) {
            final map = Map<String, Object?>.from(item);
            if (map['isCompleted'] is bool) {
              map['isCompleted'] = (map['isCompleted'] as bool) ? 1 : 0;
            }
            map['createdAt'] ??= DateTime.now().toIso8601String();
            filterCols(map, allowedGoalCols);
            final id = map['id'] as String?;
            if (id == null) continue;

            final local = localGoalMap[id];
            if (local == null) {
              batch.insert('savings_goals', map, conflictAlgorithm: ConflictAlgorithm.replace);
              savingsGoalsMerged++;
            } else {
              final localDeleted = local['deletedAt'] as String?;
              final remoteDeleted = map['deletedAt'] as String?;
              final localUpdated = DateTime.tryParse(
                local['updatedAt']?.toString() ?? local['dateModified']?.toString() ?? '',
              );
              final remoteUpdated = DateTime.tryParse(
                map['updatedAt']?.toString() ?? map['dateModified']?.toString() ?? '',
              );

              if (localDeleted != null && remoteDeleted == null) {
                final localDelDate = DateTime.tryParse(localDeleted);
                if (remoteUpdated != null &&
                    localDelDate != null &&
                    remoteUpdated.isAfter(localDelDate)) {
                  batch.update('savings_goals', map, where: 'id = ?', whereArgs: [id]);
                  savingsGoalsMerged++;
                }
                continue;
              } else if (remoteDeleted != null && localDeleted == null) {
                final remoteDelDate = DateTime.tryParse(remoteDeleted);
                if (localUpdated != null &&
                    remoteDelDate != null &&
                    localUpdated.isAfter(remoteDelDate)) {
                  continue;
                }
                batch.update(
                  'savings_goals',
                  {
                    'deletedAt': remoteDeleted,
                    if (map.containsKey('updatedAt')) 'updatedAt': map['updatedAt'],
                  },
                  where: 'id = ?',
                  whereArgs: [id],
                );
                savingsGoalsMerged++;
              } else {
                final localMod = localUpdated ??
                    DateTime.tryParse(local['completedAt']?.toString() ?? '') ??
                    DateTime.tryParse(local['createdAt']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                final remoteMod = remoteUpdated ??
                    DateTime.tryParse(map['completedAt']?.toString() ?? '') ??
                    DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                final remoteIsNewerOrSameWindow = remoteMod.isAfter(localMod) ||
                    remoteMod.difference(localMod).inSeconds.abs() <= 5;
                final localCompleted = (local['isCompleted'] as num?)?.toInt() == 1;
                final remoteCompleted = (map['isCompleted'] as num?)?.toInt() == 1;
                if (!remoteIsNewerOrSameWindow) {
                  if (!localCompleted && remoteCompleted) {
                    batch.update(
                      'savings_goals',
                      {'isCompleted': 1, 'completedAt': map['completedAt']},
                      where: 'id = ?',
                      whereArgs: [id],
                    );
                    savingsGoalsMerged++;
                  }
                  continue;
                }
                if (localCompleted && !remoteCompleted &&
                    (remoteUpdated == null || localUpdated == null || !remoteUpdated.isAfter(localUpdated))) {
                  map['isCompleted'] = 1;
                  map['completedAt'] ??= local['completedAt'];
                }
                batch.update('savings_goals', map, where: 'id = ?', whereArgs: [id]);
                savingsGoalsMerged++;
              }
            }
          }
        }
        await batch.commit(noResult: true);
      }

      // 10. Merge Folders (v29)
      final foldersList = remoteData['folders'];
      if (foldersList is List) {
        try {
          final allowedFolderCols = await allowedCols('folders');
          final localFolders = await txn.query('folders');
          final localFolderMap = {
            for (final f in localFolders)
              if (f['name'] != null) f['name'].toString(): f,
          };
          final batch = txn.batch();
          for (final item in foldersList) {
            if (item is! Map) continue;
            final map = filterCols(Map<String, Object?>.from(item), allowedFolderCols);
            final name = map['name']?.toString();
            if (name == null || name.isEmpty) continue;
            final local = localFolderMap[name];
            if (local == null) {
              map['createdAt'] ??= DateTime.now().toIso8601String();
              batch.insert('folders', map, conflictAlgorithm: ConflictAlgorithm.replace);
              foldersMerged++;
            } else {
              final localMod = DateTime.tryParse(local['updatedAt']?.toString() ?? local['createdAt']?.toString() ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              final remoteMod = DateTime.tryParse(map['updatedAt']?.toString() ?? map['createdAt']?.toString() ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              if (remoteMod.isAfter(localMod) || remoteMod.difference(localMod).inSeconds.abs() <= 5) {
                batch.update('folders', map, where: 'name = ?', whereArgs: [name]);
                foldersMerged++;
              }
            }
          }
          await batch.commit(noResult: true);
        } catch (_) {}
      }

      // 11. Merge Note Templates (v29)
      final templatesList = remoteData['noteTemplates'] ?? remoteData['note_templates'];
      if (templatesList is List) {
        try {
          final allowedTplCols = await allowedCols('note_templates');
          final localTpls = await txn.query('note_templates');
          final localTplMap = {
            for (final t in localTpls)
              if (t['id'] != null) t['id'].toString(): t,
          };
          final batch = txn.batch();
          for (final item in templatesList) {
            if (item is! Map) continue;
            final map = filterCols(Map<String, Object?>.from(item), allowedTplCols);
            final id = map['id']?.toString();
            if (id == null || id.isEmpty) continue;
            final local = localTplMap[id];
            if (local == null) {
              map['createdAt'] ??= DateTime.now().toIso8601String();
              batch.insert('note_templates', map, conflictAlgorithm: ConflictAlgorithm.replace);
              noteTemplatesMerged++;
            } else {
              final localMod = DateTime.tryParse(local['updatedAt']?.toString() ?? local['createdAt']?.toString() ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              final remoteMod = DateTime.tryParse(map['updatedAt']?.toString() ?? map['createdAt']?.toString() ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              if (remoteMod.isAfter(localMod) || remoteMod.difference(localMod).inSeconds.abs() <= 5) {
                batch.update('note_templates', map, where: 'id = ?', whereArgs: [id]);
                noteTemplatesMerged++;
              }
            }
          }
          await batch.commit(noResult: true);
        } catch (_) {}
      }

      // 12. Merge Daily Health Logs (v29)
      final dailyHealthList = remoteData['dailyHealthLogs'] ?? remoteData['daily_health_logs'];
      if (dailyHealthList is List) {
        try {
          final allowedHealthCols = await allowedCols('daily_health_logs');
          final localLogs = await txn.query('daily_health_logs');
          final localLogMap = {
            for (final l in localLogs)
              if (l['dateKey'] != null) l['dateKey'].toString(): l,
          };
          final batch = txn.batch();
          for (final item in dailyHealthList) {
            if (item is! Map) continue;
            final map = filterCols(Map<String, Object?>.from(item), allowedHealthCols);
            final dateKey = map['dateKey']?.toString();
            if (dateKey == null || dateKey.isEmpty) continue;
            final local = localLogMap[dateKey];
            if (local == null) {
              map['updatedAt'] ??= DateTime.now().toIso8601String();
              batch.insert('daily_health_logs', map, conflictAlgorithm: ConflictAlgorithm.replace);
              dailyHealthLogsMerged++;
            } else {
              final localMod = DateTime.tryParse(local['updatedAt']?.toString() ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              final remoteMod = DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              if (remoteMod.isAfter(localMod) || remoteMod.difference(localMod).inSeconds.abs() <= 5) {
                batch.update('daily_health_logs', map, where: 'dateKey = ?', whereArgs: [dateKey]);
                dailyHealthLogsMerged++;
              }
            }
          }
          await batch.commit(noResult: true);
        } catch (_) {}
      }
    });

    if (categoriesMerged > 0) {
      try {
        await TransactionCategory.reload();
      } catch (_) {}
    }

    if (remoteData.containsKey('smsContacts')) {
      try {
        await SmsService.reloadSmsContacts();
      } catch (_) {}
    }

    if (periodLogsMerged > 0) {
      try {
        await NotificationService.schedulePeriodNotifications();
      } catch (_) {}
    }

    if (notesMerged > 0) {
      try {
        await WidgetHelper.updateTodoWidgetData();
      } catch (_) {}
    }

    if (transactionsMerged > 0) {
      try {
        await WidgetHelper.updateWidgetData();
      } catch (_) {}
    }

    return SyncMergeResult(
      notesMerged: notesMerged,
      transactionsMerged: transactionsMerged,
      periodLogsMerged: periodLogsMerged,
      categoriesMerged: categoriesMerged,
      splitBillsMerged: splitBillsMerged,
      savingsGoalsMerged: savingsGoalsMerged,
      foldersMerged: foldersMerged,
      noteTemplatesMerged: noteTemplatesMerged,
      dailyHealthLogsMerged: dailyHealthLogsMerged,
    );
  }
}
