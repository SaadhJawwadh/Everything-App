import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/data/database_helper.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/data/period_log_model.dart';
import 'package:note_taking_app/features/health/data/models/daily_health_log_model.dart';
import 'package:note_taking_app/features/health/data/period_repository.dart';
import 'package:note_taking_app/features/health/providers/period_tracker_provider.dart';
import 'package:note_taking_app/features/notes/data/note_repository.dart';
import 'package:note_taking_app/services/backup_service.dart';
import 'package:note_taking_app/services/p2p_sync_service.dart';
import 'package:note_taking_app/services/p2p_web_companion.dart';
import 'package:note_taking_app/services/sync_merge_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('v4_phase4_test_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => tempDir.path);
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Phase 4 - Health Journal, Web Companion 2.0, Sync Conflicts & Backups', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseHelper.instance.createTestDatabase(db);
      DatabaseHelper.setMockDatabase(db);
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('DailyHealthLog SQLite CRUD + PeriodTrackerProvider 4-cycle projections, stopOngoingPeriodOn & correlations', () async {
      final now = DateTime.now();
      final today = DateTime.utc(now.year, now.month, now.day);
      final p1Start = today.subtract(const Duration(days: 60));
      final p2Start = today.subtract(const Duration(days: 30));
      final p3Start = today.subtract(const Duration(days: 2));

      await PeriodRepository.instance.createPeriodLog(
        PeriodLog(
          id: 'p1',
          startDate: p1Start,
          endDate: p1Start.add(const Duration(days: 2)),
          intensity: 'Medium',
          symptoms: const ['Cramps'],
        ),
      );
      await PeriodRepository.instance.createPeriodLog(
        PeriodLog(
          id: 'p2',
          startDate: p2Start,
          endDate: p2Start.add(const Duration(days: 2)),
          intensity: 'Medium',
          symptoms: const ['Bloating'],
        ),
      );
      await PeriodRepository.instance.createPeriodLog(
        PeriodLog(
          id: 'p3',
          startDate: p3Start,
          endDate: null,
          intensity: 'Light',
          symptoms: const ['Cramps', 'Fatigue'],
        ),
      );

      final dailyKey = DailyHealthLog.formatDateKey(p3Start.add(const Duration(days: 1)));
      await PeriodRepository.instance.upsertDailyHealthLog(
        DailyHealthLog(
          dateKey: dailyKey,
          flowIntensity: 'Light',
          mood: 'Tired',
          energyLevel: 2,
          symptoms: const ['Headache'],
          notes: 'Restful walk in evening',
        ),
      );

      final loadedDaily = await PeriodRepository.instance.readDailyHealthLog(dailyKey);
      expect(loadedDaily, isNotNull);
      expect(loadedDaily!.mood, 'Tired');
      expect(loadedDaily.energyLevel, 2);

      final provider = PeriodTrackerProvider();
      await provider.loadData();

      // Avg period duration is 3 days (p1: 3d, p2: 3d) -> predicted cycle 0 & 2 use duration=3, NOT hardcoded 5
      expect(provider.cycleStats.avgPeriodDuration, 3);
      final next = provider.predictedNextPeriod!;
      expect(provider.isPredictedDay(next), isTrue);
      expect(provider.isPredictedDay(next.add(const Duration(days: 2))), isTrue);
      expect(provider.isPredictedDay(next.add(const Duration(days: 4))), isFalse);
      // 3rd cycle ahead is projected too
      expect(
        provider.isPredictedDay(next.add(Duration(days: provider.avgCycleLength * 2))),
        isTrue,
      );

      // 6-day fertile window (-4..+1 around ovulation) vs 3-day ovulation peak (-1..+1)
      final ov = provider.predictedOvulation!;
      expect(provider.isFertileDay(ov.subtract(const Duration(days: 4))), isTrue);
      expect(provider.isOvulationDay(ov.subtract(const Duration(days: 4))), isFalse);
      expect(provider.isOvulationDay(ov), isTrue);

      // Correlations aggregate both PeriodLog and DailyHealthLog symptoms
      final correlations = provider.phaseSymptomCorrelations;
      expect(correlations, isNotEmpty);
      final menstrual = correlations.firstWhere((c) => c.phaseName == 'Menstrual');
      expect(menstrual.topSymptoms.any((s) => s.key == 'Cramps'), isTrue);

      // Stop ongoing period on specific calendar day (yesterday)
      final stopped = await provider.stopOngoingPeriodOn(today.subtract(const Duration(days: 1)));
      expect(stopped, isTrue);
      expect(provider.isPeriodActive, isFalse);

      // Delete daily check-in (soft-delete)
      await provider.deleteDailyHealthLog(dailyKey);
      expect(await PeriodRepository.instance.readDailyHealthLog(dailyKey), isNull);
    });

    test('P2pWebCompanion deltaToSafeHtml escapes XSS, POST /api/companion/note creates/updates & revokes sessions', () async {
      final delta = json.encode([
        {'insert': 'Heading'},
        {'insert': '\n', 'attributes': {'header': 1}},
        {'insert': '<script>alert(1)</script> &', 'attributes': {'bold': true}},
        {'insert': '\n'},
        {'insert': 'Checklist task'},
        {'insert': '\n', 'attributes': {'list': 'checked'}},
      ]);
      final safeHtml = P2pWebCompanion.deltaToSafeHtml(delta);
      expect(safeHtml, contains('<h1>Heading</h1>'));
      expect(safeHtml, contains('<strong>&lt;script&gt;alert(1)&lt;/script&gt; &amp;</strong>'));
      expect(safeHtml, contains('<div class="chk">[x] Checklist task</div>'));
      expect(safeHtml.contains('<script>'), isFalse);

      final notesStore = <Note>[
        Note(
          id: 'locked-1',
          title: 'Secret',
          content: '[{"insert":"Locked\\n"}]',
          dateCreated: DateTime(2026, 6, 1),
          dateModified: DateTime(2026, 6, 1),
          isLocked: true,
        ),
      ];

      final companion = P2pWebCompanion(
        notesLoader: () async => notesStore,
        noteWriter: ({id, required title, required body, tags = const [], category = 'Notes'}) async {
          if (id == 'locked-1') return null;
          final note = Note(
            id: id ?? 'created-web-1',
            title: title,
            content: json.encode([{'insert': '$body\n'}]),
            dateCreated: DateTime(2026, 6, 2),
            dateModified: DateTime(2026, 6, 2),
            tags: tags,
            category: category,
          );
          notesStore.add(note);
          return note;
        },
      );

      final prevHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        Future<String?> readBody() => utf8.decoder.bind(req).join();
        await companion.handleRequest(
          request: req,
          clientIp: '127.0.0.1',
          userName: 'Test Host',
          trustedPairCodes: const ['123456'],
          readBoundedBody: readBody,
          onFailedAuth: (_) {},
          onClearAuth: (_) {},
        );
        await req.response.close();
      });

      final client = HttpClient();
      try {
        Future<(int, String)> call(String method, String path, {String? body, String? token}) async {
          final req = await client.openUrl(method, Uri.parse('http://127.0.0.1:${server.port}$path'));
          if (token != null) req.headers.set('Authorization', 'Bearer $token');
          if (body != null) {
            req.headers.contentType = ContentType.json;
            req.write(body);
          }
          final res = await req.close();
          return (res.statusCode, await utf8.decoder.bind(res).join());
        }

        final (unlockStatus, unlockBody) = await call(
          'POST',
          '/api/companion/unlock',
          body: json.encode({'pairCode': '123456'}),
        );
        expect(unlockStatus, HttpStatus.ok);
        final token = (json.decode(unlockBody) as Map)['token'] as String;
        expect(companion.activeSessionCount, 1);

        final (createStatus, createBody) = await call(
          'POST',
          '/api/companion/note',
          token: token,
          body: json.encode({'title': 'Browser Draft', 'body': 'Hello from desktop'}),
        );
        expect(createStatus, HttpStatus.ok);
        final createdMap = json.decode(createBody) as Map;
        expect(createdMap['note']['title'], 'Browser Draft');

        // Locked note mutation is rejected with 403
        final (lockedStatus, _) = await call(
          'POST',
          '/api/companion/note',
          token: token,
          body: json.encode({'id': 'locked-1', 'title': 'Override', 'body': 'Hacked'}),
        );
        expect(lockedStatus, HttpStatus.forbidden);

        companion.revokeAllSessions();
        expect(companion.activeSessionCount, 0);

        final (postRevokeStatus, _) = await call('GET', '/api/companion/notes', token: token);
        expect(postRevokeStatus, HttpStatus.unauthorized);
      } finally {
        client.close(force: true);
        await server.close(force: true);
        HttpOverrides.global = prevHttpOverrides;
      }
    });

    test('SyncMergeService preserves Conflict Copy on concurrent divergent edits & BackupService mergeMode preserves local data', () async {
      final baseline = DateTime(2026, 6, 1, 10, 0);
      final localMod = DateTime(2026, 6, 1, 10, 5);
      final remoteMod = DateTime(2026, 6, 1, 10, 10);

      await NoteRepository.instance.createNote(
        Note(
          id: 'shared-note-1',
          title: 'Architecture Spec',
          content: json.encode([{'insert': 'Local phone edit\n'}]),
          dateCreated: baseline.subtract(const Duration(days: 1)),
          dateModified: localMod,
        ),
      );

      final remotePayload = {
        'notes': [
          {
            'id': 'shared-note-1',
            'title': 'Architecture Spec',
            'content': json.encode([{'insert': 'Remote tablet edit\n'}]),
            'dateCreated': baseline.subtract(const Duration(days: 1)).toIso8601String(),
            'dateModified': remoteMod.toIso8601String(),
            'isArchived': 0,
            'isPinned': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
          {
            'id': 'remote-only-2',
            'title': 'Tablet Note',
            'content': json.encode([{'insert': 'Brand new note\n'}]),
            'dateCreated': remoteMod.toIso8601String(),
            'dateModified': remoteMod.toIso8601String(),
            'isArchived': 0,
            'isPinned': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
      };

      final merge1 = await SyncMergeService.instance.mergeRemoteData(
        remotePayload,
        conflictBaseline: baseline,
      );
      expect(merge1.notesMerged, greaterThanOrEqualTo(3));

      final allNotesAfter1 = await NoteRepository.instance.readAllNotes();
      expect(allNotesAfter1.any((n) => n.title == 'Architecture Spec (Conflict Copy)'), isTrue);
      expect(allNotesAfter1.any((n) => n.id == 'remote-only-2'), isTrue);

      // Idempotent repeat merge must not duplicate Conflict Copy
      await SyncMergeService.instance.mergeRemoteData(
        remotePayload,
        conflictBaseline: baseline,
      );
      final allNotesAfter2 = await NoteRepository.instance.readAllNotes();
      expect(
        allNotesAfter2.where((n) => n.title == 'Architecture Spec (Conflict Copy)').length,
        1,
      );

      // BackupSummary & mergeMode preserve local note while importing missing backup note
      final backupData = {
        'version': 29,
        'notes': [
          {
            'id': 'backup-merge-3',
            'title': 'Restored Archive Note',
            'content': json.encode([{'insert': 'From JSON\n'}]),
            'dateCreated': remoteMod.toIso8601String(),
            'dateModified': remoteMod.toIso8601String(),
            'isArchived': 0,
            'isPinned': 0,
            'isLocked': 0,
            'category': 'Notes',
          },
        ],
        'transactions': [
          {'id': 99},
        ],
        'dailyHealthLogs': [
          {'dateKey': '2026-06-01'},
        ],
      };

      final summary = BackupService.inspectBackupSummary(backupData);
      expect(summary.notesCount, 1);
      expect(summary.transactionsCount, 1);
      expect(summary.dailyHealthLogsCount, 1);

      await BackupService.restoreFromBackupData(backupData, mergeMode: true);
      final mergedNotes = await NoteRepository.instance.readAllNotes();
      expect(mergedNotes.any((n) => n.id == 'shared-note-1'), isTrue);
      expect(mergedNotes.any((n) => n.id == 'backup-merge-3'), isTrue);

      // Verify scope filtering removes health/finances when disabled
      final scoped = json.decode(
        P2pSyncService.filterPayloadByScopes(
          json.encode({
            'notes': [],
            'transactions': [{}],
            'periodLogs': [{}],
            'dailyHealthLogs': [{}],
          }),
          syncNotes: true,
          syncFinances: false,
          syncHealth: false,
        ),
      ) as Map<String, dynamic>;
      expect(scoped.containsKey('notes'), isTrue);
      expect(scoped.containsKey('transactions'), isFalse);
      expect(scoped.containsKey('periodLogs'), isFalse);
      expect(scoped.containsKey('dailyHealthLogs'), isFalse);
    });
  });
}
