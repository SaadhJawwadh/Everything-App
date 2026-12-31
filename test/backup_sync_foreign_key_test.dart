import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/services/backup_service.dart';
import 'package:note_taking_app/services/p2p_sync_service.dart';
import 'package:note_taking_app/services/sync_merge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });

  group('Backup & Sync Foreign Key Integrity (PRAGMA foreign_keys = ON)', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseHelper.instance.createTestDatabase(db);
      await db.rawQuery('PRAGMA foreign_keys = ON;');
      final fkCheck = await db.rawQuery('PRAGMA foreign_keys;');
      expect(fkCheck.first.values.first, 1);
      DatabaseHelper.setMockDatabase(db);
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('mergeRemoteData and merge-mode restore ignore noteTags for locally tombstoned notes', () async {
      final now = DateTime.now().toIso8601String();
      await db.insert('deleted_notes', {
        'id': 'note_purged',
        'deletedAt': now,
      });

      final payload = {
        'notes': [
          {
            'id': 'note_purged',
            'title': 'Deleted Note',
            'content': 'Should stay deleted',
            'dateCreated': now,
            'dateModified': now,
            'color': 0,
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
          {
            'id': 'note_active',
            'title': 'Active Note',
            'content': 'Should be kept',
            'dateCreated': now,
            'dateModified': now,
            'color': 0,
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
        'tags': [
          {'name': 'Work', 'color': 0xFF607D8B},
          {'name': 'Keep', 'color': 0xFF607D8B},
        ],
        'noteTags': [
          {'note_id': 'note_purged', 'tag_name': 'Work'},
          {'note_id': 'note_active', 'tag_name': 'Keep'},
        ],
      };

      await SyncMergeService.instance.mergeRemoteData(payload);

      expect(await db.query('notes', where: 'id = ?', whereArgs: ['note_purged']), isEmpty);
      expect(await db.query('note_tags', where: 'note_id = ?', whereArgs: ['note_purged']), isEmpty);
      expect(await db.query('notes', where: 'id = ?', whereArgs: ['note_active']), hasLength(1));
      final activeTags = await db.query('note_tags', where: 'note_id = ?', whereArgs: ['note_active']);
      expect(activeTags.map((r) => r['tag_name']), ['Keep']);

      await BackupService.restoreFromBackupData(payload, mergeMode: true);
      expect(await db.query('notes', where: 'id = ?', whereArgs: ['note_purged']), isEmpty);
      expect(await db.query('note_tags', where: 'note_id = ?', whereArgs: ['note_purged']), isEmpty);
      final activeTagsAfterBackup = await db.query('note_tags', where: 'note_id = ?', whereArgs: ['note_active']);
      expect(activeTagsAfterBackup.map((r) => r['tag_name']), ['Keep']);
    });

    test('mergeRemoteData skips noteTags for remote tombstones, orphaned noteTags/splitParticipants, and null/empty IDs', () async {
      final now = DateTime.now().toIso8601String();
      await db.insert('notes', {
        'id': 'note_remote_killed',
        'title': 'Will be purged',
        'content': 'Old',
        'dateCreated': now,
        'dateModified': now,
        'color': 0,
        'isPinned': 0,
        'isArchived': 0,
        'isLocked': 0,
        'category': 'Notes',
      });

      final payload = {
        'deletedNotes': [
          {'id': 'note_remote_killed', 'deletedAt': now},
        ],
        'notes': [
          {
            'id': 'note_remote_killed',
            'title': 'Will be purged',
            'content': 'Old',
            'dateCreated': now,
            'dateModified': now,
            'color': 0,
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
          {
            'id': 'note_valid',
            'title': 'Valid',
            'content': 'Content',
            'dateCreated': now,
            'dateModified': now,
            'color': 0,
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
        'noteTags': [
          {'note_id': 'note_remote_killed', 'tag_name': 'Ghost'},
          {'note_id': 'note_missing', 'tag_name': 'Orphan'},
          {'note_id': '', 'tag_name': 'EmptyNote'},
          {'note_id': null, 'tag_name': 'NullNote'},
          {'note_id': 'note_valid', 'tag_name': ''},
          {'note_id': 'note_valid', 'tag_name': null},
          {'note_id': 'note_valid', 'tag_name': 'Real'},
        ],
        'splitBills': [
          {
            'id': 'bill_valid',
            'title': 'Dinner',
            'totalAmount': 100.0,
            'payerName': 'You',
            'isPayerUser': 1,
            'date': now,
            'status': 'unsettled',
          },
        ],
        'splitParticipants': [
          {
            'id': 'part_orphan',
            'billId': 'bill_missing',
            'contactName': 'Ghost',
            'shareAmount': 50.0,
            'hasPaid': 0,
          },
          {
            'id': '',
            'billId': 'bill_valid',
            'contactName': 'EmptyId',
            'shareAmount': 10.0,
            'hasPaid': 0,
          },
          {
            'id': 'part_empty_bill',
            'billId': '',
            'contactName': 'EmptyBill',
            'shareAmount': 10.0,
            'hasPaid': 0,
          },
          {
            'id': 'part_valid',
            'billId': 'bill_valid',
            'contactName': 'Sam',
            'shareAmount': 50.0,
            'hasPaid': 0,
          },
        ],
      };

      await SyncMergeService.instance.mergeRemoteData(payload);

      expect(await db.query('notes', where: 'id = ?', whereArgs: ['note_remote_killed']), isEmpty);
      expect(await db.query('note_tags'), hasLength(1));
      expect((await db.query('note_tags')).first['tag_name'], 'Real');

      final participants = await db.query('split_participants');
      expect(participants, hasLength(1));
      expect(participants.first['id'], 'part_valid');
    });

    test('mergeRemoteData does not resurrect stale tags on newer local notes', () async {
      final older = DateTime(2026, 1, 1, 10, 0).toIso8601String();
      final newer = DateTime(2026, 1, 2, 10, 0).toIso8601String();

      await db.insert('notes', {
        'id': 'note_lww',
        'title': 'Newer Local',
        'content': 'Local removed stale tag',
        'dateCreated': older,
        'dateModified': newer,
        'color': 0,
        'isPinned': 0,
        'isArchived': 0,
        'isLocked': 0,
        'category': 'Notes',
      });
      await db.insert('tags', {'name': 'current', 'color': 0xFF607D8B});
      await db.insert('note_tags', {'note_id': 'note_lww', 'tag_name': 'current'});

      await SyncMergeService.instance.mergeRemoteData({
        'notes': [
          {
            'id': 'note_lww',
            'title': 'Older Remote',
            'content': 'Had stale tag',
            'dateCreated': older,
            'dateModified': older,
            'color': 0,
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
        'noteTags': [
          {'note_id': 'note_lww', 'tag_name': 'stale'},
        ],
      });

      final tags = await db.query('note_tags', where: 'note_id = ?', whereArgs: ['note_lww']);
      expect(tags.map((r) => r['tag_name']), ['current']);
    });

    test('restoreFromBackupData Replace All clears old note_versions and skips orphaned child rows', () async {
      final now = DateTime.now().toIso8601String();

      await db.insert('notes', {
        'id': 'old_note',
        'title': 'Old Note',
        'content': 'Old',
        'dateCreated': now,
        'dateModified': now,
        'color': 0,
        'isPinned': 0,
        'isArchived': 0,
        'isLocked': 0,
        'category': 'Notes',
      });
      await db.insert('tags', {'name': 'old_tag', 'color': 0xFF607D8B});
      await db.insert('note_tags', {'note_id': 'old_note', 'tag_name': 'old_tag'});
      await db.insert('note_versions', {
        'id': 'ver_old_1',
        'noteId': 'old_note',
        'title': 'Old Note v1',
        'content': 'Old v1',
        'savedAt': now,
      });
      await db.insert('split_bills', {
        'id': 'old_bill',
        'title': 'Old Bill',
        'totalAmount': 20.0,
        'payerName': 'You',
        'isPayerUser': 1,
        'date': now,
        'status': 'unsettled',
      });
      await db.insert('split_participants', {
        'id': 'old_part',
        'billId': 'old_bill',
        'contactName': 'Alex',
        'shareAmount': 10.0,
        'hasPaid': 0,
      });

      await BackupService.restoreFromBackupData({
        'notes': [
          {
            'id': 'new_note',
            'title': 'New Note',
            'content': 'Restored',
            'dateCreated': now,
            'dateModified': now,
            'color': 0,
            'isPinned': 0,
            'isArchived': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
        'tags': [
          {'name': 'kept_tag', 'color': 0xFF607D8B},
        ],
        'noteTags': [
          {'note_id': 'new_note', 'tag_name': 'kept_tag'},
          {'note_id': 'missing_note', 'tag_name': 'orphan_tag'},
        ],
        'splitBills': [
          {
            'id': 'new_bill',
            'title': 'New Bill',
            'totalAmount': 40.0,
            'payerName': 'You',
            'isPayerUser': 1,
            'date': now,
            'status': 'unsettled',
          },
        ],
        'splitParticipants': [
          {
            'id': 'new_part',
            'billId': 'new_bill',
            'contactName': 'Ben',
            'shareAmount': 20.0,
            'hasPaid': 0,
          },
          {
            'id': 'orphan_part',
            'billId': 'missing_bill',
            'contactName': 'Ghost',
            'shareAmount': 20.0,
            'hasPaid': 0,
          },
        ],
      });

      expect(await db.query('note_versions'), isEmpty);
      expect((await db.query('notes')).map((r) => r['id']), ['new_note']);
      expect((await db.query('note_tags')).map((r) => r['note_id']), ['new_note']);
      expect((await db.query('split_bills')).map((r) => r['id']), ['new_bill']);
      expect((await db.query('split_participants')).map((r) => r['id']), ['new_part']);
    });

    test('generateBackupJson filters out legacy orphaned note_tags and split_participants', () async {
      final now = DateTime.now().toIso8601String();
      await db.insert('notes', {
        'id': 'valid_note',
        'title': 'Valid',
        'content': 'Content',
        'dateCreated': now,
        'dateModified': now,
        'color': 0,
        'isPinned': 0,
        'isArchived': 0,
        'isLocked': 0,
        'category': 'Notes',
      });
      await db.insert('tags', {'name': 'valid_tag', 'color': 0xFF607D8B});
      await db.insert('note_tags', {'note_id': 'valid_note', 'tag_name': 'valid_tag'});
      await db.insert('split_bills', {
        'id': 'valid_bill',
        'title': 'Valid Bill',
        'totalAmount': 50.0,
        'payerName': 'You',
        'isPayerUser': 1,
        'date': now,
        'status': 'unsettled',
      });
      await db.insert('split_participants', {
        'id': 'valid_part',
        'billId': 'valid_bill',
        'contactName': 'Maya',
        'shareAmount': 25.0,
        'hasPaid': 0,
      });

      // Inject legacy orphan rows with foreign_keys temporarily disabled
      await db.rawQuery('PRAGMA foreign_keys = OFF;');
      await db.insert('note_tags', {'note_id': 'ghost_note', 'tag_name': 'orphan_tag'});
      await db.insert('split_participants', {
        'id': 'orphan_part',
        'billId': 'ghost_bill',
        'contactName': 'Ghost',
        'shareAmount': 25.0,
        'hasPaid': 0,
      });
      await db.rawQuery('PRAGMA foreign_keys = ON;');

      final rawJson = await generateBackupJson();
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;

      final exportedNoteTags = (decoded['noteTags'] as List).cast<Map<String, dynamic>>();
      expect(exportedNoteTags, hasLength(1));
      expect(exportedNoteTags.first['note_id'], 'valid_note');

      final exportedParts = (decoded['splitParticipants'] as List).cast<Map<String, dynamic>>();
      expect(exportedParts, hasLength(1));
      expect(exportedParts.first['id'], 'valid_part');
    });

    test('filterPayloadByScopes removes deletedNotes, tags, categoryDefinitions, and smsContacts', () {
      final raw = jsonEncode({
        'notes': [],
        'tags': [],
        'noteTags': [],
        'deletedNotes': [],
        'folders': [],
        'noteTemplates': [],
        'transactions': [],
        'categoryDefinitions': [],
        'smsContacts': [],
        'recurringRules': [],
        'splitBills': [],
        'splitParticipants': [],
        'splitContacts': [],
        'savingsGoals': [],
        'deletedTransactionSmsIds': [],
        'deletedTransactionUuids': [],
        'periodLogs': [],
        'deletedPeriodLogs': [],
        'dailyHealthLogs': [],
      });

      final noNotes = jsonDecode(
        P2pSyncService.filterPayloadByScopes(
          raw,
          syncNotes: false,
          syncFinances: true,
          syncHealth: true,
        ),
      ) as Map<String, dynamic>;
      expect(noNotes.containsKey('notes'), isFalse);
      expect(noNotes.containsKey('tags'), isFalse);
      expect(noNotes.containsKey('noteTags'), isFalse);
      expect(noNotes.containsKey('deletedNotes'), isFalse);
      expect(noNotes.containsKey('categoryDefinitions'), isTrue);
      expect(noNotes.containsKey('smsContacts'), isTrue);

      final noFinances = jsonDecode(
        P2pSyncService.filterPayloadByScopes(
          raw,
          syncNotes: true,
          syncFinances: false,
          syncHealth: true,
        ),
      ) as Map<String, dynamic>;
      expect(noFinances.containsKey('notes'), isTrue);
      expect(noFinances.containsKey('tags'), isTrue);
      expect(noFinances.containsKey('deletedNotes'), isTrue);
      expect(noFinances.containsKey('categoryDefinitions'), isFalse);
      expect(noFinances.containsKey('smsContacts'), isFalse);
      expect(noFinances.containsKey('transactions'), isFalse);
    });
  });
}
