import 'dart:async';
import 'package:flutter/material.dart';
import '../../../data/transaction_model.dart';
import '../data/transaction_repository.dart';
import '../../../data/repositories/recurring_rule_repository.dart';
import '../../../services/hybrid_local_ai_service.dart';
import '../../../services/p2p_sync_service.dart';
import '../../../services/sms_service.dart';
import '../presentation/screens/financial_manager_screen.dart';

/// High-level SMS sync visual status mirroring [SyncStatus] in Notes P2P sync.
enum SmsSyncStatus { idle, syncing, completed, error }

/// ChangeNotifier managing state and financial metrics for Financial Manager.
class FinancialManagerProvider extends ChangeNotifier {
  final TransactionRepository _repository = TransactionRepository.instance;
  StreamSubscription? _syncSubscription;
  StreamSubscription? _smsSyncSubscription;
  StreamSubscription<TransactionModel>? _incomingSmsSubscription;
  bool _isDisposed = false;

  List<TransactionModel> _allTransactions = [];
  List<TransactionModel> _filteredTransactions = [];
  List<TransactionModel> _allDateFiltered = [];
  List<TransactionModel> _trashedTransactions = [];
  List<Map<String, dynamic>> _monthlyData = [];
  bool _isLoading = false;
  bool _isSmsSyncing = SmsService.isSyncing;
  SmsSyncStatus _smsSyncStatus =
      SmsService.isSyncing ? SmsSyncStatus.syncing : SmsSyncStatus.idle;
  bool _isAutoRefining = false;
  bool _hasRunSessionMaintenance = false;
  SmsSyncProgress? _smsSyncProgress = SmsService.isSyncing
      ? const SmsSyncProgress(
          isSyncing: true,
          message: 'Scanning messages from the last 24h...',
        )
      : null;
  SmsSyncProgress? _lastCompletedSmsSyncProgress;
  int _smsSyncCompletionSeq = 0;
  bool _holdSmsSyncUntilReleased = false;
  SmsSyncProgress? _bufferedSmsSyncCompletion;

  List<TransactionModel> _unmodifiableFiltered = const [];
  List<TransactionModel> _unmodifiableDateFiltered = const [];
  List<TransactionModel> _unmodifiableTrashed = const [];
  List<Map<String, dynamic>> _unmodifiableMonthlyData = const [];
  List<String> _cachedActiveCategories = const [];
  Map<String, double> _cachedCategoryExpenses = const {};
  Map<String, double> _cachedCurrentMonthCategoryExpenses = const {};
  double _cachedTotalDateExpense = 0.0;

  DateTimeRange _selectedRange = DateTimeRange(
    start: DateTime(DateTime.now().year, DateTime.now().month, 1),
    end: DateTime.now(),
  );
  String? _selectedCategory;
  String _selectedAccount = 'all'; // 'all', 'daily', 'savings'

  FinancialManagerProvider() {
    _syncSubscription = P2pSyncService.instance.syncEvents.listen((result) {
      if (_isDisposed) return;
      if (result.success && (result.syncedCount > 0 || result.receivedCount > 0)) {
        loadTransactions();
      }
    });
    _smsSyncSubscription =
        SmsService.syncProgressStream.listen(handleSmsSyncProgress);
    _incomingSmsSubscription = SmsService.incomingTransactions.listen((_) {
      if (_isDisposed) return;
      unawaited(loadTransactions());
    });
    FinancialManagerScreen.refreshNotifier.addListener(_onExternalRefreshNotifier);
  }

  void _onExternalRefreshNotifier() {
    loadTransactions();
  }

  /// Processes an incoming [SmsSyncProgress] update from [SmsService].
  void handleSmsSyncProgress(SmsSyncProgress progress) {
    if (_isDisposed) return;
    if (progress.isSyncing) {
      _isSmsSyncing = true;
      _smsSyncStatus = SmsSyncStatus.syncing;
      _smsSyncProgress = progress;
      _bufferedSmsSyncCompletion = null;
      notifyListeners();
      return;
    }

    final lowerMsg = (progress.message ?? '').toLowerCase();
    final isCancelled = lowerMsg.contains('cancelled');
    final isError = lowerMsg.startsWith('sync error') ||
        lowerMsg.contains('permission not granted');

    if (_holdSmsSyncUntilReleased && !isCancelled && !isError) {
      _bufferedSmsSyncCompletion = progress;
      if (progress.found > 0) {
        unawaited(loadTransactions());
      }
      return;
    }

    _commitSmsSyncCompletion(progress);
  }

  /// Immediately enters the active syncing visual state when the user triggers
  /// quick sync so the top-bar morph indicator and progress banner appear on
  /// frame 1 without waiting for the first async stream emission.
  void beginSmsSync({bool holdUntilReleased = false}) {
    if (_isDisposed) return;
    _isSmsSyncing = true;
    _smsSyncStatus = SmsSyncStatus.syncing;
    _holdSmsSyncUntilReleased = holdUntilReleased;
    _bufferedSmsSyncCompletion = null;
    _smsSyncProgress = const SmsSyncProgress(
      isSyncing: true,
      message: 'Scanning messages from the last 24h...',
    );
    notifyListeners();
  }

  /// Releases any minimum-visibility hold started by [beginSmsSync].
  ///
  /// When [forceIdleIfUnfinished] is true and [SmsService.isSyncing] is false
  /// with no buffered completion, guarantees the spinner cleanly settles back
  /// to idle so it can never get stuck.
  void releaseSmsSyncHold({bool forceIdleIfUnfinished = false}) {
    if (_isDisposed) return;
    _holdSmsSyncUntilReleased = false;
    final buffered = _bufferedSmsSyncCompletion;
    if (buffered != null) {
      _bufferedSmsSyncCompletion = null;
      _commitSmsSyncCompletion(buffered, alreadyReloaded: buffered.found > 0);
      return;
    }
    if (forceIdleIfUnfinished && _isSmsSyncing && !SmsService.isSyncing) {
      _isSmsSyncing = false;
      _smsSyncStatus = SmsSyncStatus.idle;
      _smsSyncProgress = null;
      notifyListeners();
    }
  }

  /// Cancels an active SMS sync immediately, clearing any local hold so the
  /// banner and top-bar morph indicator dismiss on the next frame.
  void cancelSmsSync() {
    if (_isDisposed) return;
    final hadActiveLocalSync = _isSmsSyncing;
    _holdSmsSyncUntilReleased = false;
    _bufferedSmsSyncCompletion = null;
    SmsService.cancelSync();
    if (hadActiveLocalSync && _isSmsSyncing && !SmsService.isSyncing) {
      _commitSmsSyncCompletion(
        const SmsSyncProgress(
          isSyncing: false,
          message: 'Sync cancelled by user',
        ),
      );
    }
  }

  void _commitSmsSyncCompletion(
    SmsSyncProgress progress, {
    bool alreadyReloaded = false,
  }) {
    _holdSmsSyncUntilReleased = false;
    _bufferedSmsSyncCompletion = null;
    _isSmsSyncing = false;
    _smsSyncProgress = progress;

    final lowerMsg = (progress.message ?? '').toLowerCase();
    if (lowerMsg.startsWith('sync error') ||
        lowerMsg.contains('permission not granted')) {
      _smsSyncStatus = SmsSyncStatus.error;
    } else if (lowerMsg.contains('cancelled')) {
      _smsSyncStatus = SmsSyncStatus.idle;
    } else {
      _smsSyncStatus = SmsSyncStatus.completed;
    }

    _lastCompletedSmsSyncProgress = progress;
    _smsSyncCompletionSeq++;

    if (!alreadyReloaded && progress.found > 0) {
      unawaited(loadTransactions());
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _syncSubscription?.cancel();
    _smsSyncSubscription?.cancel();
    _incomingSmsSubscription?.cancel();
    FinancialManagerScreen.refreshNotifier.removeListener(_onExternalRefreshNotifier);
    super.dispose();
  }

  String _searchQuery = '';
  bool _searchAllTime = false;
  DateTime _selectedMonth = DateTime.now();

  double _totalIncome = 0;
  double _totalExpense = 0;
  double _allTimeIncome = 0;
  double _allTimeExpense = 0;
  double _balance = 0;
  double _dailyCashFlow = 0;
  double _savingsVaultCashFlow = 0;
  double _dailyBalance = 0;
  double _savingsVaultBalance = 0;

  List<TransactionModel> get allTransactions => List.unmodifiable(_allTransactions);
  List<TransactionModel> get transactions => _unmodifiableFiltered;
  List<TransactionModel> get allDateFiltered => _unmodifiableDateFiltered;
  List<TransactionModel> get accountDateFiltered => _selectedAccount == 'all'
      ? _unmodifiableDateFiltered
      : _unmodifiableDateFiltered.where((t) => t.account == _selectedAccount).toList();
  List<TransactionModel> get trashedTransactions => _unmodifiableTrashed;
  List<Map<String, dynamic>> get monthlyData => _unmodifiableMonthlyData;
  int get trashedCount => _trashedTransactions.length;
  DateTimeRange get selectedRange => _selectedRange;
  String? get selectedCategory => _selectedCategory;
  String get selectedAccount => _selectedAccount;
  bool get isLoading => _isLoading;
  bool get isSmsSyncing => _isSmsSyncing;
  bool get hasPendingSmsSyncHold => _holdSmsSyncUntilReleased;
  SmsSyncStatus get smsSyncStatus => _smsSyncStatus;
  SmsSyncProgress? get smsSyncProgress => _smsSyncProgress;
  SmsSyncProgress? get lastCompletedSmsSyncProgress =>
      _lastCompletedSmsSyncProgress;
  int get smsSyncCompletionSeq => _smsSyncCompletionSeq;
  String get searchQuery => _searchQuery;
  bool get searchAllTime => _searchAllTime;
  DateTime get selectedMonth => _selectedMonth;

  double get totalIncome => _totalIncome;
  double get totalExpense => _totalExpense;
  double get allTimeIncome => _allTimeIncome;
  double get allTimeExpense => _allTimeExpense;
  double get balance => _balance;
  double get dailyCashFlow => _dailyCashFlow;
  double get savingsVaultCashFlow => _savingsVaultCashFlow;
  double get dailyBalance => _dailyBalance;
  double get savingsVaultBalance => _savingsVaultBalance;

  List<String> get activeCategories => _cachedActiveCategories;

  Map<String, double> get categoryExpenses => _cachedCategoryExpenses;

  /// Current calendar-month expenses by category (excluding transfers and
  /// reversals), respecting [selectedAccount] when filtered.
  Map<String, double> get currentMonthCategoryExpenses =>
      _cachedCurrentMonthCategoryExpenses;

  double get totalDateExpense => _cachedTotalDateExpense;

  Future<void> loadTransactions({bool showLoading = false}) async {
    if (_isDisposed) return;
    if (showLoading || _allTransactions.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      if (!_hasRunSessionMaintenance) {
        _hasRunSessionMaintenance = true;
        try {
          await RecurringRuleRepository.instance.materializeDueRules();
          await _repository.clearOldTransactionTrash(days: 30);
        } catch (_) {}
      }

      final results = await Future.wait<dynamic>([
        _repository.readAllTransactions(),
        _repository.readTrashedTransactions(),
        _repository.getMonthlyTransactionSummary(6).catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (_isDisposed) return;

      _allTransactions = results[0] as List<TransactionModel>;
      _trashedTransactions = results[1] as List<TransactionModel>;
      _monthlyData = results[2] as List<Map<String, dynamic>>;
      _unmodifiableTrashed = List.unmodifiable(_trashedTransactions);
      _unmodifiableMonthlyData = List.unmodifiable(_monthlyData);

      _applyFilters();
      _triggerForegroundAiCatchUpIfNeeded();
    } catch (e) {
      debugPrint('Error loading transactions: $e');
    } finally {
      _isLoading = false;
      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  Future<void> refresh() => loadTransactions();

  /// Checks for any non-deleted SMS transactions from the last 24 hours that
  /// have not yet been refined by on-device AI and runs bulk refinement in the background.
  void _triggerForegroundAiCatchUpIfNeeded() {
    if (_isDisposed || _isAutoRefining) return;
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    final hasUnrefinedRecentSms = _allTransactions.any(
      (t) =>
          t.deletedAt == null &&
          t.smsId != null &&
          !t.isAiRefined &&
          (t.date.isAfter(cutoff) || t.date.isAtSameMomentAs(cutoff)),
    );
    if (!hasUnrefinedRecentSms) return;

    _isAutoRefining = true;
    unawaited(_runForegroundAiCatchUp());
  }

  Future<void> _runForegroundAiCatchUp() async {
    try {
      final refinedCount = await SmsService.performBulkAiRefine();
      if (_isDisposed || refinedCount <= 0) return;

      final refreshed = await TransactionRepository.instance.readAllTransactions();
      if (_isDisposed) return;
      _allTransactions = refreshed;
      _applyFilters();
      notifyListeners();
    } catch (e) {
      debugPrint('Foreground AI catch-up error: $e');
    } finally {
      _isAutoRefining = false;
    }
  }
  Future<void> refreshTransactions({bool showLoading = false}) async {
    if (showLoading && _filteredTransactions.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }
    await loadTransactions();
  }

  void setSelectedRange(DateTimeRange range) {
    _selectedRange = range;
    _applyFilters();
    notifyListeners();
  }

  void setSelectedAccount(String account) {
    _selectedAccount = account;
    _applyFilters();
    notifyListeners();
  }

  void setSelectedCategory(String? category) {
    _selectedCategory = (category == null || category == 'All') ? null : category;
    _applyFilters();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setSearchAllTime(bool value) {
    if (_searchAllTime == value) return;
    _searchAllTime = value;
    _applyFilters();
    notifyListeners();
  }

  void setSelectedMonth(DateTime month) {
    _selectedMonth = month;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    final start = DateTime(_selectedRange.start.year, _selectedRange.start.month, _selectedRange.start.day);
    final end = DateTime(_selectedRange.end.year, _selectedRange.end.month, _selectedRange.end.day);

    _allDateFiltered = _allTransactions.where((t) {
      if (t.category == '__reversal__') return false;
      final tDate = DateTime(t.date.year, t.date.month, t.date.day);
      return tDate.isAfter(start.subtract(const Duration(days: 1))) &&
          tDate.isBefore(end.add(const Duration(days: 1)));
    }).toList();

    final searchPool = (_searchAllTime && _searchQuery.trim().isNotEmpty)
        ? _allTransactions.where((t) => t.category != '__reversal__').toList()
        : _allDateFiltered;
    final qLower = _searchQuery.trim().toLowerCase();

    _filteredTransactions = searchPool.where((tx) {
      final matchesQuery = qLower.isEmpty ||
          tx.description.toLowerCase().contains(qLower) ||
          tx.category.toLowerCase().contains(qLower) ||
          (tx.notes?.toLowerCase().contains(qLower) ?? false) ||
          tx.amount.toStringAsFixed(2).contains(qLower) ||
          tx.amount.toStringAsFixed(0).contains(qLower);

      final matchesCategory = _selectedCategory == null ||
          _selectedCategory == 'All' ||
          tx.category == _selectedCategory;

      final matchesAccount = _selectedAccount == 'all' ||
          tx.account == _selectedAccount;

      return matchesQuery && matchesCategory && matchesAccount;
    }).toList();

    _unmodifiableDateFiltered = List.unmodifiable(_allDateFiltered);
    _unmodifiableFiltered = List.unmodifiable(_filteredTransactions);

    final catSet = <String>{};
    final catExpenses = <String, double>{};
    double dateExpenseSum = 0.0;
    for (final t in _allDateFiltered) {
      catSet.add(t.category);
      if (t.isExpense && !t.isTransfer && t.category != '__reversal__') {
        catExpenses[t.category] = (catExpenses[t.category] ?? 0.0) + t.amount;
        dateExpenseSum += t.amount;
      }
    }
    _cachedActiveCategories = List.unmodifiable(catSet.toList()..sort());
    _cachedCategoryExpenses = Map.unmodifiable(catExpenses);
    _cachedTotalDateExpense = dateExpenseSum;

    final now = DateTime.now();
    final monthExpenses = <String, double>{};
    for (final t in _allTransactions) {
      if (t.deletedAt != null || !t.isExpense || t.isTransfer || t.category == '__reversal__') {
        continue;
      }
      if (_selectedAccount != 'all' && t.account != _selectedAccount) continue;
      if (t.date.year == now.year && t.date.month == now.month) {
        monthExpenses[t.category] = (monthExpenses[t.category] ?? 0.0) + t.amount;
      }
    }
    _cachedCurrentMonthCategoryExpenses = Map.unmodifiable(monthExpenses);

    _calculateTotals();
  }

  void _calculateTotals() {
    _totalIncome = 0;
    _totalExpense = 0;
    _allTimeIncome = 0;
    _allTimeExpense = 0;
    _dailyCashFlow = 0;
    _savingsVaultCashFlow = 0;
    _dailyBalance = 0;
    _savingsVaultBalance = 0;

    for (final tx in _filteredTransactions) {
      final isTransfer = tx.category.toLowerCase() == 'transfer';

      if (!isTransfer) {
        if (tx.isExpense) {
          _totalExpense += tx.amount;
        } else {
          _totalIncome += tx.amount;
        }
      }
    }

    for (final tx in _allDateFiltered) {
      final isSavings = tx.account == 'savings' || tx.account == AccountType.savings;
      final delta = tx.isExpense ? -tx.amount : tx.amount;
      if (isSavings) {
        _savingsVaultCashFlow += delta;
      } else {
        _dailyCashFlow += delta;
      }
    }

    for (final tx in _allTransactions) {
      if (tx.deletedAt != null || tx.category == '__reversal__') continue;
      final isSavings = tx.account == 'savings' || tx.account == AccountType.savings;
      final delta = tx.isExpense ? -tx.amount : tx.amount;
      if (isSavings) {
        _savingsVaultBalance += delta;
      } else {
        _dailyBalance += delta;
      }
      if (tx.category.toLowerCase() != 'transfer') {
        if (tx.isExpense) {
          _allTimeExpense += tx.amount;
        } else {
          _allTimeIncome += tx.amount;
        }
      }
    }

    _balance = _totalIncome - _totalExpense;
  }

  Future<void> addTransaction(TransactionModel transaction) async {
    await _repository.createTransaction(transaction);
    await loadTransactions();
  }

  /// Transfers funds between accounts using double-entry Transfer records.
  Future<void> transferFunds({
    required double amount,
    required String fromAccount,
    required String toAccount,
    String? note,
  }) async {
    if (amount <= 0 || fromAccount == toAccount) return;
    final now = DateTime.now();
    final description = note?.trim().isNotEmpty == true
        ? note!.trim()
        : (fromAccount == AccountType.daily ? 'Vault Deposit' : 'Vault Withdrawal');

    final withdrawal = TransactionModel(
      amount: amount,
      description: '$description (Transfer Out)',
      date: now,
      isExpense: true,
      category: 'Transfer',
      account: fromAccount,
    );

    final deposit = TransactionModel(
      amount: amount,
      description: '$description (Transfer In)',
      date: now,
      isExpense: false,
      category: 'Transfer',
      account: toAccount,
    );

    await _repository.createTransferTransactions(
      withdrawal: withdrawal,
      deposit: deposit,
    );
    await loadTransactions();
  }

  Future<void> deleteTransaction(int id) async {
    final removed = _allTransactions.where((t) => t.id == id).toList();
    if (removed.isNotEmpty) {
      _allTransactions.removeWhere((t) => t.id == id);
      _trashedTransactions.insertAll(0, removed);
      _unmodifiableTrashed = List.unmodifiable(_trashedTransactions);
      _applyFilters();
      notifyListeners();
    }
    await _repository.softDeleteTransaction(id);
    await loadTransactions();
  }

  Future<void> restoreTransaction(int id) async {
    final restored = _trashedTransactions.where((t) => t.id == id).toList();
    if (restored.isNotEmpty) {
      _trashedTransactions.removeWhere((t) => t.id == id);
      _unmodifiableTrashed = List.unmodifiable(_trashedTransactions);
      _allTransactions.addAll(restored);
      _allTransactions.sort((a, b) => b.date.compareTo(a.date));
      _applyFilters();
      notifyListeners();
    }
    await _repository.restoreTransaction(id);
    await loadTransactions();
  }

  Future<void> permanentlyDeleteTransaction(int id) async {
    await _repository.permanentlyDeleteTransaction(id);
    await loadTransactions();
  }

  Future<void> emptyTrash() async {
    await _repository.emptyTrash();
    await loadTransactions();
  }

  Future<int> cleanupDuplicates() async {
    final removed = await _repository.cleanupDuplicates();
    if (removed > 0) {
      await loadTransactions();
    }
    return removed;
  }

  // ── Multi-Selection & Batch Operations ──────────────────────────────────
  bool _isSelectionMode = false;
  bool _isBulkAiRefining = false;
  final Set<int> _selectedTransactionIds = <int>{};

  bool get isSelectionMode => _isSelectionMode;
  bool get isBulkAiRefining => _isBulkAiRefining;
  Set<int> get selectedTransactionIds => Set.unmodifiable(_selectedTransactionIds);
  int get selectedCount => _selectedTransactionIds.length;

  void startSelection(int id) {
    _isSelectionMode = true;
    _selectedTransactionIds.add(id);
    notifyListeners();
  }

  void toggleSelection(int id) {
    if (_selectedTransactionIds.contains(id)) {
      _selectedTransactionIds.remove(id);
      if (_selectedTransactionIds.isEmpty) {
        _isSelectionMode = false;
      }
    } else {
      _selectedTransactionIds.add(id);
      _isSelectionMode = true;
    }
    notifyListeners();
  }

  void selectAll(List<TransactionModel> visibleTransactions) {
    _isSelectionMode = true;
    _selectedTransactionIds.clear();
    for (final tx in visibleTransactions) {
      if (tx.id != null) {
        _selectedTransactionIds.add(tx.id!);
      }
    }
    notifyListeners();
  }

  void clearSelection() {
    _isSelectionMode = false;
    _selectedTransactionIds.clear();
    notifyListeners();
  }

  Future<List<int>> bulkDeleteSelected() async {
    final idsToDelete = _selectedTransactionIds.toList();
    if (idsToDelete.isEmpty) return [];
    final idSet = idsToDelete.toSet();
    final removed = _allTransactions.where((t) => t.id != null && idSet.contains(t.id)).toList();
    _allTransactions.removeWhere((t) => t.id != null && idSet.contains(t.id));
    _trashedTransactions.insertAll(0, removed);
    _unmodifiableTrashed = List.unmodifiable(_trashedTransactions);
    _applyFilters();
    clearSelection();
    await _repository.bulkDeleteTransactions(idsToDelete);
    await loadTransactions();
    return idsToDelete;
  }

  Future<void> bulkRestore(List<int> ids) async {
    if (ids.isEmpty) return;
    await _repository.bulkRestoreTransactions(ids);
    await loadTransactions();
  }

  Future<void> bulkUpdateCategory(String category) async {
    final ids = _selectedTransactionIds.toList();
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    _allTransactions = _allTransactions
        .map((t) => (t.id != null && idSet.contains(t.id)) ? t.copy(category: category) : t)
        .toList();
    _applyFilters();
    clearSelection();
    await _repository.bulkUpdateCategory(ids, category);
    HybridLocalAiService().invalidateHistoryCache();
    await loadTransactions();
  }

  Future<void> bulkUpdateAccount(String account) async {
    final ids = _selectedTransactionIds.toList();
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    _allTransactions = _allTransactions
        .map((t) => (t.id != null && idSet.contains(t.id)) ? t.copy(account: account) : t)
        .toList();
    _applyFilters();
    clearSelection();
    await _repository.bulkUpdateAccount(ids, account);
    await loadTransactions();
  }

  Future<int> bulkAiRefineSelected() async {
    final ids = _selectedTransactionIds.toList();
    if (ids.isEmpty) return 0;

    _isBulkAiRefining = true;
    notifyListeners();

    int refinedCount = 0;
    try {
      for (final id in ids) {
        final t = await _repository.readTransaction(id);
        if (t == null) continue;
        final refined = await SmsService.refineSingleTransactionWithAi(t);
        if (refined != null) {
          final updated = refined.copy(isAiRefined: true);
          await _repository.updateTransaction(updated);
          refinedCount++;
        } else {
          await _repository.updateTransaction(t.copy(isAiRefined: true));
        }
      }
      await loadTransactions();
    } catch (e) {
      debugPrint('Error in bulkAiRefineSelected: $e');
    } finally {
      _isBulkAiRefining = false;
      clearSelection();
    }
    return refinedCount;
  }
}
