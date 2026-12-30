import 'dart:async';
import 'dart:convert';
import 'package:another_telephony/telephony.dart' hide NetworkType;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/widgets.dart';
import '../features/finances/data/transaction_repository.dart';
import '../data/transaction_model.dart';
import '../data/transaction_category.dart';
import '../data/category_constants.dart';
import '../data/sms_contact.dart';
import '../data/custom_sms_rule.dart';
import 'sms_parser.dart';
import 'sms_constants.dart';
import 'hybrid_local_ai_service.dart';
import 'offline_ai_fallback_service.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';
import 'notification_service.dart';
import 'dart:io';
import 'native_core_bridge.dart';
import '../utils/widget_helper.dart';

enum SmsSyncTrigger { manualDashboard, historicalSheet, backgroundScheduled, catchUp }

class SmsSyncProgress {
  final bool isSyncing;
  final int scanned;
  final int total;
  final int found;
  final int alreadyImported;
  final String? message;
  final bool isSilent;

  const SmsSyncProgress({
    required this.isSyncing,
    this.scanned = 0,
    this.total = 0,
    this.found = 0,
    this.alreadyImported = 0,
    this.message,
    this.isSilent = false,
  });
}

class SmsService {
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get _isNativeAndroidSupported =>
      !kIsWeb && Platform.isAndroid && defaultTargetPlatform == TargetPlatform.android;

  static final Telephony telephony = Telephony.instance;

  static bool _isSyncingLock = false;
  static bool get isSyncing => _isSyncingLock;
  static bool _cancelRequested = false;

  static void cancelSync() {
    if (_isSyncingLock) {
      _cancelRequested = true;
      _syncProgressController.add(const SmsSyncProgress(
        isSyncing: false,
        message: 'Sync cancelled by user',
      ));
    }
  }

  static final StreamController<SmsSyncProgress> _syncProgressController =
      StreamController<SmsSyncProgress>.broadcast();
  static Stream<SmsSyncProgress> get syncProgressStream => _syncProgressController.stream;

  static Future<TransactionModel?> _handleNewSms(SmsMessage sms) async {
    await reloadSmsContacts();
    await TransactionCategory.reload();
    final transaction = await _parseWithAiFallback(
      body: sms.body ?? '',
      address: sms.address ?? '',
      messageId: sms.id,
      messageDate: sms.date,
      allowedSenderIds: _allowedSenderIds,
      blockedSenderIds: _blockedSenderIds,
      customExpenseRules: _customExpenseRules,
      customIncomeRules: _customIncomeRules,
      customSmsRules: _customSmsRules,
    );
    if (transaction == null || transaction.smsId == null) {
      return null;
    }
    if (transaction.category != SmsConstants.reversalSentinel &&
        await TransactionRepository.instance.hasCrossSenderDuplicate(
          transaction.amount,
          transaction.date,
          isExpense: transaction.isExpense,
        )) {
      return null;
    }

    final inserted = await TransactionRepository.instance.createSmsTransaction(transaction);
    if (inserted == null) {
      return null;
    }

    if (sms.address != null && sms.address!.isNotEmpty) {
      await _autoRegisterSender(sms.address!);
    }

    if (transaction.category == SmsConstants.reversalSentinel) {
      final target = await TransactionRepository.instance.findReversalTarget(transaction.amount, transaction.date);
      if (target != null) {
        await TransactionRepository.instance.deleteTransaction(target.id!);
      }
      // Always delete the reversal transaction itself to keep the DB clean
      await TransactionRepository.instance.deleteTransaction(inserted.id!);
      return null;
    } else {
      await NotificationService.showNotification(
        id: inserted.id ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000),
        title: inserted.isExpense ? '💳 Expense Auto-Imported' : '💰 Income Auto-Imported',
        body: '${inserted.isExpense ? "Spent" : "Received"} ${inserted.amount.toStringAsFixed(0)} • ${inserted.description}',
      );
      if (inserted.isExpense && !inserted.isTransfer) {
        await NotificationService.checkBudgetThresholdsForCategory(inserted.category);
      }
      return inserted;
    }
  }

  static Future<void> _autoRegisterSender(String address) async {
    final cleanAddr = address.trim();
    if (cleanAddr.isEmpty || cleanAddr.length < 2) return;
    final lower = cleanAddr.toLowerCase();
    if (_allowedSenderIds.contains(lower) || _blockedSenderIds.contains(lower)) {
      return;
    }
    try {
      final id = 'sender_${lower.replaceAll(RegExp(r'[^a-z0-9_]'), '_')}';
      await TransactionRepository.instance.upsertSmsContact(SmsContact(
        id: id,
        senderIds: [cleanAddr],
        label: cleanAddr,
        isBuiltIn: false,
        isBlocked: false,
      ));
      _allowedSenderIds.add(lower);
    } catch (e) {
      debugPrint('Error auto-registering sender $cleanAddr: $e');
    }
  }

  static Set<String> _allowedSenderIds = {};
  static Set<String> _blockedSenderIds = {};
  static var _customExpenseRules = <String>[];
  static var _customIncomeRules = <String>[];
  static var _customSmsRules = <CustomSmsRule>[];
  static var _categoryAccountRouting = <String, String>{};

  static Future<void> reloadSmsContacts() async {
    final contacts = await TransactionRepository.instance.getAllSmsContacts();
    final allowed = <String>{};
    final blocked = <String>{};
    for (final c in contacts) {
      if (c.isBlocked) {
        blocked.addAll(c.senderIds.map((s) => s.toLowerCase()));
      } else {
        allowed.addAll(c.senderIds.map((s) => s.toLowerCase()));
      }
    }
    _allowedSenderIds = allowed;
    _blockedSenderIds = blocked;
    try {
      final prefs = await SharedPreferences.getInstance();
      _customExpenseRules = prefs.getStringList('customExpenseRules') ?? [];
      _customIncomeRules = prefs.getStringList('customIncomeRules') ?? [];
      final storedRules = prefs.getStringList('customSmsRules_v2');
      if (storedRules != null) {
        _customSmsRules = storedRules
            .map((s) {
              try {
                return CustomSmsRule.fromJson(s);
              } catch (_) {
                return null;
              }
            })
            .whereType<CustomSmsRule>()
            .toList();
      }
      final routingStr = prefs.getString('categoryAccountRouting');
      if (routingStr != null) {
        try {
          final Map<String, dynamic> decoded = jsonDecode(routingStr);
          _categoryAccountRouting = decoded.map((k, v) => MapEntry(k, v.toString()));
        } catch (_) {}
      } else {
        _categoryAccountRouting = {};
      }
    } catch (_) {}
  }

  static Future<void> init() async {
    if (!_isNativeAndroidSupported) return;
    try {
      await reloadSmsContacts();
      await TransactionCategory.reload();
      if (await hasPermission()) {
        await _startTelephonyListening();
        await syncDailySyncSchedule();
      }
    } catch (e) {
      debugPrint('SmsService init error: $e');
    }
  }

  static Future<bool> requestPermissions() async {
    if (!isSupported || (!kIsWeb && Platform.isIOS)) return false;
    try {
      final status = await Permission.sms.request();
      final granted = status.isGranted;
      if (granted) {
        try {
          final prefs = await SharedPreferences.getInstance();
          if (!prefs.containsKey('dailySyncEnabled')) {
            await prefs.setBool('dailySyncEnabled', true);
          }
        } catch (_) {}
        await _startTelephonyListening();
        await syncDailySyncSchedule();
      }
      return granted;
    } catch (e) {
      debugPrint('SmsService.requestPermissions error: $e');
      return false;
    }
  }

  static Future<bool> hasPermission() async {
    if (!isSupported || (!kIsWeb && Platform.isIOS)) return false;
    try {
      final smsStatus = await Permission.sms.status;
      return smsStatus.isGranted;
    } catch (e) {
      debugPrint('SmsService.hasPermission isolate warning: $e');
      return true; // Fallback in background isolate so getInboxSms can attempt scanning
    }
  }

  static Future<int> syncInboxFrom(
    DateTime from, {
    bool bypassTombstones = false,
    void Function(int scanned, int total, int found)? onProgress,
    void Function(int alreadyImported)? onAlreadyImported,
    void Function(List<String> titles)? onImportedTitles,
  }) async {
    if (!isSupported || (!kIsWeb && Platform.isIOS)) return 0;
    if (!await hasPermission()) {
      return 0;
    }
    await reloadSmsContacts();
    await TransactionCategory.reload();

    final startMs = from.millisecondsSinceEpoch;
    final startSec = from.millisecondsSinceEpoch ~/ 1000;

    List<SmsMessage> messages = await telephony.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE, SmsColumn.ID],
      filter: SmsFilter.where(SmsColumn.DATE).greaterThanOrEqualTo(startMs.toString()),
    );

    if (messages.isEmpty) {
      final secMessages = await telephony.getInboxSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE, SmsColumn.ID],
        filter: SmsFilter.where(SmsColumn.DATE).greaterThanOrEqualTo(startSec.toString()),
      );
      if (secMessages.isNotEmpty) {
        messages = secMessages;
      }
    }

    messages = messages
        .where((m) => !SmsParser.resolveMessageDate(m.date).isBefore(from))
        .toList();

    int count = 0;
    int alreadyImported = 0;
    int processed = 0;
    final importedTitles = <String>[];
    final total = messages.length;
    onProgress?.call(0, total, 0);
    if (messages.isEmpty) {
      onImportedTitles?.call(const []);
      return 0;
    }

    final prefs = await SharedPreferences.getInstance();
    final useAi = prefs.getBool('useOnDeviceAi') ?? true;
    final preferredCurrency = prefs.getString('currency');
    final aiService = HybridLocalAiService();
    final isAiHardwareReady = useAi && (await aiService.isSupported());
    final knownSmsIds = await TransactionRepository.instance.getKnownSmsIds(
      includeTombstones: !bypassTombstones,
    );

    const chunkSize = 25;
    for (int startIdx = 0; startIdx < messages.length; startIdx += chunkSize) {
      if (_cancelRequested) {
        debugPrint('[SmsService] Sync cancelled during processing');
        break;
      }

      final endIdx = (startIdx + chunkSize < messages.length) ? startIdx + chunkSize : messages.length;
      final chunk = messages.sublist(startIdx, endIdx);

      // Fast path: when on-device AI is off or unsupported, batch-parse the chunk in a background isolate
      List<TransactionModel?>? isolateParsedBatch;
      if (!isAiHardwareReady) {
        isolateParsedBatch = await SmsParser.parseBatchInIsolate(
          batch: chunk
              .map((m) => (
                    body: m.body ?? '',
                    address: m.address ?? '',
                    messageId: m.id,
                    messageDate: m.date,
                  ))
              .toList(),
          allowedSenderIds: _allowedSenderIds,
          blockedSenderIds: _blockedSenderIds,
          customExpenseRules: _customExpenseRules,
          customIncomeRules: _customIncomeRules,
          customSmsRules: _customSmsRules,
          preferredCurrency: preferredCurrency,
          categoryAccountRouting: _categoryAccountRouting,
          categoryDefinitions: TransactionCategory.cachedDefinitions,
        );
      }

      for (int i = 0; i < chunk.length; i++) {
        if (_cancelRequested) {
          debugPrint('[SmsService] Sync cancelled during processing');
          break;
        }

        final m = chunk[i];
        processed++;

        final msgDate = SmsParser.resolveMessageDate(m.date);
        if (msgDate.isBefore(from)) {
          onProgress?.call(processed, total, count);
          continue;
        }

        TransactionModel? t;
        if (isolateParsedBatch != null) {
          t = isolateParsedBatch[i] ??
              await _parseWithAiFallback(
                body: m.body ?? '',
                address: m.address ?? '',
                messageId: m.id,
                messageDate: m.date,
                allowedSenderIds: _allowedSenderIds,
                blockedSenderIds: _blockedSenderIds,
                customExpenseRules: _customExpenseRules,
                customIncomeRules: _customIncomeRules,
                customSmsRules: _customSmsRules,
                useAiOverride: useAi,
                preferredCurrencyOverride: preferredCurrency,
                skipCategoryReload: true,
                aiServiceOverride: aiService,
                isAiSupportedOverride: isAiHardwareReady,
              );
        } else {
          t = await _parseWithAiFallback(
            body: m.body ?? '',
            address: m.address ?? '',
            messageId: m.id,
            messageDate: m.date,
            allowedSenderIds: _allowedSenderIds,
            blockedSenderIds: _blockedSenderIds,
            customExpenseRules: _customExpenseRules,
            customIncomeRules: _customIncomeRules,
            customSmsRules: _customSmsRules,
            useAiOverride: useAi,
            preferredCurrencyOverride: preferredCurrency,
            skipCategoryReload: true,
            aiServiceOverride: aiService,
            isAiSupportedOverride: isAiHardwareReady,
          );
        }

        if (t == null || t.smsId == null) {
          onProgress?.call(processed, total, count);
          continue;
        }

        // Fast in-memory check before hitting SQLite for cross-sender duplicates
        final exists = knownSmsIds.contains(t.smsId!);
        if (exists && !bypassTombstones) {
          alreadyImported++;
          onAlreadyImported?.call(alreadyImported);
          onProgress?.call(processed, total, count);
          continue;
        }

        // Apply deterministic learned-merchant lookup on fast isolate-parsed path too
        if (isolateParsedBatch != null && t.category == CategoryConstants.other) {
          final learned = await aiService.lookupLearnedCategory(
            t.description,
            validCategories: TransactionCategory.allNames,
          );
          if (learned != null) {
            final matchingRule = _findMatchingCustomRule(m.body ?? '', _customSmsRules);
            t = t.copy(
              category: learned,
              account: SmsParser.resolveAccount(
                body: m.body ?? '',
                category: learned,
                matchingRule: matchingRule,
                categoryAccountRouting: _categoryAccountRouting,
              ),
            );
          }
        }

        if (t.category != SmsConstants.reversalSentinel &&
            await TransactionRepository.instance.hasCrossSenderDuplicate(
              t.amount,
              t.date,
              isExpense: t.isExpense,
            )) {
          onProgress?.call(processed, total, count);
          continue;
        }

        final inserted = await TransactionRepository.instance.createSmsTransaction(
          t,
          bypassTombstones: bypassTombstones,
          updateWidgets: false,
        );
        if (inserted == null) {
          onProgress?.call(processed, total, count);
          continue;
        }
        knownSmsIds.add(t.smsId!);
        if (m.address != null && m.address!.isNotEmpty) {
          await _autoRegisterSender(m.address!);
        }
        count++;
        if (t.category != SmsConstants.reversalSentinel &&
            importedTitles.length < 3 &&
            t.description.trim().isNotEmpty) {
          importedTitles.add(t.description.trim());
        }
        onProgress?.call(processed, total, count);

        if (t.category == SmsConstants.reversalSentinel) {
          final target = await TransactionRepository.instance.findReversalTarget(t.amount, t.date);
          if (target != null) {
            await TransactionRepository.instance.deleteTransaction(target.id!);
          }
          await TransactionRepository.instance.deleteTransaction(inserted.id!);
        }
      }

      await Future.delayed(Duration.zero);
    }
    if (count > 0) {
      await WidgetHelper.updateWidgetData();
    }
    onImportedTitles?.call(importedTitles);
    return count;
  }

  /// Scans recent inbox SMS for unlisted sender handles that look like financial/bank senders.
  static Future<List<String>> discoverNewBankSenders() async {
    if (!await hasPermission()) return [];
    await reloadSmsContacts();

    final messages = await telephony.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY],
    );

    final candidates = <String>{};
    for (var m in messages) {
      final address = (m.address ?? '').trim();
      final body = m.body ?? '';
      if (address.isEmpty || body.isEmpty) continue;
      if (!NativeCoreBridge.instance.containsDigits(body)) continue;

      final addrLower = address.toLowerCase();
      if (_allowedSenderIds.contains(addrLower) || _blockedSenderIds.contains(addrLower)) {
        continue;
      }
      final isKnownBank = SmsConstants.bankSenders.any((s) => address.toUpperCase().contains(s.toUpperCase()));
      if (isKnownBank) continue;

      final hasFinancialTerms = SmsConstants.amountRegex.hasMatch(body) ||
          SmsConstants.bareAmountRegex.hasMatch(body) ||
          SmsConstants.debitRegex.hasMatch(body) ||
          SmsConstants.creditRegex.hasMatch(body);

      if (hasFinancialTerms && address.length >= 3) {
        candidates.add(address);
      }
    }
    return candidates.toList();
  }

  static final StreamController<TransactionModel> _smsStreamController = StreamController<TransactionModel>.broadcast();
  static bool _isListeningToTelephony = false;

  static Stream<TransactionModel> get incomingTransactions {
    _startTelephonyListening();
    return _smsStreamController.stream;
  }

  static Future<void> _startTelephonyListening() async {
    if (!_isNativeAndroidSupported) return;
    if (_isListeningToTelephony) return;
    try {
      if (!await hasPermission()) {
        _isListeningToTelephony = false;
        return;
      }
      _isListeningToTelephony = true;
      telephony.listenIncomingSms(
        onNewMessage: (SmsMessage message) async {
          await reloadSmsContacts();
          await TransactionCategory.reload();
          final inserted = await _handleNewSms(message);
          if (inserted != null) {
            _smsStreamController.add(inserted);
          }
        },
        onBackgroundMessage: backgroundMessageHandler,
      );
    } catch (e) {
      _isListeningToTelephony = false;
      debugPrint('Error starting telephony listener safely: $e');
    }
  }

  @Deprecated('Use incomingTransactions instead to avoid memory leaks')
  static void listenForSms({required Function(TransactionModel) onNew}) {
    incomingTransactions.listen(onNew);
  }

  static CustomSmsRule? _findMatchingCustomRule(
    String body,
    List<CustomSmsRule>? customSmsRules,
  ) {
    if (customSmsRules == null || customSmsRules.isEmpty) return null;
    final bodyLower = body.toLowerCase();
    for (final rule in customSmsRules) {
      if (rule.isEnabled && rule.keyword.trim().isNotEmpty) {
        if (bodyLower.contains(rule.keyword.trim().toLowerCase())) {
          return rule;
        }
      }
    }
    return null;
  }

  static Future<TransactionModel?> _parseWithAiFallback({
    required String body,
    required String address,
    required int? messageId,
    required int? messageDate,
    required Set<String> allowedSenderIds,
    required Set<String> blockedSenderIds,
    required List<String> customExpenseRules,
    required List<String> customIncomeRules,
    List<CustomSmsRule>? customSmsRules,
    bool? useAiOverride,
    String? preferredCurrencyOverride,
    bool skipCategoryReload = false,
    HybridLocalAiService? aiServiceOverride,
    bool? isAiSupportedOverride,
  }) async {
    if (body.trim().isEmpty) return null;

    TransactionModel? transaction;

    late final bool useAi;
    late final String? preferredCurrency;
    if (useAiOverride != null) {
      useAi = useAiOverride;
      preferredCurrency = preferredCurrencyOverride;
    } else {
      final prefs = await SharedPreferences.getInstance();
      useAi = prefs.getBool('useOnDeviceAi') ?? true;
      preferredCurrency = prefs.getString('currency');
    }

    if (!skipCategoryReload) {
      await TransactionCategory.reload();
    }
    final activeCategories = TransactionCategory.allNames;
    final matchingRule = _findMatchingCustomRule(body, customSmsRules);
    final hasCustomDescription = matchingRule != null &&
        matchingRule.customDescription != null &&
        matchingRule.customDescription!.trim().isNotEmpty;
    final hasCustomCategory = matchingRule != null &&
        matchingRule.category != null &&
        matchingRule.category!.trim().isNotEmpty;
    final aiService = aiServiceOverride ?? HybridLocalAiService();

    // 1. Run deterministic Regex / Custom Rules parser FIRST
    transaction = SmsParser.parseMessage(
      body: body,
      address: address,
      messageId: messageId,
      messageDate: messageDate,
      allowedSenderIds: allowedSenderIds,
      blockedSenderIds: blockedSenderIds,
      customExpenseRules: customExpenseRules,
      customIncomeRules: customIncomeRules,
      customSmsRules: customSmsRules,
      preferredCurrency: preferredCurrency,
      categoryAccountRouting: _categoryAccountRouting,
      categoryDefinitions: TransactionCategory.cachedDefinitions,
    );

    // 1b. Deterministic learned-merchant history lookup (independent of AI hardware)
    if (transaction != null &&
        transaction.category == CategoryConstants.other &&
        !hasCustomCategory) {
      final learned = await aiService.lookupLearnedCategory(
        transaction.description,
        validCategories: activeCategories,
      );
      if (learned != null) {
        transaction = transaction.copy(
          category: learned,
          account: SmsParser.resolveAccount(
            body: body,
            category: learned,
            matchingRule: matchingRule,
            categoryAccountRouting: _categoryAccountRouting,
          ),
        );
      }
    }

    if (transaction != null && useAi && transaction.category != SmsConstants.reversalSentinel) {
      try {
        final isHardwareSupported = isAiSupportedOverride ?? await aiService.isSupported();

        String refinedDesc = transaction.description;
        if (isHardwareSupported && !hasCustomDescription) {
          final refined = await aiService.refineTransactionDescription(
            transaction.description,
            body,
          );
          if (refined != null && refined.trim().isNotEmpty) {
            refinedDesc = refined.trim();
          }
        }

        String newCategory = transaction.category;
        String newAccount = transaction.account;
        if (!hasCustomCategory &&
            (newCategory == CategoryConstants.other ||
                !activeCategories.contains(newCategory))) {
          final classified = await aiService.classifyTransactionCategory(
            description: refinedDesc,
            smsBody: body,
            isExpense: transaction.isExpense,
            categories: activeCategories,
          );
          if (classified != null && classified.isNotEmpty) {
            newCategory = classified;
            newAccount = SmsParser.resolveAccount(
              body: body,
              category: newCategory,
              matchingRule: matchingRule,
              categoryAccountRouting: _categoryAccountRouting,
            );
          }
        }

        transaction = transaction.copy(
          description: refinedDesc,
          category: newCategory,
          account: newAccount,
          isAiRefined: isHardwareSupported,
        );
      } catch (e) {
        debugPrint('AI Refinement failed: $e');
      }
    }

    // 2. Fall back to On-Device AI parser only if Regex parser returned null
    if (transaction == null &&
        useAi &&
        SmsParser.isPotentiallyRelevant(
          body: body,
          address: address,
          allowedSenderIds: allowedSenderIds,
          blockedSenderIds: blockedSenderIds,
          preferredCurrency: preferredCurrency,
          customSmsRules: customSmsRules,
        )) {
      try {
        if (isAiSupportedOverride ?? await aiService.isSupported()) {
          final aiParsed = await aiService.parseSmsTransaction(body, activeCategories);
          if (aiParsed != null && aiParsed['amount'] != null && (aiParsed['amount'] as num) > 0) {
            final date = SmsParser.resolveMessageDate(messageDate);
            final normalizedBody = body.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
            final smsId = messageId != null
                ? '${messageId}_$messageDate'
                : 'hash_${address.toLowerCase()}_${normalizedBody.hashCode}_$messageDate';

            final description = aiParsed['description'] ?? aiParsed['merchant'] ?? 'AI Parsed Transaction';
            String category = aiParsed['category'] ?? CategoryConstants.other;
            if (category == CategoryConstants.other || !activeCategories.contains(category)) {
              category = TransactionCategory.fromDescriptionCached('$description $body');
            }

            final account = SmsParser.resolveAccount(
              body: body,
              category: category,
              matchingRule: matchingRule,
              categoryAccountRouting: _categoryAccountRouting,
            );

            transaction = TransactionModel(
              amount: (aiParsed['amount'] as num).toDouble(),
              description: description,
              date: date,
              isExpense: aiParsed['isExpense'] ?? true,
              category: category,
              smsId: smsId,
              account: account,
              isAiRefined: true,
            );
          }
        }
      } catch (e) {
        debugPrint('On-device AI SMS parsing failed: $e');
      }
    }

    // 3. Fallback to Generic Offline NLP Engine if Regex parser also failed
    if (transaction == null &&
        SmsParser.isPotentiallyRelevant(
          body: body,
          address: address,
          allowedSenderIds: allowedSenderIds,
          blockedSenderIds: blockedSenderIds,
          preferredCurrency: preferredCurrency,
          customSmsRules: customSmsRules,
        )) {
      final aiParsed = OfflineAiFallbackService.parseSmsTransaction(body, activeCategories);

      if (aiParsed != null && aiParsed['amount'] != null && (aiParsed['amount'] as num) > 0) {
        final date = SmsParser.resolveMessageDate(messageDate);
        final normalizedBody = body.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        final smsId = messageId != null
            ? '${messageId}_$messageDate'
            : 'hash_${address.toLowerCase()}_${normalizedBody.hashCode}_$messageDate';

        final description = aiParsed['description'] ?? aiParsed['merchant'] ?? 'Offline Parsed Transaction';
        String category = aiParsed['category'] ?? CategoryConstants.other;
        if (category == CategoryConstants.other || !activeCategories.contains(category)) {
          final learned = await aiService.lookupLearnedCategory(
            description,
            validCategories: activeCategories,
          );
          category = learned ?? TransactionCategory.fromDescriptionCached('$description $body');
        }

        final account = SmsParser.resolveAccount(
          body: body,
          category: category,
          matchingRule: matchingRule,
          categoryAccountRouting: _categoryAccountRouting,
        );

        transaction = TransactionModel(
          amount: (aiParsed['amount'] as num).toDouble(),
          description: description,
          date: date,
          isExpense: aiParsed['isExpense'] ?? true,
          category: category,
          smsId: smsId,
          account: account,
          isAiRefined: false,
        );
      }
    }

    return transaction;
  }

  /// Resolves the smart SMS scan start time so syncing bridges any multi-day gap
  /// since [lastSyncIso] with a safety overlap, bounded between [minWindow] and [maxWindow].
  static DateTime resolveSmartLookbackStart({
    DateTime? now,
    String? lastSyncIso,
    Duration minWindow = const Duration(hours: 24),
    Duration maxWindow = const Duration(days: 14),
    Duration firstSyncWindow = const Duration(days: 7),
    Duration overlap = const Duration(hours: 1),
  }) {
    final current = now ?? DateTime.now();
    final minCutoff = current.subtract(minWindow);
    final maxCutoff = current.subtract(maxWindow);

    if (lastSyncIso == null || lastSyncIso.trim().isEmpty) {
      final firstCutoff = current.subtract(firstSyncWindow);
      return firstCutoff.isBefore(maxCutoff) ? maxCutoff : firstCutoff;
    }

    final parsed = DateTime.tryParse(lastSyncIso.trim());
    if (parsed == null || parsed.isAfter(current)) {
      return minCutoff;
    }

    final withOverlap = parsed.subtract(overlap);
    if (withOverlap.isAfter(minCutoff)) return minCutoff;
    if (withOverlap.isBefore(maxCutoff)) return maxCutoff;
    return withOverlap;
  }

  /// Returns true when SMS auto-sync has not run within [staleThreshold].
  static bool isSyncStale({
    DateTime? now,
    String? lastSyncIso,
    Duration staleThreshold = const Duration(hours: 6),
  }) {
    if (lastSyncIso == null || lastSyncIso.trim().isEmpty) return true;
    final parsed = DateTime.tryParse(lastSyncIso.trim());
    if (parsed == null) return true;
    final current = now ?? DateTime.now();
    if (parsed.isAfter(current)) return false;
    return current.difference(parsed) >= staleThreshold;
  }

  /// Human-readable lookback label shown in the SMS sync progress banner.
  static String describeLookbackWindow(DateTime from, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(from);
    if (diff.inHours <= 25) {
      return 'Scanning messages from the last 24h...';
    }
    final days = (diff.inHours / 24).ceil();
    return 'Catching up on last $days days of messages...';
  }

  /// Runs a silent, non-blocking SMS catch-up when opening Finances if the last
  /// sync is older than [staleThreshold]. Safe no-op on non-Android platforms.
  static Future<int> performSmartCatchUpIfStale({
    Duration staleThreshold = const Duration(hours: 6),
  }) async {
    if (!_isNativeAndroidSupported || _isSyncingLock) return 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      final smsEnabled = prefs.getBool('enableSmsImport') ?? true;
      final fmEnabled = prefs.getBool('showFinancialManager') ?? false;
      if (!smsEnabled || !fmEnabled) return 0;
      if (!await hasPermission()) return 0;
      if (!isSyncStale(
        lastSyncIso: prefs.getString('lastSmsSyncTime'),
        staleThreshold: staleThreshold,
      )) {
        return 0;
      }
      return await performSmsSync(trigger: SmsSyncTrigger.catchUp);
    } catch (e) {
      debugPrint('SmsService.performSmartCatchUpIfStale error: $e');
      return 0;
    }
  }

  /// Unified, thread-safe entry point for SMS synchronization across manual & background triggers.
  static Future<int> performSmsSync({
    required SmsSyncTrigger trigger,
    DateTime? fromTime,
    bool bypassTombstones = false,
    void Function(int scanned, int total, int found)? onProgress,
    void Function(List<String> titles)? onImportedTitles,
  }) async {
    if (!isSupported || (!kIsWeb && Platform.isIOS)) return 0;
    if (_isSyncingLock) {
      debugPrint('[SmsService] Sync already active. Skipping trigger: $trigger');
      return 0;
    }
    _isSyncingLock = true;
    _cancelRequested = false;

    try {
      final prefs = await SharedPreferences.getInstance();
      final startCutoff = fromTime ??
          resolveSmartLookbackStart(
            lastSyncIso: prefs.getString('lastSmsSyncTime'),
          );
      final initialMessage = describeLookbackWindow(startCutoff);

      _syncProgressController.add(SmsSyncProgress(
        isSyncing: true,
        message: initialMessage,
      ));

      if (!await hasPermission()) {
        _syncProgressController.add(const SmsSyncProgress(
          isSyncing: false,
          message: 'SMS permission not granted.',
        ));
        return 0;
      }

      await reloadSmsContacts();
      await TransactionCategory.reload();

      int currentAlreadyImported = 0;
      var importedTitles = <String>[];
      final count = await syncInboxFrom(
        startCutoff,
        bypassTombstones: bypassTombstones,
        onAlreadyImported: (already) {
          currentAlreadyImported = already;
        },
        onImportedTitles: (titles) {
          importedTitles = titles;
          onImportedTitles?.call(titles);
        },
        onProgress: (scanned, total, found) {
          onProgress?.call(scanned, total, found);
          _syncProgressController.add(SmsSyncProgress(
            isSyncing: true,
            scanned: scanned,
            total: total,
            found: found,
            alreadyImported: currentAlreadyImported,
            message: total == 0 ? initialMessage : null,
          ));
        },
      );

      if (_cancelRequested) {
        debugPrint('[SmsService] Sync cancelled, skipping completion update');
        _syncProgressController.add(SmsSyncProgress(
          isSyncing: false,
          scanned: 0,
          total: 0,
          found: count,
          alreadyImported: currentAlreadyImported,
          message: 'Sync cancelled by user',
        ));
        return count;
      }

      final now = DateTime.now();
      await prefs.setString('lastSmsSyncTime', now.toIso8601String());
      await prefs.setInt('lastSmsSyncCount', count);

      String completionMsg;
      if (count > 0) {
        final base = 'Imported $count transaction${count == 1 ? "" : "s"}';
        if (importedTitles.isNotEmpty) {
          final preview = importedTitles.take(3).join(', ');
          completionMsg = '$base • $preview';
        } else if (currentAlreadyImported > 0) {
          completionMsg = 'Imported $count new transaction${count == 1 ? "" : "s"} ($currentAlreadyImported up-to-date)';
        } else {
          completionMsg = base;
        }
      } else if (currentAlreadyImported > 0) {
        completionMsg = 'All $currentAlreadyImported recent transaction${currentAlreadyImported == 1 ? " is" : "s are"} up-to-date';
      } else {
        completionMsg = 'Up to date • No new transactions found';
      }

      _syncProgressController.add(SmsSyncProgress(
        isSyncing: false,
        scanned: 0,
        total: 0,
        found: count,
        alreadyImported: currentAlreadyImported,
        message: completionMsg,
        isSilent: trigger == SmsSyncTrigger.catchUp && count == 0,
      ));

      return count;
    } catch (e) {
      debugPrint('SmsService.performSmsSync error: $e');
      _syncProgressController.add(SmsSyncProgress(isSyncing: false, message: 'Sync error: $e'));
      return 0;
    } finally {
      _isSyncingLock = false;
    }
  }

  /// Manually triggers the exact daily auto-sync pipeline (scanning recent SMS)
  /// and updates SharedPreferences last sync stats. Returns the count of imported transactions.
  static Future<int> performDailySyncManualTrigger({
    void Function(int scanned, int total, int found)? onProgress,
  }) async {
    return performSmsSync(
      trigger: SmsSyncTrigger.manualDashboard,
      onProgress: onProgress,
    );
  }

  static const kDailySyncTaskName = 'com.saadhjawwadh.notebook.dailySync';

  static Duration calculateDailySyncDelay(String timeStr) {
    try {
      final parts = timeStr.split(':');
      if (parts.length != 2) return const Duration(hours: 24);
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        return const Duration(hours: 24);
      }

      final now = DateTime.now();
      var target = DateTime(now.year, now.month, now.day, hour, minute);
      if (!target.isAfter(now.add(const Duration(seconds: 30)))) {
        target = target.add(const Duration(days: 1));
      }
      return target.difference(now);
    } catch (e) {
      debugPrint('Error calculating delay: $e');
      return const Duration(hours: 24);
    }
  }

  static Future<void> syncDailySyncSchedule() async {
    if (!_isNativeAndroidSupported) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool('dailySyncEnabled') ?? false;

      // Cancel any existing task first to avoid multiple triggers
      await Workmanager().cancelByUniqueName(kDailySyncTaskName);

      if (!enabled) return;

      final timeStr = prefs.getString('dailySyncTime') ?? '20:00';
      final delay = calculateDailySyncDelay(timeStr);
      await Workmanager().registerOneOffTask(
        kDailySyncTaskName,
        kDailySyncTaskName,
        initialDelay: delay,
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints: Constraints(
          networkType: NetworkType.notRequired,
        ),
      );
      debugPrint('Daily SMS Auto-Sync task scheduled for $timeStr with delay: $delay');
    } catch (e) {
      debugPrint('Error scheduling SMS auto-sync: $e');
    }
  }

  static Future<bool> performDailyTransactionSync() async {
    WidgetsFlutterBinding.ensureInitialized();
    bool success = false;
    try {
      final prefs = await SharedPreferences.getInstance();

      // Double-check settings and permission
      if (!(prefs.getBool('dailySyncEnabled') ?? false)) return true;
      if (!await hasPermission()) return true;

      var importedTitles = <String>[];
      final count = await performSmsSync(
        trigger: SmsSyncTrigger.backgroundScheduled,
        onImportedTitles: (titles) => importedTitles = titles,
      );

      // Notify the user ONLY if 1 or more new transactions were synced
      if (count > 0) {
        final preview = importedTitles.take(3).join(', ');
        final body = preview.isNotEmpty
            ? 'Synced $count new transaction${count == 1 ? "" : "s"} • $preview'
            : 'Synced $count new bank transaction${count == 1 ? "" : "s"} from your messages.';
        await NotificationService.showNotification(
          id: 101,
          title: '💳 SMS Auto-Sync Complete',
          body: body,
        );
      }

      success = true;
    } catch (e) {
      debugPrint('performDailyTransactionSync error: $e');
      success = false;
    } finally {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getBool('dailySyncEnabled') ?? false) {
          final timeStr = prefs.getString('dailySyncTime') ?? '20:00';
          final delay = calculateDailySyncDelay(timeStr);
          await Workmanager().registerOneOffTask(
            kDailySyncTaskName,
            kDailySyncTaskName,
            initialDelay: delay,
            existingWorkPolicy: ExistingWorkPolicy.replace,
            constraints: Constraints(
              networkType: NetworkType.notRequired,
            ),
          );
        }
      } catch (e) {
        debugPrint('Error re-registering daily sync task: $e');
      }
    }
    return success;
  }

  /// Deprecated: Streamlined to Scheduled Daily Auto-Sync, Live Listener, and Manual Triggers only.
  /// Unsolicited background polling on app launch and resume has been removed to conserve battery and CPU.
  @Deprecated('Use performDailySyncManualTrigger or scheduled daily auto-sync instead')
  static Future<void> performAppLaunchCatchUpSync({bool force = false}) async {
    // Only execute if explicitly forced by a direct caller
    if (!force) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final fmEnabled = prefs.getBool('showFinancialManager') ?? false;
      final dailySyncEnabled = prefs.getBool('dailySyncEnabled') ?? false;
      if (!fmEnabled && !dailySyncEnabled) return;
      if (!await hasPermission()) return;

      final count = await performSmsSync(
        trigger: SmsSyncTrigger.catchUp,
        fromTime: DateTime.now().subtract(const Duration(hours: 24)),
      );
      debugPrint('Forced catch-up sync completed: $count transactions imported');
    } catch (e) {
      debugPrint('Forced catch-up sync error: $e');
    }
  }

  /// Attempts to locate the original raw SMS body from the device inbox using transaction.smsId.
  static Future<String?> getOriginalSmsBody(TransactionModel transaction) async {
    if (!isSupported || (!kIsWeb && Platform.isIOS)) return null;
    if (transaction.smsId == null) return null;
    try {
      final parts = transaction.smsId!.split('_');
      final messageId = int.tryParse(parts.first);
      if (messageId != null && await hasPermission()) {
        final messages = await telephony.getInboxSms(
          columns: [SmsColumn.BODY, SmsColumn.ID],
          filter: SmsFilter.where(SmsColumn.ID).equals(messageId.toString()),
        );
        if (messages.isNotEmpty && messages.first.body != null && messages.first.body!.isNotEmpty) {
          return messages.first.body;
        }
      }
    } catch (e) {
      debugPrint('SmsService.getOriginalSmsBody error: $e');
    }
    return null;
  }

  /// Refines a single transaction using Gemini Nano AI.
  /// First attempts full SMS re-parsing using the original SMS body if available;
  /// falls back to refining the current description string directly.
  static Future<TransactionModel?> refineSingleTransactionWithAi(
    TransactionModel transaction, {
    HybridLocalAiService? aiServiceOverride,
    bool skipCategoryReload = false,
  }) async {
    final aiService = aiServiceOverride ?? HybridLocalAiService();
    if (aiServiceOverride == null && !await aiService.isSupported()) return null;

    if (!skipCategoryReload) {
      await TransactionCategory.reload();
    }
    final activeCategories = TransactionCategory.allNames;
    final fullSmsBody = await getOriginalSmsBody(transaction);

    if (fullSmsBody != null && fullSmsBody.isNotEmpty) {
      try {
        final aiParsed = await aiService.parseSmsTransaction(fullSmsBody, activeCategories);
        if (aiParsed != null) {
          final description = (aiParsed['description'] ?? aiParsed['merchant'] ?? transaction.description).toString().trim();
          String category = aiParsed['category'] ?? transaction.category;
          if (category == 'Other' || !activeCategories.contains(category) || category.isEmpty) {
            final classified = await aiService.classifyTransactionCategory(
              description: description,
              smsBody: fullSmsBody,
              isExpense: transaction.isExpense,
              categories: activeCategories,
            );
            category = (classified != null && classified.isNotEmpty)
                ? classified
                : TransactionCategory.fromDescriptionCached('$description $fullSmsBody');
          }
          if (description.isNotEmpty && (description != transaction.description.trim() || category != transaction.category)) {
            return transaction.copy(
              description: description,
              category: category,
            );
          }
        }
      } catch (e) {
        debugPrint('AI re-parsing failed: $e');
      }
    }

    // Fallback refinement using current description text
    try {
      final refinedDesc = await aiService.refineTransactionDescription(
        transaction.description,
        fullSmsBody ?? transaction.description,
      );
      final finalDesc = (refinedDesc != null && refinedDesc.trim().isNotEmpty)
          ? refinedDesc.trim()
          : transaction.description.trim();

      String finalCategory = transaction.category;
      if (finalCategory == 'Other' || !activeCategories.contains(finalCategory) || finalCategory.isEmpty) {
        final classified = await aiService.classifyTransactionCategory(
          description: finalDesc,
          smsBody: fullSmsBody ?? transaction.description,
          isExpense: transaction.isExpense,
          categories: activeCategories,
        );
        finalCategory = (classified != null && classified.isNotEmpty)
            ? classified
            : TransactionCategory.fromDescriptionCached('$finalDesc ${fullSmsBody ?? ""}');
      }

      if (finalDesc != transaction.description.trim() || finalCategory != transaction.category) {
        return transaction.copy(
          description: finalDesc,
          category: finalCategory,
        );
      }
    } catch (e) {
      debugPrint('AI description refinement failed: $e');
    }

    return null;
  }

  /// Bulk refines unrefined SMS transactions created within a smart window (start of today or since last sync, max 24 hours).
  /// Returns the total count of successfully refined transactions.
  static Future<int> performBulkAiRefine({
    Duration? lookbackWindow,
    void Function(int processed, int total)? onProgress,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('useOnDeviceAi') ?? true)) return 0;
    } catch (_) {}

    final aiService = HybridLocalAiService();
    if (!await aiService.isSupported()) return 0;

    final now = DateTime.now();
    // Default to scanning the full 24-hour window so background auto-fetched transactions
    // that arrived earlier in the day or overnight are comprehensively refined.
    final cutoff = now.subtract(lookbackWindow ?? const Duration(hours: 24));

    final allTransactions = await TransactionRepository.instance.readAllTransactions();
    final candidates = allTransactions.where((t) {
      return t.deletedAt == null &&
          t.smsId != null &&
          !t.isAiRefined &&
          (t.date.isAfter(cutoff) || t.date.isAtSameMomentAs(cutoff));
    }).toList();

    if (candidates.isEmpty) return 0;

    await TransactionCategory.reload();

    int refinedCount = 0;
    int processedCount = 0;
    onProgress?.call(0, candidates.length);

    for (final t in candidates) {
      processedCount++;
      final refined = await refineSingleTransactionWithAi(
        t,
        aiServiceOverride: aiService,
        skipCategoryReload: true,
      );
      // Re-read live row to guard against concurrent user edits or deletions while AI was running
      final fresh = t.id != null
          ? await TransactionRepository.instance.readTransaction(t.id!)
          : null;
      if (fresh == null ||
          fresh.deletedAt != null ||
          fresh.isAiRefined ||
          fresh.dateModified != t.dateModified) {
        onProgress?.call(processedCount, candidates.length);
        continue;
      }
      if (refined != null) {
        final updated = refined.copy(isAiRefined: true);
        await TransactionRepository.instance.updateTransaction(updated);
        refinedCount++;
      } else {
        // Even if description wasn't altered, mark as AI checked so we don't repeat
        await TransactionRepository.instance.updateTransaction(fresh.copy(isAiRefined: true));
      }
      onProgress?.call(processedCount, candidates.length);
    }

    return refinedCount;
  }
}

@pragma('vm:entry-point')
Future<void> backgroundMessageHandler(SmsMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Setup SharedPreferences and database config for the isolate
    await SmsService.reloadSmsContacts();
    await TransactionCategory.reload();

    final transaction = await SmsService._parseWithAiFallback(
      body: message.body ?? '',
      address: message.address ?? '',
      messageId: message.id,
      messageDate: message.date,
      allowedSenderIds: SmsService._allowedSenderIds,
      blockedSenderIds: SmsService._blockedSenderIds,
      customExpenseRules: SmsService._customExpenseRules,
      customIncomeRules: SmsService._customIncomeRules,
      customSmsRules: SmsService._customSmsRules,
    );
    if (transaction != null) {
      if (transaction.category != SmsConstants.reversalSentinel &&
          await TransactionRepository.instance.hasCrossSenderDuplicate(
            transaction.amount,
            transaction.date,
            isExpense: transaction.isExpense,
          )) {
        return;
      }
      final inserted = await TransactionRepository.instance.createSmsTransaction(transaction);
      if (inserted != null) {
        if (message.address != null && message.address!.isNotEmpty) {
          await SmsService._autoRegisterSender(message.address!);
        }
        if (transaction.category == SmsConstants.reversalSentinel) {
          final target = await TransactionRepository.instance.findReversalTarget(transaction.amount, transaction.date);
          if (target != null) {
            await TransactionRepository.instance.deleteTransaction(target.id!);
          }
          await TransactionRepository.instance.deleteTransaction(inserted.id!);
        } else {
          await NotificationService.showNotification(
            id: inserted.id ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000),
            title: inserted.isExpense ? '💳 Expense Auto-Imported' : '💰 Income Auto-Imported',
            body: '${inserted.isExpense ? "Spent" : "Received"} ${inserted.amount.toStringAsFixed(0)} • ${inserted.description}',
          );
          if (inserted.isExpense && !inserted.isTransfer) {
            await NotificationService.checkBudgetThresholdsForCategory(inserted.category);
          }
        }
        await WidgetHelper.updateWidgetData();
      }
    }
  } catch (e) {
    debugPrint('backgroundMessageHandler error: $e');
  }
}
