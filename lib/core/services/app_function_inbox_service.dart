import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../data/note_model.dart';
import '../../../data/transaction_category.dart';
import '../../../data/transaction_model.dart';
import '../../../features/finances/data/transaction_repository.dart';
import '../../../features/finances/providers/financial_manager_provider.dart';
import '../../../features/notes/data/note_repository.dart';
import '../../../features/notes/providers/note_provider.dart';
import '../../../services/sms_parser.dart';
import '../../../utils/rich_text_utils.dart';
import '../../../utils/widget_helper.dart';

class AppFunctionInboxService {
  static const String queueKey = 'pending_appfunctions_queue';
  static const String undoQueueKey = 'pending_appfunctions_undo';
  static const String _undoHistoryKey = 'appfunctions_undo_history_v1';
  static bool _isDraining = false;

  @visibleForTesting
  static bool get isDraining => _isDraining;

  /// Drains any actions queued by Android AppFunctions (e.g. via Gemini or Assistant)
  /// and applies them to local storage with immediate visual undo SnackBar feedback.
  static Future<void> drainPendingQueue(BuildContext context) async {
    if (_isDraining) return;
    _isDraining = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      try {
        await prefs.reload();
      } catch (_) {}
      final rawQueue = prefs.getString(queueKey);
      bool hasInboxActions = false;
      List<dynamic> items = const [];

      if (rawQueue != null && rawQueue.isNotEmpty && rawQueue != '[]') {
        try {
          items = jsonDecode(rawQueue) as List<dynamic>;
          hasInboxActions = items.isNotEmpty;
        } catch (e) {
          debugPrint('[AppFunctionInboxService] Corrupt queue json: $e');
          await prefs.remove(queueKey);
        }
      }

      final txRepo = TransactionRepository.instance;
      final noteRepo = NoteRepository.instance;

      final processedDescriptions = <String>[];
      final processedActionIds = <String>{};
      final createdTxIds = <int>[];
      final modifiedNotes = <Note>[];
      final createdNotes = <Note>[];
      final undoHistoryEntries = <Map<String, dynamic>>[];

      if (hasInboxActions) {
        for (final item in items) {
          if (item is! Map<String, dynamic>) continue;
          final actionId = item['id']?.toString();
          if (actionId != null && actionId.isNotEmpty) {
            processedActionIds.add(actionId);
          }
          final action = item['action'] as String?;

          if (action == 'log_expense') {
            final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
            final description = item['description'] as String? ?? 'Expense';
            final category = item['category'] as String? ?? 'Shopping';
            final accountType = item['accountType'] as String? ?? 'daily';
            final isExpense = item['isExpense'] as bool? ?? true;

            final tx = TransactionModel(
              amount: amount,
              description: description,
              date: DateTime.now(),
              isExpense: isExpense,
              category: category,
              account: accountType,
            );

            final createdTx = await txRepo.createTransaction(tx);
            if (createdTx.id != null) {
              createdTxIds.add(createdTx.id!);
              if (actionId != null && actionId.isNotEmpty) {
                undoHistoryEntries.add({
                  'actionId': actionId,
                  'type': 'tx',
                  'id': createdTx.id,
                });
              }
            }
            processedDescriptions
                .add('${isExpense ? "Expense" : "Income"}: $description');
          } else if (action == 'add_task') {
            final title = item['title'] as String? ?? '';
            final targetNoteTitle =
                (item['targetNoteTitle'] as String?)?.trim();
            if (title.isNotEmpty) {
              final existingTarget =
                  await WidgetHelper.resolveQuickAddTargetNote(
                targetNoteTitle:
                    (targetNoteTitle != null && targetNoteTitle.isNotEmpty)
                        ? targetNoteTitle
                        : null,
              );
              final preMutationSnapshot = existingTarget != null
                  ? Note.fromMap(existingTarget.toMap())
                  : null;

              final savedNote = await WidgetHelper.quickAddTask(
                noteId: existingTarget?.id,
                targetNoteTitle:
                    (targetNoteTitle != null && targetNoteTitle.isNotEmpty)
                        ? targetNoteTitle
                        : null,
                taskText: title,
              );
              if (savedNote != null) {
                if (preMutationSnapshot != null) {
                  modifiedNotes.add(preMutationSnapshot);
                  if (actionId != null && actionId.isNotEmpty) {
                    undoHistoryEntries.add({
                      'actionId': actionId,
                      'type': 'note_update',
                      'previousNoteMap': preMutationSnapshot.toMap(),
                    });
                  }
                } else {
                  createdNotes.add(savedNote);
                  if (actionId != null && actionId.isNotEmpty) {
                    undoHistoryEntries.add({
                      'actionId': actionId,
                      'type': 'note_create',
                      'id': savedNote.id,
                    });
                  }
                }
                processedDescriptions.add('Task: $title');
              }
            }
          } else if (action == 'create_note') {
            final title = item['title'] as String? ?? 'Untitled Note';
            final content = item['content'] as String? ?? '';
            final folder = item['folder'] as String? ?? 'Notes';
            final now = DateTime.now();

            final delta = RichTextUtils.markdownToDelta(content);
            final note = Note(
              id: const Uuid().v4(),
              title: title,
              content: RichTextUtils.deltaToJson(delta),
              dateCreated: now,
              dateModified: now,
              category: folder,
            );
            await noteRepo.createNote(note);
            createdNotes.add(note);
            if (actionId != null && actionId.isNotEmpty) {
              undoHistoryEntries.add({
                'actionId': actionId,
                'type': 'note_create',
                'id': note.id,
              });
            }
            processedDescriptions.add('Note: $title');
          } else if (action == 'parse_bank_message') {
            final rawMessage = (item['rawBankMessage'] as String?)?.trim() ?? '';
            final sender = (item['sender'] as String?)?.trim() ?? 'BANK';
            if (rawMessage.isNotEmpty) {
              await TransactionCategory.reload();
              final parsed = SmsParser.parseMessage(
                body: rawMessage,
                address: sender,
                messageId: null,
                messageDate: DateTime.now().millisecondsSinceEpoch,
                allowedSenderIds: {sender, 'BANK', 'ALERTS'},
                blockedSenderIds: const {},
                customExpenseRules: const [],
                customIncomeRules: const [],
              );
              if (parsed != null) {
                final createdTx = await txRepo.createTransaction(parsed);
                if (createdTx.id != null) {
                  createdTxIds.add(createdTx.id!);
                  if (actionId != null && actionId.isNotEmpty) {
                    undoHistoryEntries.add({
                      'actionId': actionId,
                      'type': 'tx',
                      'id': createdTx.id,
                    });
                  }
                }
                processedDescriptions.add(
                  '${parsed.isExpense ? "Expense" : "Income"}: ${parsed.description}',
                );
              }
            }
          }
        }

        if (undoHistoryEntries.isNotEmpty) {
          await _appendUndoHistory(prefs, undoHistoryEntries);
        }

        // Re-read queue and remove only processed actionIds so newly arrived items are preserved
        try {
          await prefs.reload();
        } catch (_) {}
        final latestRaw = prefs.getString(queueKey);
        if (latestRaw != null && latestRaw.isNotEmpty && latestRaw != '[]') {
          try {
            final latestItems = jsonDecode(latestRaw) as List<dynamic>;
            final remaining = latestItems.where((entry) {
              if (entry is! Map) return false;
              final id = entry['id']?.toString();
              if (id == null || id.isEmpty) return false;
              return !processedActionIds.contains(id);
            }).toList();
            await prefs.setString(queueKey, jsonEncode(remaining));
          } catch (_) {
            await prefs.setString(queueKey, '[]');
          }
        }
      }

      final didNotificationUndo =
          await _drainPendingUndoQueue(prefs, txRepo, noteRepo);

      if (!hasInboxActions && !didNotificationUndo) {
        _isDraining = false;
        return;
      }

      // Refresh providers
      if (context.mounted) {
        final finProvider = context.read<FinancialManagerProvider>();
        final noteProvider = context.read<NoteProvider>();
        try {
          await finProvider.loadTransactions();
        } catch (_) {}
        try {
          await noteProvider.refreshNotes();
        } catch (_) {}
      }

      unawaited(WidgetHelper.updateWidgetData());
      unawaited(WidgetHelper.updateTodoWidgetData());

      // Show floating undo SnackBar if actions were executed
      if (processedDescriptions.isNotEmpty && context.mounted) {
        final summary = processedDescriptions.length == 1
            ? processedDescriptions.first
            : '${processedDescriptions.length} AI Assistant actions applied';

        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: Colors.amber, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                for (final id in createdTxIds) {
                  await txRepo.softDeleteTransaction(id);
                }
                for (final note in modifiedNotes) {
                  await noteRepo.updateNote(note);
                }
                for (final note in createdNotes) {
                  await noteRepo.deleteNote(note.id);
                }
                if (context.mounted) {
                  final finProvider = context.read<FinancialManagerProvider>();
                  final noteProvider = context.read<NoteProvider>();
                  try {
                    await finProvider.loadTransactions();
                  } catch (_) {}
                  try {
                    await noteProvider.refreshNotes();
                  } catch (_) {}
                }
                try {
                  await WidgetHelper.updateWidgetData();
                } catch (_) {}
                try {
                  await WidgetHelper.updateTodoWidgetData();
                } catch (_) {}
              },
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('[AppFunctionInboxService] Error draining queue: $e');
    } finally {
      _isDraining = false;
    }
  }

  static Future<void> _appendUndoHistory(
    SharedPreferences prefs,
    List<Map<String, dynamic>> newEntries,
  ) async {
    try {
      final raw = prefs.getString(_undoHistoryKey);
      final List<dynamic> current =
          (raw != null && raw.isNotEmpty) ? jsonDecode(raw) as List<dynamic> : [];
      current.addAll(newEntries);
      final trimmed = current.length > 25
          ? current.sublist(current.length - 25)
          : current;
      await prefs.setString(_undoHistoryKey, jsonEncode(trimmed));
    } catch (_) {}
  }

  static Future<bool> _drainPendingUndoQueue(
    SharedPreferences prefs,
    TransactionRepository txRepo,
    NoteRepository noteRepo,
  ) async {
    final rawUndo = prefs.getString(undoQueueKey);
    if (rawUndo == null || rawUndo.isEmpty || rawUndo == '[]') {
      return false;
    }

    List<dynamic> actionIds;
    try {
      actionIds = jsonDecode(rawUndo) as List<dynamic>;
    } catch (_) {
      await prefs.remove(undoQueueKey);
      return false;
    }
    if (actionIds.isEmpty) return false;

    final rawHistory = prefs.getString(_undoHistoryKey);
    final List<dynamic> history = (rawHistory != null && rawHistory.isNotEmpty)
        ? (jsonDecode(rawHistory) as List<dynamic>)
        : [];

    bool appliedAny = false;
    final undoSet = actionIds.map((e) => e.toString()).toSet();

    for (final entry in history) {
      if (entry is! Map) continue;
      final actionId = entry['actionId']?.toString();
      if (actionId == null || !undoSet.contains(actionId)) continue;

      final type = entry['type']?.toString();
      if (type == 'tx') {
        final txId = (entry['id'] as num?)?.toInt();
        if (txId != null) {
          await txRepo.softDeleteTransaction(txId);
          appliedAny = true;
        }
      } else if (type == 'note_create') {
        final noteId = entry['id']?.toString();
        if (noteId != null && noteId.isNotEmpty) {
          await noteRepo.deleteNote(noteId);
          appliedAny = true;
        }
      } else if (type == 'note_update') {
        final prevMap = entry['previousNoteMap'];
        if (prevMap is Map) {
          await noteRepo.updateNote(Note.fromMap(Map<String, dynamic>.from(prevMap)));
          appliedAny = true;
        }
      }
    }

    await prefs.setString(undoQueueKey, '[]');
    return appliedAny;
  }
}
