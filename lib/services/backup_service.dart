import 'package:sqflite_sqlcipher/sqflite.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
export 'package:workmanager/workmanager.dart' show ExistingPeriodicWorkPolicy;
import '../data/database_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../core/services/app_share_helper.dart';
import '../screens/app_lock_screen.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import '../data/transaction_category.dart';
import '../data/transaction_model.dart';
import '../features/finances/data/transaction_repository.dart';
import '../data/repositories/recurring_rule_repository.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../features/finances/presentation/screens/financial_manager_screen.dart';
import '../features/finances/providers/split_bill_provider.dart';
import '../features/finances/providers/financial_manager_provider.dart';
import '../features/finances/providers/savings_goal_provider.dart';
import '../features/health/providers/period_tracker_provider.dart';
import '../utils/rich_text_utils.dart';
import '../utils/widget_helper.dart';
import 'package:intl/intl.dart';
import 'notification_service.dart';
import 'p2p_relay_sync_service.dart';
import 'sms_service.dart';
import 'native_core_bridge.dart';
import 'backup_vault_key_service.dart';
import 'sync_merge_service.dart';
import '../core/theme/app_layout.dart';
import '../core/ui/app_dialog.dart';
import '../core/ui/app_snack_bar.dart';
import '../core/ui/expressive_shape_morph_indicator.dart';

/// Summary counts inspected from a decoded backup payload prior to import.
class BackupSummary {
  final int notesCount;
  final int transactionsCount;
  final int splitBillsCount;
  final int periodLogsCount;
  final int dailyHealthLogsCount;
  final int foldersCount;

  const BackupSummary({
    required this.notesCount,
    required this.transactionsCount,
    required this.splitBillsCount,
    required this.periodLogsCount,
    required this.dailyHealthLogsCount,
    required this.foldersCount,
  });

  int get totalRecords =>
      notesCount +
      transactionsCount +
      splitBillsCount +
      periodLogsCount +
      dailyHealthLogsCount +
      foldersCount;
}

const kAutoBackupTaskName = 'com.saadhjawwadh.notebook.autoBackup';
const kP2pBackgroundSyncTaskName = 'com.saadhjawwadh.notebook.p2pBackgroundSync';
const kDailyFinanceAlertsTaskName = 'com.saadhjawwadh.notebook.dailyFinanceAlerts';

@pragma('vm:entry-point')
void callbackDispatcher() {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
  try {
    Workmanager().executeTask((task, inputData) async {
      WidgetsFlutterBinding.ensureInitialized();
      await NotificationService.initialize(isBackgroundIsolate: true);
      if (task == kAutoBackupTaskName) return await performAutoBackup();
      if (task == SmsService.kDailySyncTaskName) {
        final ok = await SmsService.performDailyTransactionSync();
        await NotificationService.checkUpcomingBillsAndDigest();
        return ok;
      }
      if (task == kDailyFinanceAlertsTaskName) {
        await NotificationService.checkUpcomingBillsAndDigest();
        return true;
      }
      if (task == kP2pBackgroundSyncTaskName) {
        await P2pRelaySyncService.instance.drainOfflineRelayMailboxes();
        return true;
      }
      if (task == kWidgetRefreshTaskName) {
        // Recomputes widget prefs; the widget's own updatePeriodMillis cycle
        // redraws from them since the widget channel isn't available here.
        await WidgetHelper.updateWidgetData();
        await WidgetHelper.updateTodoWidgetData();
        return true;
      }
      return Future.value(true);
    });
  } catch (e) {
    debugPrint('Workmanager executeTask error: $e');
  }
}

/// Generate backup JSON. Optionally pass [settingsOverride] from
/// [SettingsProvider.toBackupMap()] so all settings are captured. When called
/// from an isolate (auto-backup) where BuildContext is unavailable, falls back
/// to reading the stored prefs directly (best-effort).
Future<String> generateBackupJson({Map<String, dynamic>? settingsOverride}) async {
  // 0. Flush any pending home screen widget checklist toggles before snapshotting
  try {
    await WidgetHelper.syncPendingTodoToggles();
  } catch (_) {}

  // 1. Materialize any due recurring transactions before snapshotting
  try {
    await RecurringRuleRepository.instance.materializeDueRules();
  } catch (_) {}

  final db = await DatabaseHelper.instance.database;

  // 2. Passive SQLite WAL checkpoint to ensure writes are committed without blocking
  try {
    await db.rawQuery('PRAGMA wal_checkpoint(PASSIVE);');
  } catch (_) {}

  final notes = await db.query('notes');
  final validNoteIds = notes
      .map((n) => n['id']?.toString())
      .whereType<String>()
      .where((id) => id.isNotEmpty)
      .toSet();
  final tags = await db.query('tags');
  final rawNoteTags = await db.query('note_tags');
  final noteTags = rawNoteTags.where((nt) {
    final noteId = nt['note_id']?.toString();
    final tagName = nt['tag_name']?.toString();
    return noteId != null &&
        validNoteIds.contains(noteId) &&
        tagName != null &&
        tagName.isNotEmpty;
  }).toList();
  final transactions = await db.query('transactions', orderBy: '${TransactionFields.id} ASC');
  final categoryDefinitions = await db.query('category_definitions');
  final smsContacts = await db.query('sms_contacts');
  final periodLogs = await db.query('period_logs');
  final recurringRules = await db.query('recurring_rules');
  List<Map<String, dynamic>> splitBills = [];
  List<Map<String, dynamic>> splitParticipants = [];
  List<Map<String, dynamic>> splitContacts = [];
  List<Map<String, dynamic>> savingsGoals = [];
  try {
    splitBills = await db.query('split_bills');
    final validBillIds = splitBills
        .map((b) => b['id']?.toString())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final rawSplitParticipants = await db.query('split_participants');
    splitParticipants = rawSplitParticipants.where((p) {
      final billId = p['billId']?.toString();
      return billId != null && validBillIds.contains(billId);
    }).toList();
    splitContacts = await db.query('split_contacts');
    savingsGoals = await db.query('savings_goals');
  } catch (_) {}
  List<Map<String, dynamic>> deletedNotes = [];
  try {
    deletedNotes = await db.query('deleted_notes');
  } catch (_) {}
  List<Map<String, dynamic>> deletedTransactionSmsIds = [];
  try {
    deletedTransactionSmsIds = await db.query('deleted_transaction_sms_ids');
  } catch (_) {}
  List<Map<String, dynamic>> deletedTransactionUuids = [];
  try {
    deletedTransactionUuids = await db.query('deleted_transaction_uuids');
  } catch (_) {}
  List<Map<String, dynamic>> deletedPeriodLogs = [];
  try {
    deletedPeriodLogs = await db.query('deleted_period_logs');
  } catch (_) {}
  List<Map<String, dynamic>> folders = [];
  List<Map<String, dynamic>> noteTemplates = [];
  List<Map<String, dynamic>> dailyHealthLogs = [];
  try {
    folders = await db.query('folders');
  } catch (_) {}
  try {
    noteTemplates = await db.query('note_templates');
  } catch (_) {}
  try {
    dailyHealthLogs = await db.query('daily_health_logs');
  } catch (_) {}

  final Map<String, dynamic> settingsMap;
  if (settingsOverride != null) {
    settingsMap = settingsOverride;
  } else {
    // Fallback for isolate / auto-backup context (no SettingsProvider).
    final prefs = await SharedPreferences.getInstance();
    Map<String, String> routingMap = {};
    final routingRaw = prefs.getString('categoryAccountRouting');
    if (routingRaw != null && routingRaw.isNotEmpty) {
      try {
        final decoded = json.decode(routingRaw) as Map<String, dynamic>;
        routingMap = decoded.map((k, v) => MapEntry(k, v.toString()));
      } catch (_) {}
    }
    Map<String, double> budgetsMap = {};
    final budgetsRaw = prefs.getString('categoryBudgets');
    if (budgetsRaw != null && budgetsRaw.isNotEmpty) {
      try {
        final decoded = json.decode(budgetsRaw) as Map<String, dynamic>;
        budgetsMap = decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
      } catch (_) {}
    }
    settingsMap = {
      'textSize': prefs.getDouble('textSize') ?? 16.0,
      'themeMode': prefs.getInt('themeMode') ?? 0,
      'noteViewMode': prefs.getInt('noteViewMode') ?? 1,
      'isGridView': prefs.getBool('isGridView') ?? true, // legacy
      'showFinancialManager': prefs.getBool('showFinancialManager') ?? false,
      'showSplitBills': prefs.getBool('showSplitBills') ?? false,
      'enableSavingsVault': prefs.getBool('enableSavingsVault') ?? true,
      'account1Name': prefs.getString('account1Name') ?? 'Daily',
      'account2Name': prefs.getString('account2Name') ?? 'Savings',
      'categoryAccountRouting': routingMap,
      'categoryBudgets': budgetsMap,
      'defaultPaymentInfo': prefs.getString('defaultPaymentInfo') ?? '',
      'trashAutoPurgeDays': prefs.getInt('trashAutoPurgeDays') ?? 30,
      'currency': prefs.getString('currency') ?? 'LKR',
      'selectedLanguageCode': prefs.getString('selectedLanguageCode') ?? 'system',
      'isPeriodTrackerEnabled': prefs.getBool('isPeriodTrackerEnabled') ?? false,
      'isDiscreetHealthMode': prefs.getBool('isDiscreetHealthMode') ?? false,
      'appLockEnabled': prefs.getBool('appLockEnabled') ?? false,
      'useBiometrics': prefs.getBool('useBiometrics') ?? false,
      'appLockTimeout': prefs.getInt('appLockTimeout') ?? 30,
      'discreetNotificationText': prefs.getString('discreetNotificationText') ?? 'Check the app',
      'customExpenseRules': prefs.getStringList('customExpenseRules') ?? [],
      'customIncomeRules': prefs.getStringList('customIncomeRules') ?? [],
      'customSmsRules_v2': prefs.getStringList('customSmsRules_v2') ?? [],
      'useOnDeviceAi': prefs.getBool('useOnDeviceAi') ?? false,
      'useDynamicColor': prefs.getBool('useDynamicColor') ?? true,
      'dailySyncEnabled': prefs.getBool('dailySyncEnabled') ?? false,
      'dailySyncTime': prefs.getString('dailySyncTime') ?? '20:00',
      'smsSyncFrequency': prefs.getString('smsSyncFrequency') ?? '12',
      'showProTips': prefs.getBool('showProTips') ?? true,
      'moveCompletedChecklistsToBottom': prefs.getBool('moveCompletedChecklistsToBottom') ?? false,
      'enableSmsImport': prefs.getBool('enableSmsImport') ?? true,
      'enableBudgetsAndAnalytics': prefs.getBool('enableBudgetsAndAnalytics') ?? true,
      'enableRecurringRules': prefs.getBool('enableRecurringRules') ?? true,
      'showTagFilterBar': prefs.getBool('showTagFilterBar') ?? true,
      'minimalEditorMode': prefs.getBool('minimalEditorMode') ?? false,
      'enableHaptics': prefs.getBool('enableHaptics') ?? true,
      'showMilestoneDelight': prefs.getBool('showMilestoneDelight') ?? true,
      'showClarityMosaic': prefs.getBool('showClarityMosaic') ?? true,
      'lockFinances': prefs.getBool('lockFinances') ?? false,
      'lockHealth': prefs.getBool('lockHealth') ?? false,
      'screenshotShieldEnabled': prefs.getBool('screenshotShieldEnabled') ?? false,
      'hideWidgetDataWhenLocked': prefs.getBool('hideWidgetDataWhenLocked') ?? false,
      'fetchLinkPreviews': prefs.getBool('fetchLinkPreviews') ?? false,
      'budgetAlertsEnabled': prefs.getBool('budgetAlertsEnabled') ?? true,
      'billRemindersEnabled': prefs.getBool('billRemindersEnabled') ?? true,
      'weeklyDigestEnabled': prefs.getBool('weeklyDigestEnabled') ?? false,
    };
  }

  final payload = {
    'notes': notes,
    'tags': tags,
    'noteTags': noteTags,
    'transactions': transactions,
    'categoryDefinitions': categoryDefinitions,
    'smsContacts': smsContacts,
    'periodLogs': periodLogs,
    'recurringRules': recurringRules,
    'splitBills': splitBills,
    'splitParticipants': splitParticipants,
    'splitContacts': splitContacts,
    'savingsGoals': savingsGoals,
    'deletedNotes': deletedNotes,
    'deletedTransactionSmsIds': deletedTransactionSmsIds,
    'deletedTransactionUuids': deletedTransactionUuids,
    'deletedPeriodLogs': deletedPeriodLogs,
    'folders': folders,
    'noteTemplates': noteTemplates,
    'dailyHealthLogs': dailyHealthLogs,
    'settings': settingsMap,
    'version': 11,
    'exportedAt': DateTime.now().toIso8601String(),
  };

  return await compute(_encodeJsonIsolate, payload);
}

String _encodeJsonIsolate(Map<String, dynamic> data) {
  return const JsonEncoder.withIndent('  ').convert(data);
}

Map<String, dynamic> _decodeJsonIsolate(String jsonStr) {
  return jsonDecode(jsonStr) as Map<String, dynamic>;
}

Future<bool> performAutoBackup() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('autoBackupEnabled') ?? false)) return true;

    // Fail-closed: never fall back to writing plaintext JSON if vault key is unreadable.
    final vaultKey = await BackupVaultKeyService.instance.getOrCreateVaultKey();
    if (vaultKey == null || vaultKey.isEmpty) {
      debugPrint('[AutoBackup] Aborted: Backup vault key unavailable (fail-closed).');
      return false;
    }

    final appDir = await getApplicationDocumentsDirectory();
    final jsonContent = await generateBackupJson();
    final encryptedContent = await BackupService.encryptBackupJsonAsync(
      jsonContent,
      vaultKey,
      keySource: 'vault',
    );
    final dateStr = DateTime.now().toString().replaceAll(RegExp(r'[: ]'), '_').split('.')[0];
    final fileName = 'notebook_auto_backup_$dateStr.json';

    // 1. Primary Invariant: Always maintain internal sandboxed snapshot
    // (Preserved by Android fragile data prompts and Google Drive Cloud Backup)
    final internalFile = File('${appDir.path}/$fileName');
    await internalFile.writeAsString(encryptedContent);
    await _rotateBackups(appDir.path);

    // 2. Dual-Save: Also mirror to user-selected custom external directory if configured
    String? targetPath = prefs.getString('autoBackupPath');
    bool savedToCustom = false;
    if (targetPath != null && targetPath.isNotEmpty && targetPath != appDir.path) {
      try {
        final targetDir = Directory(targetPath);
        if (!await targetDir.exists()) {
          await targetDir.create(recursive: true);
        }
        final customFile = File('$targetPath/$fileName');
        await customFile.writeAsString(encryptedContent);
        await _rotateBackups(targetPath);
        savedToCustom = true;
      } catch (e) {
        debugPrint('AutoBackup custom directory mirror failed ($e), internal backup remains intact');
      }
    }

    await prefs.setString('lastAutoBackupTime', DateTime.now().toIso8601String());

    final formattedTime = DateFormat('h:mm a, MMM d').format(DateTime.now());
    await NotificationService.showBackupNotification(
      title: '📦 Auto-Backup Complete',
      body: savedToCustom
          ? 'Data safely backed up to internal & custom storage at $formattedTime.'
          : 'Data safely backed up ($fileName) at $formattedTime.',
    );
    return true;
  } catch (e) {
    debugPrint('AutoBackup failed: $e');
    return false;
  }
}

Future<void> _rotateBackups(String directoryPath) async {
  final dir = Directory(directoryPath);
  if (await dir.exists()) {
    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.contains('notebook_auto_backup_') && entity.path.endsWith('.json')) files.add(entity);
    }
    if (files.length > 5) {
      final withStats = await Future.wait(
        files.map((f) async => (file: f, modified: (await f.stat()).modified)),
      );
      withStats.sort((a, b) => b.modified.compareTo(a.modified));
      for (final entry in withStats.skip(5)) {
        try { await entry.file.delete(); } catch (_) {}
      }
    }
  }

  try {
    final tempDir = await getTemporaryDirectory();
    if (await tempDir.exists()) {
      final cutoff = DateTime.now().subtract(const Duration(hours: 24));
      await for (final entity in tempDir.list()) {
        if (entity is File &&
            (entity.path.contains('notebook_backup_') || entity.path.contains('transactions_export_'))) {
          final modified = (await entity.stat()).modified;
          if (modified.isBefore(cutoff)) {
            try { await entity.delete(); } catch (_) {}
          }
        }
      }
    }
  } catch (_) {}
}

Future<void> syncAutoBackupSchedule({
  ExistingPeriodicWorkPolicy existingWorkPolicy = ExistingPeriodicWorkPolicy.keep,
}) async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('autoBackupEnabled') ?? false)) {
      await Workmanager().cancelByUniqueName(kAutoBackupTaskName);
      return;
    }
    final frequency = prefs.getString('autoBackupFrequency') ?? 'daily';
    final interval = frequency == 'weekly' ? const Duration(days: 7) : (frequency == 'monthly' ? const Duration(days: 30) : const Duration(hours: 24));
    await Workmanager().registerPeriodicTask(
      kAutoBackupTaskName,
      kAutoBackupTaskName,
      frequency: interval,
      constraints: Constraints(
        networkType: NetworkType.notRequired,
        requiresBatteryNotLow: true,
      ),
      existingWorkPolicy: existingWorkPolicy,
    );
  } catch (e) {
    debugPrint('Workmanager syncAutoBackupSchedule error: $e');
  }
}

Future<void> syncP2pBackgroundSchedule({required bool hasPairedDevices}) async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
  try {
    if (!hasPairedDevices) {
      await Workmanager().cancelByUniqueName(kP2pBackgroundSyncTaskName);
      return;
    }
    await Workmanager().registerPeriodicTask(
      kP2pBackgroundSyncTaskName,
      kP2pBackgroundSyncTaskName,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (e) {
    debugPrint('Workmanager syncP2pBackgroundSchedule error: $e');
  }
}

/// Schedules an independent daily WorkManager check for upcoming bill reminders
/// and the optional Sunday weekly digest so they fire even when SMS auto-sync is off.
Future<void> syncFinanceAlertsSchedule() async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
  if (Platform.environment.containsKey('FLUTTER_TEST')) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final enabled = (prefs.getBool('showFinancialManager') ?? false) &&
        ((prefs.getBool('billRemindersEnabled') ?? true) ||
            (prefs.getBool('weeklyDigestEnabled') ?? false));
    if (!enabled) {
      await Workmanager().cancelByUniqueName(kDailyFinanceAlertsTaskName);
      return;
    }
    await Workmanager().registerPeriodicTask(
      kDailyFinanceAlertsTaskName,
      kDailyFinanceAlertsTaskName,
      frequency: const Duration(hours: 24),
      constraints: Constraints(
        networkType: NetworkType.notRequired,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (e) {
    debugPrint('Workmanager syncFinanceAlertsSchedule error: $e');
  }
}

class BackupService {
  /// Derives a 32-byte key using PBKDF2-HMAC-SHA256 (10,000 iterations).
  /// Uses native hardware crypto if available with seamless pure-Dart fallback.
  static enc.Key _deriveKey(String passphrase, Uint8List salt) {
    final keyBytes = utf8.encode(passphrase.trim());
    final t = NativeCoreBridge.instance.derivePbkdf2Sha256(
      secret: Uint8List.fromList(keyBytes),
      salt: salt,
      iterations: 10000,
    );
    return enc.Key(t);
  }

  static Uint8List _deriveMacKey(Uint8List encKeyBytes) {
    return Uint8List.fromList(
      Hmac(sha256, encKeyBytes).convert(utf8.encode('everything_backup_mac_v3')).bytes,
    );
  }

  static String _computeBackupMac({
    required Uint8List macKey,
    required Uint8List salt,
    required Uint8List ivBytes,
    required Uint8List cipherBytes,
  }) {
    final macInput = Uint8List(salt.length + ivBytes.length + cipherBytes.length)
      ..setRange(0, salt.length, salt)
      ..setRange(salt.length, salt.length + ivBytes.length, ivBytes)
      ..setRange(salt.length + ivBytes.length, salt.length + ivBytes.length + cipherBytes.length, cipherBytes);
    return base64.encode(Hmac(sha256, macKey).convert(macInput).bytes);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Encrypts raw JSON string with AES-256-CBC + Encrypt-then-MAC HMAC-SHA256 (v3)
  /// using PBKDF2 key derivation into an encrypted container JSON.
  static String encryptBackupJson(String rawJson, String passphrase, {String? keySource}) {
    final rng = math.Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final key = _deriveKey(passphrase, salt);
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encrypt(rawJson, iv: iv);
    final macKey = _deriveMacKey(key.bytes);
    final mac = _computeBackupMac(
      macKey: macKey,
      salt: salt,
      ivBytes: iv.bytes,
      cipherBytes: encrypted.bytes,
    );

    final container = <String, dynamic>{
      'version': 3,
      'encrypted': true,
      if (keySource != null) 'keySource': keySource,
      'salt': base64.encode(salt),
      'iv': iv.base64,
      'ciphertext': encrypted.base64,
      'mac': mac,
      'exportedAt': DateTime.now().toIso8601String(),
    };
    return const JsonEncoder.withIndent('  ').convert(container);
  }

  /// Offloads heavy backup encryption to a background isolate, eliminating UI thread frame drops.
  static Future<String> encryptBackupJsonAsync(String rawJson, String passphrase, {String? keySource}) {
    return Isolate.run(() => encryptBackupJson(rawJson, passphrase, keySource: keySource));
  }

  /// Decrypts an encrypted container JSON using the provided passphrase back to the raw JSON string.
  /// Verifies Encrypt-then-MAC HMAC-SHA256 on v3 containers while preserving v2 backward compatibility.
  static String decryptBackupJson(Map<String, dynamic> container, String passphrase) {
    if (container['salt'] == null || container['iv'] == null || container['ciphertext'] == null) {
      throw const FormatException('Invalid encrypted backup container format.');
    }
    final salt = Uint8List.fromList(base64.decode(container['salt'] as String));
    final iv = enc.IV.fromBase64(container['iv'] as String);
    final ciphertext = enc.Encrypted.fromBase64(container['ciphertext'] as String);
    final key = _deriveKey(passphrase, salt);

    final containerVersion = (container['version'] as num?)?.toInt() ?? 2;
    final macField = container['mac'];
    if (containerVersion >= 3 && (macField is! String || macField.isEmpty)) {
      throw const FormatException('Backup integrity check failed: missing authentication tag');
    }
    if (macField is String && macField.isNotEmpty) {
      final macKey = _deriveMacKey(key.bytes);
      final expectedMac = _computeBackupMac(
        macKey: macKey,
        salt: salt,
        ivBytes: iv.bytes,
        cipherBytes: ciphertext.bytes,
      );
      try {
        final expectedBytes = base64.decode(expectedMac);
        final providedBytes = base64.decode(macField);
        if (!_constantTimeEquals(expectedBytes, providedBytes)) {
          throw const FormatException('Invalid backup passphrase or corrupted backup data');
        }
      } on FormatException {
        rethrow;
      } catch (_) {
        throw const FormatException('Invalid backup passphrase or corrupted backup data');
      }
    }

    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final decrypted = encrypter.decrypt(ciphertext, iv: iv);
    try {
      final decoded = jsonDecode(decrypted);
      if (decoded is! Map) {
        throw const FormatException('Invalid backup passphrase or corrupted backup data');
      }
    } on FormatException {
      throw const FormatException('Invalid backup passphrase or corrupted backup data');
    } catch (_) {
      throw const FormatException('Invalid backup passphrase or corrupted backup data');
    }
    return decrypted;
  }

  /// Offloads heavy backup decryption to a background isolate, eliminating UI thread frame drops.
  static Future<String> decryptBackupJsonAsync(Map<String, dynamic> container, String passphrase) {
    return Isolate.run(() => decryptBackupJson(container, passphrase));
  }

  /// Summarizes record counts inside a decoded backup JSON map before import.
  static BackupSummary inspectBackupSummary(Map<String, dynamic> data) {
    int countList(String key) => data[key] is List ? (data[key] as List).length : 0;
    return BackupSummary(
      notesCount: countList('notes'),
      transactionsCount: countList('transactions'),
      splitBillsCount: countList('splitBills'),
      periodLogsCount: countList('periodLogs'),
      dailyHealthLogsCount: countList('dailyHealthLogs'),
      foldersCount: countList('folders'),
    );
  }

  /// Lists internal rolling auto-backup files stored in app documents (newest first).
  static Future<List<File>> listInternalAutoBackups() async {
    final files = <File>[];
    final appDir = await getApplicationDocumentsDirectory();
    final dirs = <Directory>[
      appDir,
      Directory('${appDir.path}/auto_backups'),
    ];
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list()) {
        if (entity is File &&
            entity.path.contains('notebook_auto_backup_') &&
            entity.path.endsWith('.json')) {
          files.add(entity);
        }
      }
    }
    final withStats = await Future.wait(
      files.map((f) async => (file: f, modified: (await f.stat()).modified)),
    );
    withStats.sort((a, b) => b.modified.compareTo(a.modified));
    return withStats.map((e) => e.file).toList(growable: false);
  }

  /// Deletes an internal auto-backup file at [path].
  static Future<bool> deleteInternalAutoBackup(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
        return true;
      }
    } catch (_) {}
    return false;
  }

  static Future<String?> _promptPassphrase(BuildContext context, {required bool isExport}) async {
    final controller = TextEditingController();
    final confirmController = TextEditingController();
    bool obscure = true;
    String? validationError;
    return AppDialog.show<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isExport ? 'Encrypt Backup (Optional)' : 'Encrypted Backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isExport
                    ? 'Enter and confirm a password to encrypt your backup with AES-256. Leave blank to save without encryption.'
                    : 'This backup is encrypted with AES-256. Enter the password to restore it.',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                obscureText: obscure,
                autofocus: true,
                onChanged: (_) {
                  if (validationError != null) {
                    setDialogState(() => validationError = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                ),
              ),
              if (isExport) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: obscure,
                  onChanged: (_) {
                    if (validationError != null) {
                      setDialogState(() => validationError = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Confirm Password',
                    errorText: validationError,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, isExport ? '' : null),
              child: Text(isExport ? 'Skip' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (isExport && controller.text.isNotEmpty && controller.text != confirmController.text) {
                  setDialogState(() => validationError = 'Passwords do not match');
                  return;
                }
                Navigator.pop(ctx, controller.text);
              },
              child: Text(isExport ? 'Encrypt' : 'Decrypt'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<T> _withBusyDialog<T>(
    BuildContext context, {
    required String label,
    required Future<T> Function() task,
  }) async {
    if (!context.mounted) return task();
    BuildContext? dialogCtx;
    final navigator = Navigator.of(context, rootNavigator: true);
    var closed = false;
    // Schedule dialog display without blocking task startup.
    final dialogFuture = showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (ctx) {
        dialogCtx = ctx;
        return PopScope(
          canPop: false,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
            ),
            content: Row(
              children: [
                const ExpressiveShapeMorphIndicator(size: 28),
                const SizedBox(width: AppLayout.spaceL),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() => closed = true);

    try {
      return await task();
    } finally {
      if (!closed) {
        final ctx = dialogCtx;
        if (ctx != null && ctx.mounted) {
          Navigator.of(ctx).pop();
        } else if (navigator.canPop()) {
          navigator.pop();
        }
      }
      await dialogFuture.catchError((_) {});
    }
  }

  static Future<void> exportBackup(BuildContext context) async {
    try {
      // Pass the full settings map from SettingsProvider to ensure all fields
      // are captured (noteViewMode, custom rules, etc.).
      final settingsMap = context.mounted
          ? Provider.of<SettingsProvider>(context, listen: false).toBackupMap()
          : null;
      final json = context.mounted
          ? await _withBusyDialog(
              context,
              label: 'Preparing backup file...',
              task: () => generateBackupJson(settingsOverride: settingsMap),
            )
          : await generateBackupJson(settingsOverride: settingsMap);

      String? passphrase;
      if (context.mounted) {
        passphrase = await _promptPassphrase(context, isExport: true);
        if (passphrase == null) return; // User cancelled
      }

      String exportPayload = json;
      if (passphrase != null && passphrase.trim().isNotEmpty) {
        exportPayload = context.mounted
            ? await _withBusyDialog(
                context,
                label: 'Encrypting backup...',
                task: () => encryptBackupJsonAsync(json, passphrase!),
              )
            : await encryptBackupJsonAsync(json, passphrase);
      }

      String? dir;
      if (!kIsWeb && !Platform.isIOS) {
        try {
          dir = await AppLockScreen.withLockIgnored(
            () => FilePicker.platform.getDirectoryPath(),
          );
        } catch (_) {
          dir = null;
        }
      }

      final dateStr = DateTime.now().toString().replaceAll(RegExp(r'[: ]'), '_').split('.')[0];

      if (dir != null) {
        final targetDir = Directory(dir);
        if (!await targetDir.exists()) {
          await targetDir.create(recursive: true);
        }
        final file = File('${targetDir.path}/notebook_backup_$dateStr.json');
        await file.writeAsString(exportPayload);
        if (context.mounted) {
          AppSnackBar.showSuccess(
            context,
            message: 'Backup saved to ${file.path}',
          );
        }
      } else {
        // Fallback to temp file + Share sheet if directory picker is unavailable or cancelled
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/notebook_backup_$dateStr.json');
        await file.writeAsString(exportPayload);
        final origin = context.mounted
            ? AppShareHelper.shareOriginFromContext(context)
            : AppShareHelper.shareOriginFromContext(null);
        await AppLockScreen.withLockIgnored(
          () => Share.shareXFiles(
            [XFile(file.path)],
            text: 'Everything App Backup ($dateStr)',
            sharePositionOrigin: origin,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          message: 'Export failed: $e',
        );
      }
    }
  }

  static Future<void> importBackup(BuildContext context) async {
    try {
      FilePickerResult? result;
      try {
        result = await AppLockScreen.withLockIgnored(
          () => FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['json'],
          ),
        );
      } catch (e) {
        debugPrint('JSON pickFiles error: $e');
      }
      if (result == null || result.files.isEmpty || result.files.single.path == null) return;
      final file = File(result.files.single.path!);
      if (!await file.exists()) return;
      if (!context.mounted) return;
      await importBackupFromFile(context, file);
    } catch (e) {
      debugPrint('Import error: $e');
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          message: 'Import failed: $e',
        );
      }
    }
  }

  /// Imports and restores/merges a JSON or encrypted backup [file] with pre-import summary UI.
  static Future<void> importBackupFromFile(BuildContext context, File file) async {
    try {
      if (!await file.exists()) return;
      final content = await file.readAsString();
      Map<String, dynamic> data = Map<String, dynamic>.from(await compute(_decodeJsonIsolate, content));

      // Handle encrypted backup container
      if (data['encrypted'] == true) {
        bool decryptedWithVault = false;
        final vaultKey = await BackupVaultKeyService.instance.readVaultKey();
        if (vaultKey != null && vaultKey.isNotEmpty) {
          try {
            final decryptedJson = context.mounted
                ? await _withBusyDialog(
                    context,
                    label: 'Unlocking encrypted backup...',
                    task: () => decryptBackupJsonAsync(data, vaultKey),
                  )
                : await decryptBackupJsonAsync(data, vaultKey);
            data = Map<String, dynamic>.from(await compute(_decodeJsonIsolate, decryptedJson));
            decryptedWithVault = true;
          } catch (_) {}
        }

        if (!decryptedWithVault) {
          if (!context.mounted) return;
          final passphrase = await _promptPassphrase(context, isExport: false);
          if (passphrase == null || passphrase.isEmpty) return;
          try {
            final decryptedJson = context.mounted
                ? await _withBusyDialog(
                    context,
                    label: 'Decrypting backup...',
                    task: () => decryptBackupJsonAsync(data, passphrase),
                  )
                : await decryptBackupJsonAsync(data, passphrase);
            data = Map<String, dynamic>.from(await compute(_decodeJsonIsolate, decryptedJson));
          } catch (e) {
            if (context.mounted) {
              AppSnackBar.showError(
                context,
                message: 'Could not unlock backup. Check your password and try again.',
              );
            }
            return;
          }
        }
      }

      const knownBackupKeys = {
        'notes',
        'tags',
        'noteTags',
        'folders',
        'noteTemplates',
        'transactions',
        'categoryDefinitions',
        'smsContacts',
        'periodLogs',
        'dailyHealthLogs',
        'recurringRules',
        'splitBills',
        'splitParticipants',
        'splitContacts',
        'savingsGoals',
        'deletedNotes',
        'deletedTransactionSmsIds',
        'deletedTransactionUuids',
        'deletedPeriodLogs',
        'settings',
        'version',
      };
      final hasValidSchema = data.keys.any(knownBackupKeys.contains) &&
          (data['version'] is int ||
              data['notes'] is List ||
              data['transactions'] is List ||
              data['periodLogs'] is List ||
              data['settings'] is Map);
      if (!hasValidSchema) {
        if (context.mounted) {
          AppSnackBar.showError(
            context,
            message: 'This file is not a valid Everything App backup.',
          );
        }
        return;
      }

      bool mergeMode = true;
      if (context.mounted) {
        final summary = inspectBackupSummary(data);
        final selectedMode = await AppDialog.show<bool>(
          context: context,
          builder: (ctx) {
            bool localMerge = true;
            return StatefulBuilder(
              builder: (ctx, setDialogState) {
                final cs = Theme.of(ctx).colorScheme;
                return AppDialog(
                  title: 'Import Backup?',
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${summary.notesCount} notes, ${summary.transactionsCount} transactions, '
                        '${summary.splitBillsCount} split bills, ${summary.periodLogsCount} cycle logs, '
                        '${summary.dailyHealthLogsCount} check-ins, ${summary.foldersCount} folders.',
                      ),
                      const SizedBox(height: AppLayout.spaceL),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: true, label: Text('Merge')),
                          ButtonSegment(value: false, label: Text('Replace All')),
                        ],
                        selected: {localMerge},
                        onSelectionChanged: (s) => setDialogState(() => localMerge = s.first),
                      ),
                      const SizedBox(height: AppLayout.spaceS),
                      Text(
                        localMerge
                            ? 'Keeps your current items and adds newer or missing entries from this backup.'
                            : 'Overwrites all current data with this backup. A safety restore point is saved first.',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: localMerge ? cs.onSurfaceVariant : cs.error,
                              fontWeight: localMerge ? FontWeight.normal : FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
                  cancelLabel: 'Cancel',
                  confirmLabel: localMerge ? 'Merge Backup' : 'Replace All',
                  isDestructive: !localMerge,
                  onConfirm: () => Navigator.pop(ctx, localMerge),
                );
              },
            );
          },
        );
        if (selectedMode == null) return;
        mergeMode = selectedMode;
      }

      if (context.mounted) {
        await _withBusyDialog(
          context,
          label: mergeMode ? 'Merging backup...' : 'Restoring backup...',
          task: () => restoreFromBackupData(data, context: context, mergeMode: mergeMode),
        );
      } else {
        await restoreFromBackupData(data, mergeMode: mergeMode);
      }

      if (context.mounted) {
        Future.delayed(Duration.zero, () {
          if (context.mounted) {
            AppSnackBar.showSuccess(
              context,
              message: mergeMode ? 'Backup merged successfully' : 'Backup restored successfully',
            );
          }
        });
      }
    } catch (e) {
      debugPrint('Import error: $e');
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          message: 'Import failed: $e',
        );
      }
    }
  }

  static Future<void> restoreFromBackupData(
    Map<String, dynamic> data, {
    BuildContext? context,
    bool mergeMode = false,
  }) async {
    // Invariant 5: Take automated pre-restore rolling snapshot before wipe
    try {
      await DatabaseHelper.instance.createPreSyncSnapshot();
    } catch (e) {
      debugPrint('[BackupService] Pre-restore snapshot failed: $e');
    }

    if (mergeMode) {
      await SyncMergeService.instance.mergeRemoteData(data);
    } else {
      final db = await DatabaseHelper.instance.database;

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

      Future<void> safeDelete(String table) async {
        try {
          await txn.delete(table);
        } catch (_) {}
      }

      // Clear existing dynamic data to ensure integrity (children before parents for FK safety)
      await safeDelete('note_tags');
      await safeDelete('note_versions');
      await safeDelete('notes');
      await safeDelete('tags');
      await safeDelete('transactions');
      await safeDelete('period_logs');
      await safeDelete('recurring_rules');
      await safeDelete('split_participants');
      await safeDelete('split_bills');
      await safeDelete('split_contacts');
      await safeDelete('savings_goals');
      await safeDelete('deleted_notes');
      await safeDelete('deleted_transaction_sms_ids');
      await safeDelete('deleted_transaction_uuids');
      await safeDelete('deleted_period_logs');
      await safeDelete('folders');
      await safeDelete('note_templates');
      await safeDelete('daily_health_logs');
      // Built-in categories and contacts are kept, but we replace custom ones
      await txn.delete('category_definitions', where: 'isBuiltIn = 0');
      await txn.delete('sms_contacts', where: 'isBuiltIn = 0');

      final txOldToNewId = <int, int>{};
      final txUuidToNewId = <String, int>{};

      if (data.containsKey('transactions') && data['transactions'] is List) {
        final allowedTxCols = await allowedCols('transactions');
        for (final row in data['transactions']) {
          if (row is! Map) continue;
          final rawMap = Map<String, Object?>.from(row);
          final oldIdRaw = rawMap['_id'];
          final int? oldId = oldIdRaw is int ? oldIdRaw : int.tryParse(oldIdRaw?.toString() ?? '');
          final map = Map<String, Object?>.from(rawMap)..remove('_id');
          if (map['isExpense'] is bool) {
            map['isExpense'] = (map['isExpense'] as bool) ? 1 : 0;
          }
          if (map['isAiRefined'] is bool) {
            map['isAiRefined'] = (map['isAiRefined'] as bool) ? 1 : 0;
          }
          if (!map.containsKey('category') || map['category'] == null) {
            map['category'] = 'Other';
          }
          filterCols(map, allowedTxCols);
          final newId = await txn.insert('transactions', map, conflictAlgorithm: ConflictAlgorithm.replace);
          if (oldId != null) {
            txOldToNewId[oldId] = newId;
          }
          final uuidStr = map['uuid']?.toString();
          if (uuidStr != null && uuidStr.isNotEmpty) {
            txUuidToNewId[uuidStr] = newId;
          }
        }
      }

      final batch = txn.batch();

      if (data.containsKey('deletedNotes') && data['deletedNotes'] is List) {
        final cols = await allowedCols('deleted_notes');
        for (final row in data['deletedNotes']) {
          if (row is Map) {
            batch.insert(
              'deleted_notes',
              filterCols(Map<String, Object?>.from(row), cols),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
      if (data.containsKey('deletedTransactionSmsIds') && data['deletedTransactionSmsIds'] is List) {
        final cols = await allowedCols('deleted_transaction_sms_ids');
        for (final row in data['deletedTransactionSmsIds']) {
          if (row is Map) {
            batch.insert(
              'deleted_transaction_sms_ids',
              filterCols(Map<String, Object?>.from(row), cols),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
      if (data.containsKey('deletedTransactionUuids') && data['deletedTransactionUuids'] is List) {
        final cols = await allowedCols('deleted_transaction_uuids');
        for (final row in data['deletedTransactionUuids']) {
          if (row is Map) {
            batch.insert(
              'deleted_transaction_uuids',
              filterCols(Map<String, Object?>.from(row), cols),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
      if (data.containsKey('deletedPeriodLogs') && data['deletedPeriodLogs'] is List) {
        final cols = await allowedCols('deleted_period_logs');
        for (final row in data['deletedPeriodLogs']) {
          if (row is Map) {
            batch.insert(
              'deleted_period_logs',
              filterCols(Map<String, Object?>.from(row), cols),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }

      final insertedNoteIds = <String>{};
      if (data.containsKey('notes') && data['notes'] is List) {
        final allowedNoteCols = await allowedCols('notes');
        for (final row in data['notes']) {
          if (row is! Map) continue;
          final map = Map<String, Object?>.from(row)..remove('tags');
          final id = map['id']?.toString();
          if (id == null || id.isEmpty) continue;
          if (map['isArchived'] is bool) {
            map['isArchived'] = (map['isArchived'] as bool) ? 1 : 0;
          }
          if (map['isPinned'] is bool) {
            map['isPinned'] = (map['isPinned'] as bool) ? 1 : 0;
          }
          if (map['isLocked'] is bool) {
            map['isLocked'] = (map['isLocked'] as bool) ? 1 : 0;
          }
          map['title'] ??= '';
          map['content'] ??= '';
          map['dateCreated'] ??= map['dateModified'] ?? DateTime.now().toIso8601String();
          map['dateModified'] ??= map['dateCreated'];
          map['color'] ??= 0;
          map['isPinned'] ??= 0;
          map['isArchived'] ??= 0;
          map['isLocked'] ??= 0;
          if (!map.containsKey('previewText') || map['previewText'] == null) {
            final content = map['content'] as String? ?? '';
            map['previewText'] = RichTextUtils.contentToPlainText(content, maxLines: 6);
          }
          if (!map.containsKey('searchText') || map['searchText'] == null) {
            final content = map['content'] as String? ?? '';
            map['searchText'] = RichTextUtils.contentToSearchText(content);
          }
          if (!map.containsKey('category') || map['category'] == null || (map['category'] as String).isEmpty) {
            map['category'] = 'Notes';
          }
          filterCols(map, allowedNoteCols);
          insertedNoteIds.add(id);
          batch.insert('notes', map, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (data.containsKey('tags') && data['tags'] is List) {
        final allowedTagCols = await allowedCols('tags');
        for (final row in data['tags']) {
          if (row is! Map) continue;
          final map = filterCols(Map<String, Object?>.from(row), allowedTagCols);
          if (map['name'] != null) {
            batch.insert('tags', map, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
      if (data.containsKey('noteTags') && data['noteTags'] is List) {
        final allowedNtCols = await allowedCols('note_tags');
        for (final row in data['noteTags']) {
          if (row is! Map) continue;
          final map = filterCols(Map<String, Object?>.from(row), allowedNtCols);
          final noteId = map['note_id']?.toString();
          final tagName = map['tag_name']?.toString();
          if (noteId == null ||
              noteId.isEmpty ||
              !insertedNoteIds.contains(noteId) ||
              tagName == null ||
              tagName.isEmpty) {
            continue;
          }
          batch.insert('tags', {'name': tagName, 'color': 0xFF607D8B}, conflictAlgorithm: ConflictAlgorithm.ignore);
          batch.insert('note_tags', map, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      } else if (data.containsKey('notes') && data['notes'] is List) {
        for (final row in data['notes']) {
          if (row is! Map) continue;
          final id = row['id']?.toString();
          final tagsJson = row['tags'] as String?;
          if (id != null && id.isNotEmpty && insertedNoteIds.contains(id) && tagsJson != null) {
            try {
              final List<dynamic> tags = jsonDecode(tagsJson);
              for (final tag in tags) {
                final tagName = tag.toString().trim();
                if (tagName.isNotEmpty) {
                  batch.insert('tags', {'name': tagName, 'color': 0xFF607D8B}, conflictAlgorithm: ConflictAlgorithm.ignore);
                  batch.insert('note_tags', {'note_id': id, 'tag_name': tagName}, conflictAlgorithm: ConflictAlgorithm.ignore);
                }
              }
            } catch (_) {}
          }
        }
      }
      if (data.containsKey('recurringRules') && data['recurringRules'] is List) {
        final allowedRuleCols = await allowedCols('recurring_rules');
        for (final row in data['recurringRules']) {
          if (row is! Map) continue;
          final map = Map<String, Object?>.from(row);
          if (map['isExpense'] is bool) {
            map['isExpense'] = (map['isExpense'] as bool) ? 1 : 0;
          }
          filterCols(map, allowedRuleCols);
          batch.insert('recurring_rules', map, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (data.containsKey('categoryDefinitions') && data['categoryDefinitions'] is List) {
        final allowedCatCols = await allowedCols('category_definitions');
        for (final row in data['categoryDefinitions']) {
          if (row is! Map) continue;
          final map = Map<String, Object?>.from(row);
          if (map['isBuiltIn'] is bool) {
            map['isBuiltIn'] = (map['isBuiltIn'] as bool) ? 1 : 0;
          }
          filterCols(map, allowedCatCols);
          batch.insert('category_definitions', map, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (data.containsKey('smsContacts') && data['smsContacts'] is List) {
        final allowedSmsCols = await allowedCols('sms_contacts');
        for (final row in data['smsContacts']) {
          if (row is! Map) continue;
          final map = Map<String, Object?>.from(row);
          if (map['isBuiltIn'] is bool) {
            map['isBuiltIn'] = (map['isBuiltIn'] as bool) ? 1 : 0;
          }
          if (map['isBlocked'] is bool) {
            map['isBlocked'] = (map['isBlocked'] as bool) ? 1 : 0;
          }
          filterCols(map, allowedSmsCols);
          batch.insert('sms_contacts', map, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (data.containsKey('periodLogs')) {
        final allowedPeriodCols = await allowedCols('period_logs');
        for (final row in data['periodLogs']) {
          final map = filterCols(Map<String, Object?>.from(row), allowedPeriodCols);
          batch.insert('period_logs', map, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      final insertedBillIds = <String>{};
      if (data.containsKey('splitBills') && data['splitBills'] is List) {
        final allowedBillCols = await allowedCols('split_bills');
        for (final row in data['splitBills']) {
          if (row is Map) {
            final map = Map<String, Object?>.from(row);
            final id = map['id']?.toString();
            if (id == null || id.isEmpty) continue;
            if (map['isPayerUser'] is bool) {
              map['isPayerUser'] = (map['isPayerUser'] as bool) ? 1 : 0;
            }
            map['title'] ??= '';
            map['totalAmount'] ??= 0.0;
            map['payerName'] ??= 'You';
            map['date'] ??= DateTime.now().toIso8601String();
            map['isPayerUser'] ??= 1;
            map['splitMode'] ??= 'equal';
            map['status'] ??= 'unsettled';
            final rawTxId = map['transactionId'];
            final int? oldTxId = rawTxId is int ? rawTxId : int.tryParse(rawTxId?.toString() ?? '');
            final txUuid = map['transactionUuid']?.toString();
            map['transactionId'] =
                (txUuid != null && txUuid.isNotEmpty ? txUuidToNewId[txUuid] : null) ??
                (oldTxId != null ? txOldToNewId[oldTxId] : null);
            filterCols(map, allowedBillCols);
            insertedBillIds.add(id);
            batch.insert('split_bills', map, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
      if (data.containsKey('splitParticipants') && data['splitParticipants'] is List) {
        final allowedPartCols = await allowedCols('split_participants');
        for (final row in data['splitParticipants']) {
          if (row is Map) {
            final map = Map<String, Object?>.from(row);
            final id = map['id']?.toString();
            final billId = map['billId']?.toString();
            if (id == null ||
                id.isEmpty ||
                billId == null ||
                billId.isEmpty ||
                !insertedBillIds.contains(billId)) {
              continue;
            }
            if (map['hasPaid'] is bool) {
              map['hasPaid'] = (map['hasPaid'] as bool) ? 1 : 0;
            }
            map['contactName'] ??= '';
            map['shareAmount'] ??= 0.0;
            map['hasPaid'] ??= 0;
            final rawSettleId = map['settlementTransactionId'];
            final int? oldSettleId =
                rawSettleId is int ? rawSettleId : int.tryParse(rawSettleId?.toString() ?? '');
            final settleUuid = map['settlementTransactionUuid']?.toString();
            map['settlementTransactionId'] =
                (settleUuid != null && settleUuid.isNotEmpty ? txUuidToNewId[settleUuid] : null) ??
                (oldSettleId != null ? txOldToNewId[oldSettleId] : null);
            filterCols(map, allowedPartCols);
            batch.insert('split_participants', map, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
      if (data.containsKey('splitContacts') && data['splitContacts'] is List) {
        final allowedContactCols = await allowedCols('split_contacts');
        for (final row in data['splitContacts']) {
          if (row is Map) {
            batch.insert(
              'split_contacts',
              filterCols(Map<String, Object?>.from(row), allowedContactCols),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }
      final savingsGoalsList = data['savingsGoals'] ?? data['savings_goals'];
      if (savingsGoalsList is List) {
        final allowedGoalCols = await allowedCols('savings_goals');
        for (final row in savingsGoalsList) {
          if (row is Map) {
            final map = Map<String, Object?>.from(row);
            if (map['isCompleted'] is bool) {
              map['isCompleted'] = (map['isCompleted'] as bool) ? 1 : 0;
            }
            map['createdAt'] ??= DateTime.now().toIso8601String();
            filterCols(map, allowedGoalCols);
            batch.insert('savings_goals', map, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
      final foldersList = data['folders'];
      if (foldersList is List) {
        final allowedFolderCols = await allowedCols('folders');
        for (final row in foldersList) {
          if (row is Map) {
            final map = filterCols(Map<String, Object?>.from(row), allowedFolderCols);
            if (map['name'] != null) {
              batch.insert('folders', map, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
      }
      final templatesList = data['noteTemplates'] ?? data['note_templates'];
      if (templatesList is List) {
        final allowedTemplateCols = await allowedCols('note_templates');
        for (final row in templatesList) {
          if (row is Map) {
            final map = filterCols(Map<String, Object?>.from(row), allowedTemplateCols);
            if (map['id'] != null) {
              batch.insert('note_templates', map, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
      }
      final dailyHealthList = data['dailyHealthLogs'] ?? data['daily_health_logs'];
      if (dailyHealthList is List) {
        final allowedHealthCols = await allowedCols('daily_health_logs');
        for (final row in dailyHealthList) {
          if (row is Map) {
            final map = filterCols(Map<String, Object?>.from(row), allowedHealthCols);
            if (map['dateKey'] != null) {
              batch.insert('daily_health_logs', map, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
      }

      await batch.commit(noResult: true);
    });
    }

    if (context != null && context.mounted) {
      final noteProvider = Provider.of<NoteProvider>(context, listen: false);
      final financeProvider = Provider.of<FinancialManagerProvider>(context, listen: false);
      final splitProvider = Provider.of<SplitBillProvider>(context, listen: false);
      final savingsGoalProvider = Provider.of<SavingsGoalProvider>(context, listen: false);
      final periodProvider = Provider.of<PeriodTrackerProvider>(context, listen: false);
      final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);

      if (data.containsKey('settings') && data['settings'] is Map) {
        await settingsProvider.restoreFromBackupMap(
          Map<String, dynamic>.from(data['settings'] as Map),
        );
      }

      await TransactionCategory.reload();
      await SmsService.reloadSmsContacts();
      await WidgetHelper.updateWidgetData();
      await WidgetHelper.updateTodoWidgetData();

      try {
        await noteProvider.refreshNotes();
      } catch (e) {
        debugPrint('NoteProvider refresh error: $e');
      }

      try {
        await financeProvider.refresh();
      } catch (e) {
        debugPrint('FinancialManagerProvider refresh error: $e');
      }

      try {
        await splitProvider.loadSplitBills(showLoading: false);
      } catch (e) {
        debugPrint('SplitBillProvider refresh error: $e');
      }

      try {
        await savingsGoalProvider.loadGoals();
      } catch (e) {
        debugPrint('SavingsGoalProvider refresh error: $e');
      }

      try {
        await periodProvider.loadData();
      } catch (e) {
        debugPrint('PeriodTrackerProvider refresh error: $e');
      }

      FinancialManagerScreen.refreshNotifier.value = DateTime.now().millisecondsSinceEpoch;
    } else {
      await TransactionCategory.reload();
      await SmsService.reloadSmsContacts();
      await WidgetHelper.updateWidgetData();
      await WidgetHelper.updateTodoWidgetData();
      FinancialManagerScreen.refreshNotifier.value = DateTime.now().millisecondsSinceEpoch;
    }
  }

  static Future<void> exportTransactionsToCsv(BuildContext context) async {
    try {
      final transactions = await TransactionRepository.instance.readAllTransactions();
      if (transactions.isEmpty) {
        if (context.mounted) {
          AppSnackBar.showInfo(
            context,
            message: 'No transactions to export',
          );
        }
        return;
      }

      final csvBuffer = StringBuffer();
      // Write headers matching the fields of TransactionModel
      csvBuffer.writeln('ID,Date,Amount,Type,Category,Description,SMS ID');

      for (final TransactionModel tx in transactions) {
        final id = tx.id?.toString() ?? '';
        final date = tx.date.toIso8601String();
        final amount = tx.amount.toString();
        final type = tx.isExpense ? 'Expense' : 'Income';
        final category = _escapeCsvValue(tx.category);
        final description = _escapeCsvValue(tx.description);
        final smsId = tx.smsId != null ? _escapeCsvValue(tx.smsId!) : '';

        csvBuffer.writeln('$id,$date,$amount,$type,$category,$description,$smsId');
      }

      String? dir;
      if (!kIsWeb && !Platform.isIOS) {
        try {
          dir = await AppLockScreen.withLockIgnored(
            () => FilePicker.platform.getDirectoryPath(),
          );
        } catch (_) {
          dir = null;
        }
      }

      final dateStr = DateTime.now().toString().replaceAll(RegExp(r'[: ]'), '_').split('.')[0];

      if (dir != null) {
        final file = File('$dir/transactions_export_$dateStr.csv');
        await file.writeAsString(csvBuffer.toString());
        if (context.mounted) {
          AppSnackBar.showSuccess(
            context,
            message: 'Transactions exported to ${file.path}',
          );
        }
      } else {
        // Fallback to temp file + Share sheet if directory picker is unavailable or cancelled
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/transactions_export_$dateStr.csv');
        await file.writeAsString(csvBuffer.toString());
        final origin = context.mounted
            ? AppShareHelper.shareOriginFromContext(context)
            : AppShareHelper.shareOriginFromContext(null);
        await AppLockScreen.withLockIgnored(
          () => Share.shareXFiles(
            [XFile(file.path)],
            text: 'Transaction Ledger Export ($dateStr)',
            sharePositionOrigin: origin,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          message: 'Export failed: $e',
        );
      }
    }
  }

  static String _escapeCsvValue(String value) {
    if (value.contains('"') || value.contains(',') || value.contains('\n') || value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  @visibleForTesting
  static List<Map<String, dynamic>> parseCsvBufferForTest(
    String content, {
    List<String> knownCategories = const [],
  }) =>
      _parseCsvBufferInIsolate(content, knownCategories: knownCategories);

  @visibleForTesting
  static List<String> parseCsvLineForTest(String line) => _parseCsvLine(line);

  static Map<String, int> _resolveCsvColumns(List<String> headerFields) {
    final map = <String, int>{};
    for (int i = 0; i < headerFields.length; i++) {
      final h = headerFields[i].trim().toLowerCase();
      if (h == 'id' || h == '_id') {
        map.putIfAbsent('id', () => i);
      } else if (h.contains('date')) {
        map.putIfAbsent('date', () => i);
      } else if (h.contains('amount') || h == 'value') {
        map.putIfAbsent('amount', () => i);
      } else if (h == 'type' || h.contains('kind')) {
        map.putIfAbsent('type', () => i);
      } else if (h.contains('category')) {
        map.putIfAbsent('category', () => i);
      } else if (h.contains('desc') || h.contains('memo') || h.contains('title')) {
        map.putIfAbsent('description', () => i);
      } else if (h.contains('sms')) {
        map.putIfAbsent('smsId', () => i);
      }
    }
    return map;
  }

  static List<Map<String, dynamic>> _parseCsvBufferInIsolate(
    String content, {
    List<String> knownCategories = const [],
  }) {
    final lines = const LineSplitter().convert(content);
    final results = <Map<String, dynamic>>[];
    final categories = knownCategories.isNotEmpty ? knownCategories : TransactionCategory.all;
    final categoryLowerMap = {for (final c in categories) c.toLowerCase(): c};

    Map<String, int>? colMap;
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      final fields = _parseCsvLine(line);
      if (i == 0 || (colMap == null && results.isEmpty)) {
        final lower = line.toLowerCase();
        if (lower.contains('date') ||
            lower.contains('amount') ||
            lower.contains('description')) {
          colMap = _resolveCsvColumns(fields);
          continue;
        }
      }
      if (fields.length < 3) continue;

      DateTime? date;
      double? amount;
      bool isExpense = true;
      String category = 'Other';
      String description = 'CSV Imported';
      String? smsId;

      if (colMap != null && colMap.containsKey('amount')) {
        final amtIdx = colMap['amount']!;
        if (amtIdx < fields.length) {
          final parsedAmt = double.tryParse(fields[amtIdx].trim().replaceAll(',', ''));
          if (parsedAmt != null && parsedAmt != 0) {
            if (parsedAmt < 0) isExpense = true;
            amount = parsedAmt.abs();
          }
        }
        final dateIdx = colMap['date'];
        if (dateIdx != null && dateIdx < fields.length) {
          date = DateTime.tryParse(fields[dateIdx].trim());
        }
        final typeIdx = colMap['type'];
        if (typeIdx != null && typeIdx < fields.length) {
          final tLower = fields[typeIdx].trim().toLowerCase();
          if (tLower == 'income' || tLower == 'credit') {
            isExpense = false;
          } else if (tLower == 'expense' || tLower == 'debit') {
            isExpense = true;
          }
        }
        final catIdx = colMap['category'];
        if (catIdx != null && catIdx < fields.length) {
          final rawCat = fields[catIdx].trim();
          if (rawCat.isNotEmpty) {
            category = categoryLowerMap[rawCat.toLowerCase()] ?? rawCat;
          }
        }
        final descIdx = colMap['description'];
        if (descIdx != null && descIdx < fields.length) {
          final rawDesc = fields[descIdx].trim();
          if (rawDesc.isNotEmpty) {
            description = rawDesc;
          }
        }
        final smsIdx = colMap['smsId'];
        if (smsIdx != null && smsIdx < fields.length) {
          final rawSms = fields[smsIdx].trim();
          if (rawSms.isNotEmpty) {
            smsId = rawSms;
          }
        }
      } else {
        final idIdx = colMap?['id'];
        for (int fIdx = 0; fIdx < fields.length; fIdx++) {
          if (idIdx != null && fIdx == idIdx) continue;
          final trimmed = fields[fIdx].trim();
          if (date == null) {
            final parsedDate = DateTime.tryParse(trimmed);
            if (parsedDate != null) {
              date = parsedDate;
              continue;
            }
          }
          if (amount == null && (trimmed.contains('.') || RegExp(r'^-?[\d,]+(\.\d+)?$').hasMatch(trimmed))) {
            final parsedAmt = double.tryParse(trimmed.replaceAll(',', ''));
            if (parsedAmt != null && parsedAmt > 0) {
              amount = parsedAmt;
              continue;
            }
          }
          if (trimmed.toLowerCase() == 'income' || trimmed.toLowerCase() == 'credit') {
            isExpense = false;
          } else if (trimmed.toLowerCase() == 'expense' || trimmed.toLowerCase() == 'debit') {
            isExpense = true;
          } else if (category == 'Other' && categoryLowerMap.containsKey(trimmed.toLowerCase())) {
            category = categoryLowerMap[trimmed.toLowerCase()]!;
          } else if (description == 'CSV Imported' &&
              trimmed.isNotEmpty &&
              double.tryParse(trimmed.replaceAll(',', '')) == null) {
            description = trimmed;
          }
        }
      }

      if (amount != null) {
        results.add({
          'amount': amount,
          'description': description,
          'date': (date ?? DateTime.now()).toIso8601String(),
          'isExpense': isExpense,
          'category': category,
          if (smsId != null) 'smsId': smsId,
        });
      }
    }
    return results;
  }

  static Future<void> importTransactionsFromCsv(BuildContext context) async {
    try {
      FilePickerResult? result;
      try {
        result = await AppLockScreen.withLockIgnored(
          () => FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['csv', 'txt'],
          ),
        );
      } catch (e) {
        debugPrint('CSV pickFiles error: $e');
      }
      if (result == null || result.files.isEmpty || result.files.single.path == null) return;
      final file = File(result.files.single.path!);
      if (!await file.exists()) return;
      final content = await file.readAsString();
      if (content.trim().isEmpty) return;

      final knownCategories = List<String>.from(TransactionCategory.allNames);
      final repository = TransactionRepository.instance;

      final parsedData = kIsWeb
          ? _parseCsvBufferInIsolate(content, knownCategories: knownCategories)
          : await Isolate.run(() => _parseCsvBufferInIsolate(content, knownCategories: knownCategories));

      final models = parsedData
          .map((item) => TransactionModel(
                amount: item['amount'] as double,
                description: item['description'] as String,
                date: DateTime.parse(item['date'] as String),
                isExpense: item['isExpense'] as bool,
                category: item['category'] as String,
                smsId: item['smsId'] as String?,
              ))
          .toList();
      final importedCount = await repository.bulkInsertTransactions(models);

      await WidgetHelper.updateWidgetData();
      FinancialManagerScreen.refreshNotifier.value = DateTime.now().millisecondsSinceEpoch;
      if (context.mounted) {
        try {
          await Provider.of<FinancialManagerProvider>(context, listen: false).refresh();
        } catch (e) {
          debugPrint('FinancialManagerProvider refresh error after CSV import: $e');
        }
      }

      if (context.mounted) {
        AppSnackBar.showSuccess(
          context,
          message: 'Successfully imported $importedCount transactions from CSV',
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          message: 'CSV import failed: $e',
        );
      }
    }
  }

  static List<String> _parseCsvLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    bool insideQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (insideQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          insideQuotes = !insideQuotes;
        }
      } else if (char == ',' && !insideQuotes) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    result.add(buffer.toString());
    return result;
  }

  /// Triggers an immediate auto-backup run on demand and updates SettingsProvider state.
  static Future<bool> performAutoBackupNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final successBar = AppSnackBar.build(
      context,
      message: 'Auto-backup completed and safely saved',
      type: SnackBarType.success,
    );
    final failBar = AppSnackBar.build(
      context,
      message: 'Auto-backup failed. Check storage permissions.',
      type: SnackBarType.error,
    );

    try {
      final success = await performAutoBackup();
      if (context.mounted) {
        final settings = Provider.of<SettingsProvider>(context, listen: false);
        final prefs = await SharedPreferences.getInstance();
        final lastBackupStr = prefs.getString('lastAutoBackupTime');
        if (lastBackupStr != null) {
          settings.updateLastAutoBackupTime(DateTime.tryParse(lastBackupStr));
        }
      }
      messenger.showSnackBar(success ? successBar : failBar);
      return success;
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showWithMessenger(
          messenger,
          context: context,
          message: 'Auto-backup error: $e',
          type: SnackBarType.error,
        );
      }
      return false;
    }
  }
}
