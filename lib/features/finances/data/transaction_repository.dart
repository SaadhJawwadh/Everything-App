import 'dart:async';
import 'dart:convert';
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../../../data/database_helper.dart';
import '../../../data/database_seed.dart';
import '../../../data/category_constants.dart';
import '../../../data/transaction_model.dart';
import '../../../data/database_constants.dart';
import '../../../data/category_definition.dart';
import '../../../data/sms_contact.dart';
import '../../../utils/widget_helper.dart';
import '../../../services/notification_service.dart';
import '../../sync/providers/p2p_sync_provider.dart';
import 'package:note_taking_app/services/hybrid_local_ai_service.dart';

class TransactionRepository {
  static final TransactionRepository instance = TransactionRepository._init();
  TransactionRepository._init();
  factory TransactionRepository() => instance;

  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Future<Database> get _db async => await _dbHelper.database;

  Future<TransactionModel> createTransaction(
    TransactionModel transaction, {
    bool updateWidgets = true,
  }) async {
    final db = await _db;
    final id = await db.insert(TableNames.transactions, transaction.toJson());
    final result = transaction.copy(id: id);
    if (updateWidgets) {
      await WidgetHelper.updateWidgetData();
    }
    if (result.isExpense && !result.isTransfer) {
      await NotificationService.checkBudgetThresholdsForCategory(result.category);
    }
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return result;
  }

  /// Inserts two matching transfer records (withdrawal and deposit) atomically in a single transaction.
  Future<List<TransactionModel>> createTransferTransactions({
    required TransactionModel withdrawal,
    required TransactionModel deposit,
  }) async {
    final db = await _db;
    final results = await db.transaction((txn) async {
      final wId = await txn.insert(TableNames.transactions, withdrawal.toJson());
      final dId = await txn.insert(TableNames.transactions, deposit.toJson());
      return [withdrawal.copy(id: wId), deposit.copy(id: dId)];
    });
    await WidgetHelper.updateWidgetData();
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return results;
  }

  Future<TransactionModel?> createSmsTransaction(
    TransactionModel transaction, {
    bool bypassTombstones = false,
    bool updateWidgets = true,
  }) async {
    final db = await _db;
    final smsId = transaction.smsId;

    if (smsId != null && smsId.isNotEmpty) {
      if (!bypassTombstones) {
        if (await smsExists(smsId)) {
          return null;
        }
      } else {
        await db.delete(
          TableNames.deletedTransactionSmsIds,
          where: 'smsId = ?',
          whereArgs: [smsId],
        );
      }
    }

    final id = await db.insert(
      TableNames.transactions,
      transaction.toJson(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id > 0) {
      final result = transaction.copy(id: id);
      if (updateWidgets) {
        await WidgetHelper.updateWidgetData();
      }
      return result;
    }
    return null;
  }

  Future<TransactionModel?> readTransaction(int id) async {
    final db = await _db;
    final maps = await db.query(TableNames.transactions, columns: TransactionFields.values, where: '${TransactionFields.id} = ?', whereArgs: [id]);
    return maps.isNotEmpty ? TransactionModel.fromJson(maps.first) : null;
  }

  Future<List<TransactionModel>> readAllTransactions({bool includeDeleted = false}) async {
    final db = await _db;
    final where = includeDeleted ? null : '${TransactionFields.deletedAt} IS NULL';
    final result = await db.query(TableNames.transactions, where: where, orderBy: '${TransactionFields.date} DESC');
    return result.map((json) => TransactionModel.fromJson(json)).toList();
  }

  /// Reconciles recurring rules against existing manual or SMS transactions within a ±2 day cycle window.
  Future<TransactionModel?> findMatchingRecurringTransaction({
    required double amount,
    required String description,
    required String category,
    required DateTime targetDate,
    required bool isExpense,
    Duration window = const Duration(days: 2),
  }) async {
    final db = await _db;
    final rawStart = targetDate.subtract(window);
    final rawEnd = targetDate.add(window);
    final startDate = DateTime(rawStart.year, rawStart.month, rawStart.day)
        .toIso8601String();
    final endDate = DateTime(rawEnd.year, rawEnd.month, rawEnd.day, 23, 59, 59, 999)
        .toIso8601String();

    final result = await db.query(
      TableNames.transactions,
      where: '${TransactionFields.deletedAt} IS NULL '
          'AND ${TransactionFields.isExpense} = ? '
          'AND ${TransactionFields.date} >= ? '
          'AND ${TransactionFields.date} <= ?',
      whereArgs: [isExpense ? 1 : 0, startDate, endDate],
    );

    final descLower = description.toLowerCase().trim();
    for (final map in result) {
      final tx = TransactionModel.fromJson(map);
      // Check amount within 1% tolerance or less than 1.0 currency unit difference
      final amountDiff = (tx.amount - amount).abs();
      final isAmountMatch = amountDiff <= (amount * 0.01) || amountDiff < 1.0;
      if (!isAmountMatch) continue;

      final txDescLower = tx.description.toLowerCase().trim();
      final isCategoryMatch = tx.category.toLowerCase() == category.toLowerCase();
      final isDescMatch = descLower.isNotEmpty &&
          txDescLower.isNotEmpty &&
          (descLower.contains(txDescLower) ||
              txDescLower.contains(descLower) ||
              descLower
                  .split(RegExp(r'\s+'))
                  .any((w) => w.length > 3 && txDescLower.contains(w)));

      final isSmsImported = tx.smsId != null && tx.smsId!.isNotEmpty;
      if (isDescMatch || (isSmsImported && isCategoryMatch)) {
        return tx;
      }
    }
    return null;
  }

  Future<List<TransactionModel>> readTrashedTransactions() async {
    final db = await _db;
    final result = await db.query(
      TableNames.transactions,
      where: '${TransactionFields.deletedAt} IS NOT NULL',
      orderBy: '${TransactionFields.deletedAt} DESC',
    );
    return result.map((json) => TransactionModel.fromJson(json)).toList();
  }

  Future<int> updateTransaction(TransactionModel transaction) async {
    final db = await _db;
    final updatedTx = transaction.copy(dateModified: DateTime.now());
    final count = await db.update(TableNames.transactions, updatedTx.toJson(), where: '${TransactionFields.id} = ?', whereArgs: [transaction.id]);
    if (count > 0) {
      HybridLocalAiService().invalidateHistoryCache();
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return count;
  }

  Future<int> softDeleteTransaction(int id) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final count = await db.update(
      TableNames.transactions,
      {
        TransactionFields.deletedAt: now,
        TransactionFields.dateModified: now,
      },
      where: '${TransactionFields.id} = ?',
      whereArgs: [id],
    );
    if (count > 0) {
      await db.update(
        TableNames.splitBills,
        {SplitBillFields.deletedAt: now},
        where: '${SplitBillFields.transactionId} = ? AND ${SplitBillFields.deletedAt} IS NULL',
        whereArgs: [id],
      );
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return count;
  }

  Future<int> restoreTransaction(int id) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final count = await db.rawUpdate(
      'UPDATE ${TableNames.transactions} SET ${TransactionFields.deletedAt} = NULL, ${TransactionFields.dateModified} = ? WHERE ${TransactionFields.id} = ?',
      [now, id],
    );
    if (count > 0) {
      await db.rawUpdate(
        'UPDATE ${TableNames.splitBills} SET ${SplitBillFields.deletedAt} = NULL WHERE ${SplitBillFields.transactionId} = ?',
        [id],
      );
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return count;
  }

  /// Atomically soft-deletes multiple transactions by ID.
  Future<int> bulkDeleteTransactions(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    int total = 0;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final chunk = ids.sublist(i, (i + 500).clamp(0, ids.length));
        final placeholders = List.filled(chunk.length, '?').join(',');
        total += await txn.update(
          TableNames.transactions,
          {
            TransactionFields.deletedAt: now,
            TransactionFields.dateModified: now,
          },
          where: '${TransactionFields.id} IN ($placeholders)',
          whereArgs: chunk,
        );
        await txn.update(
          TableNames.splitBills,
          {SplitBillFields.deletedAt: now},
          where: '${SplitBillFields.transactionId} IN ($placeholders) AND ${SplitBillFields.deletedAt} IS NULL',
          whereArgs: chunk,
        );
      }
    });
    if (total > 0) {
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return total;
  }

  /// Atomically restores multiple soft-deleted transactions by ID.
  Future<int> bulkRestoreTransactions(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    int total = 0;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final chunk = ids.sublist(i, (i + 500).clamp(0, ids.length));
        final placeholders = List.filled(chunk.length, '?').join(',');
        total += await txn.rawUpdate(
          'UPDATE ${TableNames.transactions} SET ${TransactionFields.deletedAt} = NULL, ${TransactionFields.dateModified} = ? WHERE ${TransactionFields.id} IN ($placeholders)',
          [now, ...chunk],
        );
        await txn.rawUpdate(
          'UPDATE ${TableNames.splitBills} SET ${SplitBillFields.deletedAt} = NULL WHERE ${SplitBillFields.transactionId} IN ($placeholders)',
          chunk,
        );
      }
    });
    if (total > 0) {
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return total;
  }

  /// Atomically updates the category for multiple transactions by ID.
  Future<int> bulkUpdateCategory(List<int> ids, String category) async {
    if (ids.isEmpty) return 0;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    int total = 0;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final chunk = ids.sublist(i, (i + 500).clamp(0, ids.length));
        final placeholders = List.filled(chunk.length, '?').join(',');
        total += await txn.update(
          TableNames.transactions,
          {
            TransactionFields.category: category,
            TransactionFields.isAiRefined: 1,
            TransactionFields.dateModified: now,
          },
          where: '${TransactionFields.id} IN ($placeholders) AND ${TransactionFields.deletedAt} IS NULL',
          whereArgs: chunk,
        );
      }
    });
    if (total > 0) {
      HybridLocalAiService().invalidateHistoryCache();
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return total;
  }

  /// Atomically updates the account (daily vs savings) for multiple transactions by ID.
  Future<int> bulkUpdateAccount(List<int> ids, String account) async {
    if (ids.isEmpty) return 0;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    int total = 0;
    await db.transaction((txn) async {
      for (int i = 0; i < ids.length; i += 500) {
        final chunk = ids.sublist(i, (i + 500).clamp(0, ids.length));
        final placeholders = List.filled(chunk.length, '?').join(',');
        total += await txn.update(
          TableNames.transactions,
          {
            TransactionFields.account: account,
            TransactionFields.dateModified: now,
          },
          where: '${TransactionFields.id} IN ($placeholders) AND ${TransactionFields.deletedAt} IS NULL',
          whereArgs: chunk,
        );
      }
    });
    if (total > 0) {
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return total;
  }

  Future<int> permanentlyDeleteTransaction(int id) async {
    final db = await _db;
    final txn = await readTransaction(id);
    final now = DateTime.now().toIso8601String();
    if (txn != null && txn.smsId != null && txn.smsId!.isNotEmpty) {
      await db.insert(
        TableNames.deletedTransactionSmsIds,
        {
          'smsId': txn.smsId,
          'deletedAt': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    if (txn != null && txn.uuid != null && txn.uuid!.isNotEmpty) {
      try {
        await db.insert(
          TableNames.deletedTransactionUuids,
          {
            'uuid': txn.uuid,
            'deletedAt': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (_) {}
    }
    final count = await db.delete(TableNames.transactions, where: '${TransactionFields.id} = ?', whereArgs: [id]);
    if (count > 0) {
      await db.update(
        TableNames.splitBills,
        {
          SplitBillFields.transactionId: null,
          SplitBillFields.transactionUuid: null,
        },
        where: '${SplitBillFields.transactionId} = ?',
        whereArgs: [id],
      );
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return count;
  }

  Future<int> deleteTransaction(int id, {bool soft = true}) async {
    if (soft) {
      return await softDeleteTransaction(id);
    } else {
      return await permanentlyDeleteTransaction(id);
    }
  }

  Future<int> emptyTrash() async {
    final db = await _db;
    final trashed = await readTrashedTransactions();
    final now = DateTime.now().toIso8601String();
    final count = await db.transaction((txn) async {
      final batch = txn.batch();
      for (final t in trashed) {
        if (t.smsId != null && t.smsId!.isNotEmpty) {
          batch.insert(
            TableNames.deletedTransactionSmsIds,
            {
              'smsId': t.smsId,
              'deletedAt': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        if (t.uuid != null && t.uuid!.isNotEmpty) {
          batch.insert(
            TableNames.deletedTransactionUuids,
            {
              'uuid': t.uuid,
              'deletedAt': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await batch.commit(noResult: true);
      return await txn.delete(
        TableNames.transactions,
        where: '${TransactionFields.deletedAt} IS NOT NULL',
      );
    });
    if (count > 0) {
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return count;
  }

  Future<int> clearOldTransactionTrash({int days = 30}) async {
    final db = await _db;
    final cutoff = DateTime.now().subtract(Duration(days: days)).toIso8601String();
    final oldRows = await db.query(
      TableNames.transactions,
      where: '${TransactionFields.deletedAt} IS NOT NULL AND ${TransactionFields.deletedAt} < ?',
      whereArgs: [cutoff],
    );
    final now = DateTime.now().toIso8601String();
    final count = await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in oldRows) {
        final smsId = row[TransactionFields.smsId] as String?;
        if (smsId != null && smsId.isNotEmpty) {
          batch.insert(
            TableNames.deletedTransactionSmsIds,
            {
              'smsId': smsId,
              'deletedAt': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        final uuid = row[TransactionFields.uuid] as String?;
        if (uuid != null && uuid.isNotEmpty) {
          batch.insert(
            TableNames.deletedTransactionUuids,
            {
              'uuid': uuid,
              'deletedAt': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await batch.commit(noResult: true);
      return await txn.delete(
        TableNames.transactions,
        where: '${TransactionFields.deletedAt} IS NOT NULL AND ${TransactionFields.deletedAt} < ?',
        whereArgs: [cutoff],
      );
    });
    if (count > 0) {
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }
    return count;
  }

  Future<List<TransactionModel>> searchTransactions(String keyword) async {
    final db = await _db;
    final result = await db.query(
      TableNames.transactions,
      where: '(description LIKE ? OR category LIKE ?) AND ${TransactionFields.deletedAt} IS NULL',
      whereArgs: ['%$keyword%', '%$keyword%'],
      orderBy: 'date DESC',
    );
    return result.map((json) => TransactionModel.fromJson(json)).toList();
  }

  Future<TransactionModel?> findReversalTarget(double amount, DateTime date, {int windowDays = 7}) async {
    final db = await _db;
    final windowStart = date.subtract(Duration(days: windowDays)).toIso8601String();
    final windowEnd = date.toIso8601String();
    final rows = await db.query(
      TableNames.transactions,
      where: 'amount = ? AND isExpense = 1 AND smsId IS NOT NULL AND date >= ? AND date <= ? AND ${TransactionFields.deletedAt} IS NULL',
      whereArgs: [amount, windowStart, windowEnd],
      orderBy: '${TransactionFields.date} DESC',
      limit: 1,
    );
    return rows.isNotEmpty ? TransactionModel.fromJson(rows.first) : null;
  }

  Future<bool> smsExists(String smsId) async {
    if (smsId.isEmpty) return false;
    final db = await _db;

    // Check active or soft-deleted transactions table
    final activeCheck = await db.query(
      TableNames.transactions,
      columns: [TransactionFields.id],
      where: '${TransactionFields.smsId} = ?',
      whereArgs: [smsId],
      limit: 1,
    );
    if (activeCheck.isNotEmpty) return true;

    // Check tombstone table for permanently deleted transactions
    final tombstoneCheck = await db.query(
      TableNames.deletedTransactionSmsIds,
      columns: ['smsId'],
      where: 'smsId = ?',
      whereArgs: [smsId],
      limit: 1,
    );
    return tombstoneCheck.isNotEmpty;
  }

  /// Bulk loads all known SMS IDs (active, soft-deleted, and tombstoned when `!bypassTombstones`)
  /// into memory so `SmsService.syncInboxFrom` can check duplicates in O(1) without N+1 queries.
  Future<Set<String>> getKnownSmsIds({bool includeTombstones = true}) async {
    final db = await _db;
    final ids = <String>{};
    final activeRows = await db.query(
      TableNames.transactions,
      columns: [TransactionFields.smsId],
      where: '${TransactionFields.smsId} IS NOT NULL',
    );
    for (final row in activeRows) {
      final id = row[TransactionFields.smsId] as String?;
      if (id != null && id.isNotEmpty) ids.add(id);
    }
    if (includeTombstones) {
      final tombRows = await db.query(
        TableNames.deletedTransactionSmsIds,
        columns: ['smsId'],
      );
      for (final row in tombRows) {
        final id = row['smsId'] as String?;
        if (id != null && id.isNotEmpty) ids.add(id);
      }
    }
    return ids;
  }

  Future<List<Map<String, dynamic>>> getMonthlyTransactionSummary(int months) async {
    if (months <= 0) return [];
    final db = await _db;
    final now = DateTime.now();
    final earliestMonth = DateTime(now.year, now.month - (months - 1), 1);
    final latestEnd = DateTime(now.year, now.month + 1, 1);

    final rows = await db.rawQuery(
      'SELECT substr(date, 1, 7) AS ym, '
      'SUM(CASE WHEN isExpense = 0 THEN amount ELSE 0.0 END) AS totalIncome, '
      'SUM(CASE WHEN isExpense = 1 THEN amount ELSE 0.0 END) AS totalExpense '
      'FROM ${TableNames.transactions} '
      'WHERE date >= ? AND date < ? AND category != ? AND LOWER(category) != ? AND ${TransactionFields.deletedAt} IS NULL '
      'GROUP BY ym',
      [
        earliestMonth.toIso8601String(),
        latestEnd.toIso8601String(),
        '__reversal__',
        'transfer',
      ],
    );

    final byYm = <String, ({double income, double expense})>{};
    for (final r in rows) {
      final ym = r['ym'] as String?;
      if (ym != null) {
        byYm[ym] = (
          income: (r['totalIncome'] as num?)?.toDouble() ?? 0.0,
          expense: (r['totalExpense'] as num?)?.toDouble() ?? 0.0,
        );
      }
    }

    final result = <Map<String, dynamic>>[];
    for (int i = months - 1; i >= 0; i--) {
      final periodStart = DateTime(now.year, now.month - i, 1);
      final ymKey = '${periodStart.year.toString().padLeft(4, '0')}-${periodStart.month.toString().padLeft(2, '0')}';
      final totals = byYm[ymKey];
      result.add({
        'month': periodStart,
        'totalIncome': totals?.income ?? 0.0,
        'totalExpense': totals?.expense ?? 0.0,
      });
    }
    return result;
  }

  Future<Map<String, double>> getAllTimeSummary() async {
    final db = await _db;
    final rows = await db.rawQuery(
        'SELECT SUM(CASE WHEN isExpense = 0 THEN amount ELSE 0.0 END) AS totalIncome, '
        'SUM(CASE WHEN isExpense = 1 THEN amount ELSE 0.0 END) AS totalExpense '
        'FROM ${TableNames.transactions} '
        'WHERE category != ? AND LOWER(category) != ? AND ${TransactionFields.deletedAt} IS NULL',
        ['__reversal__', 'transfer']);
    return {
      'totalIncome': (rows.first['totalIncome'] as num?)?.toDouble() ?? 0.0,
      'totalExpense': (rows.first['totalExpense'] as num?)?.toDouble() ?? 0.0
    };
  }

  Future<void> resetCategoriesToDefaults() async {
    final db = await _db;
    await db.delete(TableNames.categoryDefinitions);
    await DatabaseSeed.seedBuiltInCategories(db);
  }

  Future<void> resetBuiltInCategoryKeywords() async {
    final db = await _db;
    for (final name in CategoryConstants.all) {
      final kws = CategoryConstants.keywords[name] ?? <String>[];
      await db.update(
        TableNames.categoryDefinitions,
        {CategoryFields.keywords: jsonEncode(kws)},
        where: '${CategoryFields.name} = ? AND ${CategoryFields.isBuiltIn} = 1',
        whereArgs: [name],
      );
    }
  }

  Future<List<CategoryDefinition>> getAllCategoryDefinitions() async {
    final db = await _db;
    final rows = await db.query(TableNames.categoryDefinitions, orderBy: '${CategoryFields.isBuiltIn} DESC, ${CategoryFields.name} ASC');
    return rows.map(CategoryDefinition.fromMap).toList();
  }

  Future<void> upsertCategoryDefinition(CategoryDefinition def) async {
    await renameCategoryDefinition(def.name, def);
  }

  Future<void> renameCategoryDefinition(String oldName, CategoryDefinition newDef) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      if (oldName != newDef.name) {
        await txn.update(
          TableNames.transactions,
          {
            TransactionFields.category: newDef.name,
            TransactionFields.dateModified: now,
          },
          where: '${TransactionFields.category} = ?',
          whereArgs: [oldName],
        );
        await txn.update(
          TableNames.recurringRules,
          {RecurringRuleFields.category: newDef.name},
          where: '${RecurringRuleFields.category} = ?',
          whereArgs: [oldName],
        );
        await txn.delete(
          TableNames.categoryDefinitions,
          where: '${CategoryFields.name} = ?',
          whereArgs: [oldName],
        );
      }
      await txn.insert(
        TableNames.categoryDefinitions,
        newDef.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    unawaited(WidgetHelper.updateWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<void> deleteCategoryDefinition(String name) async {
    if (name == CategoryConstants.other) return;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        TableNames.transactions,
        {
          TransactionFields.category: CategoryConstants.other,
          TransactionFields.dateModified: now,
        },
        where: '${TransactionFields.category} = ?',
        whereArgs: [name],
      );
      await txn.update(
        TableNames.recurringRules,
        {RecurringRuleFields.category: CategoryConstants.other},
        where: '${RecurringRuleFields.category} = ?',
        whereArgs: [name],
      );
      await txn.delete(
        TableNames.categoryDefinitions,
        where: '${CategoryFields.name} = ?',
        whereArgs: [name],
      );
    });
    unawaited(WidgetHelper.updateWidgetData());
    P2pSyncProvider.activeInstance?.triggerEventSync();
  }

  Future<List<SmsContact>> getAllSmsContacts() async {
    final db = await _db;
    final rows = await db.query(TableNames.smsContacts, orderBy: '${SmsContactFields.isBuiltIn} DESC, ${SmsContactFields.label} ASC, ${SmsContactFields.id} ASC');
    return rows.map(SmsContact.fromMap).toList();
  }

  Future<void> upsertSmsContact(SmsContact contact) async {
    final db = await _db;
    await db.insert(TableNames.smsContacts, contact.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSmsContact(String id) async {
    final db = await _db;
    await db.delete(TableNames.smsContacts, where: '${SmsContactFields.id} = ? AND ${SmsContactFields.isBuiltIn} = 0', whereArgs: [id]);
  }

  Future<void> setSmsContactBlocked(String id, bool blocked) async {
    final db = await _db;
    await db.update(TableNames.smsContacts, {SmsContactFields.isBlocked: blocked ? 1 : 0}, where: '${SmsContactFields.id} = ?', whereArgs: [id]);
  }

  Future<bool> hasCrossSenderDuplicate(
    double amount,
    DateTime date, {
    bool isExpense = true,
  }) async {
    final db = await _db;
    final windowStart = date.subtract(const Duration(minutes: 5)).toIso8601String();
    final windowEnd = date.add(const Duration(minutes: 5)).toIso8601String();
    final rows = await db.query(
      TableNames.transactions,
      columns: [TransactionFields.id],
      where:
          'amount >= ? AND amount <= ? AND smsId IS NOT NULL AND date >= ? AND date <= ? AND ${TransactionFields.isExpense} = ? AND ${TransactionFields.deletedAt} IS NULL',
      whereArgs: [
        amount - 0.005,
        amount + 0.005,
        windowStart,
        windowEnd,
        isExpense ? 1 : 0,
      ],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> cleanupDuplicates() async {
    final db = await _db;
    final allTxns = await readAllTransactions();
    if (allTxns.length < 2) return 0;

    // allTxns is already ordered by date DESC; use a 120-second sliding window to avoid O(N^2) scans
    final toDeleteIds = <int>{};
    for (int i = 0; i < allTxns.length; i++) {
      final a = allTxns[i];
      if (a.id == null || toDeleteIds.contains(a.id)) continue;

      for (int j = i + 1; j < allTxns.length; j++) {
        final b = allTxns[j];
        if (a.date.difference(b.date).abs() > const Duration(seconds: 120)) {
          break; // Since sorted by date DESC, subsequent transactions are even further away
        }
        if (b.id == null || toDeleteIds.contains(b.id)) continue;

        final isSameAmount = (a.amount - b.amount).abs() < 0.01;
        final isSameType = a.isExpense == b.isExpense;
        final isSameContext = (a.smsId != null && b.smsId != null) ||
            (a.account == b.account &&
                a.description.trim().toLowerCase() == b.description.trim().toLowerCase());

        if (isSameAmount && isSameType && isSameContext) {
          toDeleteIds.add(b.id!);
        }
      }
    }

    if (toDeleteIds.isNotEmpty) {
      final now = DateTime.now().toIso8601String();
      final placeholders = List.filled(toDeleteIds.length, '?').join(',');
      await db.transaction((txn) async {
        await txn.update(
          TableNames.transactions,
          {
            TransactionFields.deletedAt: now,
            TransactionFields.dateModified: now,
          },
          where: '${TransactionFields.id} IN ($placeholders)',
          whereArgs: toDeleteIds.toList(),
        );
        for (final tx in allTxns) {
          if (tx.id != null &&
              toDeleteIds.contains(tx.id) &&
              tx.smsId != null &&
              tx.smsId!.isNotEmpty) {
            await txn.insert(
              TableNames.deletedTransactionSmsIds,
              {
                'smsId': tx.smsId,
                'deletedAt': now,
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      });
      await WidgetHelper.updateWidgetData();
      P2pSyncProvider.activeInstance?.triggerEventSync();
    }

    return toDeleteIds.length;
  }

  /// Inserts a batch of transactions inside a single atomic SQLite transaction
  /// and triggers widget + P2P sync updates once at the end.
  Future<int> bulkInsertTransactions(List<TransactionModel> transactions) async {
    if (transactions.isEmpty) return 0;
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final tx in transactions) {
        batch.insert(TableNames.transactions, tx.toJson());
      }
      await batch.commit(noResult: true);
    });
    await WidgetHelper.updateWidgetData();
    P2pSyncProvider.activeInstance?.triggerEventSync();
    return transactions.length;
  }
}
