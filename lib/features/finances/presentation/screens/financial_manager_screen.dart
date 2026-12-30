import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'; // Required on Flutter 3.44 CI for ScrollCacheExtent.
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/utils/app_formatters.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import '../../../../data/transaction_model.dart';
import '../../../../data/transaction_category.dart';
import '../../../../services/sms_service.dart';
import 'package:note_taking_app/features/finances/presentation/screens/transaction_editor_screen.dart';
import '../../../../screens/app_lock_screen.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/providers/split_bill_provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../core/ui/edge_fade_mask.dart';
import '../../../../core/ui/staggered_entrance.dart';
import '../../../../widgets/skeleton_card.dart';

import '../widgets/financial_ledger_tab.dart';
import '../widgets/financial_analytics_tab.dart';
import '../widgets/minimal_chart_deck.dart';
import '../widgets/split_bills_tab.dart';
import '../widgets/finance_date_range_sheet.dart';
import '../widgets/finance_hero_summary_card.dart';
import '../widgets/finance_sms_sync_banner.dart';
import '../widgets/finance_top_bar.dart';
import '../../services/spending_forecast_service.dart';
import '../../../../core/routes/app_router.dart';


class FinancialManagerScreen extends StatefulWidget {
  static final ValueNotifier<String?> tabRedirectNotifier = ValueNotifier<String?>(null);
  @Deprecated('Use FinancialManagerProvider.loadTransactions() or context.read<FinancialManagerProvider>() instead')
  static final ValueNotifier<int> refreshNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<String> activeTabNotifier = ValueNotifier<String>('Ledger');

  const FinancialManagerScreen({super.key});

  @override
  State<FinancialManagerScreen> createState() => _FinancialManagerScreenState();
}

class _FinancialManagerScreenState extends State<FinancialManagerScreen> with WidgetsBindingObserver {
  late String _selectedTab;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _analyticsSubView = 0; // 0: Breakdown, 1: Budgets
  bool _showLedgerCharts = false;
  bool _isSearching = false;
  DateTime? _lastResumeReload;
  List<TransactionModel>? _lastGroupedSource;
  String? _lastGroupedCurrency;
  String? _lastGroupedLocale;
  List<dynamic> _cachedGroupedTransactions = const [];
  FinancialManagerProvider? _finProvider;
  int _lastHandledSmsCompletionSeq = 0;
  Timer? _smsSyncMinBeatTimer;
  bool _isCurrentRoute = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initialTab = FinancialManagerScreen.tabRedirectNotifier.value;
    if (initialTab != null) {
      _selectedTab = initialTab;
      FinancialManagerScreen.tabRedirectNotifier.value = null; // consume
    } else {
      _selectedTab = 'Ledger';
    }
    FinancialManagerScreen.activeTabNotifier.value = _selectedTab;
    FinancialManagerScreen.tabRedirectNotifier.addListener(_handleTabRedirect);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<FinancialManagerProvider>().loadTransactions();
        unawaited(SmsService.performSmartCatchUpIfStale());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isCurrentRoute = ModalRoute.isCurrentOf(context) ?? true;
    final nextProvider = context.read<FinancialManagerProvider>();
    if (!identical(nextProvider, _finProvider)) {
      _finProvider?.removeListener(_onFinancialProviderChanged);
      _finProvider = nextProvider;
      _lastHandledSmsCompletionSeq = nextProvider.smsSyncCompletionSeq;
      nextProvider.addListener(_onFinancialProviderChanged);
    }
  }

  void _onFinancialProviderChanged() {
    if (!mounted || _finProvider == null) return;
    final seq = _finProvider!.smsSyncCompletionSeq;
    if (seq == _lastHandledSmsCompletionSeq) return;
    _lastHandledSmsCompletionSeq = seq;
    _smsSyncMinBeatTimer?.cancel();
    _smsSyncMinBeatTimer = null;

    final isActiveTab = TickerMode.getValuesNotifier(context).value.enabled;
    if (!_isCurrentRoute || !isActiveTab) return;

    final progress = _finProvider!.lastCompletedSmsSyncProgress;
    if (progress != null && progress.isSilent && progress.found == 0) return;
    final msg = progress?.message;
    if (msg == null || msg.isEmpty) return;

    final lowerMsg = msg.toLowerCase();
    if (lowerMsg.startsWith('sync error')) {
      AppSnackBar.showError(context, message: msg);
    } else if (lowerMsg.contains('permission not granted')) {
      AppSnackBar.showWarning(context, message: msg);
    } else if (lowerMsg.contains('cancelled')) {
      AppSnackBar.showInfo(
        context,
        message: msg,
        icon: Icons.cancel_outlined,
        duration: const Duration(seconds: 3),
      );
    } else if ((progress?.found ?? 0) > 0) {
      AppSnackBar.showSuccess(context, message: msg);
    } else {
      AppSnackBar.showInfo(
        context,
        message: msg,
        icon: Icons.check_circle_outline_rounded,
        duration: const Duration(seconds: 3),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final now = DateTime.now();
      if (_lastResumeReload == null ||
          now.difference(_lastResumeReload!) >= const Duration(seconds: 30)) {
        _lastResumeReload = now;
        context.read<FinancialManagerProvider>().loadTransactions();
      }
    }
  }

  void _setActiveTab(String rawTab, {int? analyticsSubView}) {
    final normalizedTab = rawTab == 'Ledger'
        ? 'Ledger'
        : rawTab == 'Split Bills'
            ? 'Split Bills'
            : 'Budgets';
    setState(() {
      _selectedTab = normalizedTab;
      if (analyticsSubView != null) {
        _analyticsSubView = analyticsSubView;
      }
    });
    FinancialManagerScreen.activeTabNotifier.value = _selectedTab;
  }

  void _handleTabRedirect() {
    final newTab = FinancialManagerScreen.tabRedirectNotifier.value;
    if (newTab != null && mounted) {
      _setActiveTab(newTab);
      FinancialManagerScreen.tabRedirectNotifier.value = null; // consume
    }
  }

  @override
  void dispose() {
    final provider = _finProvider;
    final hadHold = (_smsSyncMinBeatTimer?.isActive ?? false) ||
        (provider?.hasPendingSmsSyncHold ?? false);
    _smsSyncMinBeatTimer?.cancel();
    _smsSyncMinBeatTimer = null;
    provider?.removeListener(_onFinancialProviderChanged);
    if (hadHold && provider != null) {
      Future.microtask(
        () => provider.releaseSmsSyncHold(forceIdleIfUnfinished: true),
      );
    }
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _searchController.dispose();
    FinancialManagerScreen.tabRedirectNotifier.removeListener(_handleTabRedirect);
    super.dispose();
  }

  Future<void> _handlePullToRefresh() async {
    AppHaptics.lightImpact();
    await _refreshTransactions();
  }

  Future<void> _refreshTransactions({bool showLoading = false}) async {
    if (!mounted) return;
    final finFuture = context.read<FinancialManagerProvider>().refreshTransactions(showLoading: showLoading);
    final splitFuture = context.read<SplitBillProvider?>()?.loadSplitBills(showLoading: false);
    await finFuture;
    if (splitFuture != null) await splitFuture;
  }

  List<dynamic> _buildGroupedTransactions(
    BuildContext context,
    List<TransactionModel> transactions,
    String currency,
  ) {
    final localeTag = Localizations.maybeLocaleOf(context)?.toLanguageTag() ?? 'default';
    if (identical(transactions, _lastGroupedSource) &&
        currency == _lastGroupedCurrency &&
        localeTag == _lastGroupedLocale) {
      return _cachedGroupedTransactions;
    }
    if (transactions.isEmpty) {
      _lastGroupedSource = transactions;
      _lastGroupedCurrency = currency;
      _lastGroupedLocale = localeTag;
      _cachedGroupedTransactions = const [];
      return _cachedGroupedTransactions;
    }
    final l10n = AppLocalizations.of(context);
    final items = <dynamic>[];
    DateTime? lastDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    // Pre-calculate daily net spend per calendar day
    final dailyNetMap = <DateTime, double>{};
    for (final t in transactions) {
      if (t.category.toLowerCase() == 'transfer') continue;
      final tDate = DateTime(t.date.year, t.date.month, t.date.day);
      final delta = t.isExpense ? -t.amount : t.amount;
      dailyNetMap[tDate] = (dailyNetMap[tDate] ?? 0) + delta;
    }

    for (final t in transactions) {
      final tDate = DateTime(t.date.year, t.date.month, t.date.day);
      if (lastDate == null || tDate != lastDate) {
        String header;
        if (tDate == today) {
          header = l10n?.todayLabel ?? 'Today';
        } else if (tDate == yesterday) {
          header = l10n?.yesterdayLabel ?? 'Yesterday';
        } else {
          header = AppFormatters.formatShortDate(context, tDate);
        }

        final dailyNet = dailyNetMap[tDate] ?? 0.0;
        items.add(LedgerDateGroupHeader(dateLabel: header, netDelta: dailyNet));
        lastDate = tDate;
      }
      items.add(t);
    }
    _lastGroupedSource = transactions;
    _lastGroupedCurrency = currency;
    _lastGroupedLocale = localeTag;
    _cachedGroupedTransactions = items;
    return items;
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final finProvider = context.read<FinancialManagerProvider>();
    final selectedPreset = await FinanceDateRangeSheet.show(
      context,
      currentRange: finProvider.selectedRange,
    );

    if (selectedPreset != null && selectedPreset != finProvider.selectedRange) {
      finProvider.setSelectedRange(selectedPreset);
    }
  }

  // ── Dashboard widgets ────────────────────────────────────────────────────

  Future<void> _quickImportRecentSms() async {
    final finProvider = context.read<FinancialManagerProvider>();
    if (finProvider.isSmsSyncing || SmsService.isSyncing) return;

    final granted = await SmsService.hasPermission();
    if (!mounted) return;

    if (!granted) {
      final proceed = await AppDialog.showConfirm(
        context: context,
        title: 'SMS Access',
        message: 'This app needs permission to read your SMS messages '
            'so it can detect and import bank transactions.\n\n'
            'Only messages from recognised bank senders are processed. '
            'No messages are sent off-device or shared.',
        cancelLabel: 'Not now',
        confirmLabel: 'Allow',
      );
      if (proceed != true || !mounted) return;

      final ok = await AppLockScreen.withLockIgnored(
        () => SmsService.requestPermissions(),
      );
      if (!mounted) return;
      if (!ok) {
        AppSnackBar.showWarning(
          context,
          message: 'SMS permission is required to import transactions.',
        );
        return;
      }
    }

    final reduceMotion = AppLayout.shouldReduceMotion(context);
    finProvider.beginSmsSync(holdUntilReleased: !reduceMotion);

    var triggerDone = false;
    _smsSyncMinBeatTimer?.cancel();
    if (!reduceMotion) {
      _smsSyncMinBeatTimer = Timer(AppLayout.animTrustBeat, () {
        _smsSyncMinBeatTimer = null;
        if (mounted) {
          context
              .read<FinancialManagerProvider>()
              .releaseSmsSyncHold(forceIdleIfUnfinished: triggerDone);
        }
      });
    }

    try {
      await SmsService.performDailySyncManualTrigger();
    } finally {
      triggerDone = true;
      final beatStillRunning = _smsSyncMinBeatTimer?.isActive ?? false;
      if (!beatStillRunning) {
        finProvider.releaseSmsSyncHold(forceIdleIfUnfinished: true);
      }
    }
  }

  Widget _buildHeroSummaryCard(
    FinancialManagerProvider finProvider,
    ColorScheme cs,
    TextTheme tt,
    String currency,
  ) {
    return FinanceHeroSummaryCard(
      isLoading: finProvider.isLoading,
      totalIncome: finProvider.totalIncome,
      totalExpense: finProvider.totalExpense,
      allTimeIncome: finProvider.allTimeIncome,
      allTimeExpense: finProvider.allTimeExpense,
      dailyCashFlow: finProvider.dailyCashFlow,
      savingsVaultCashFlow: finProvider.savingsVaultCashFlow,
      dailyBalance: finProvider.dailyBalance,
      savingsVaultBalance: finProvider.savingsVaultBalance,
      selectedRange: finProvider.selectedRange,
      transactions: finProvider.transactions,
      currency: currency,
      selectedAccount: finProvider.selectedAccount,
      onAccountSelected: (newAccount) {
        finProvider.setSelectedAccount(newAccount);
      },
    );
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final settings = Provider.of<SettingsProvider>(context);
    final currency = settings.currencySymbol;
    final finProvider = Provider.of<FinancialManagerProvider>(context);
    final splitProvider = Provider.of<SplitBillProvider?>(context);
    final hasSelection = finProvider.isSelectionMode || (splitProvider?.isSelectionMode ?? false);
    final topBarHeight = MediaQuery.paddingOf(context).top +
        MediaQuery.textScalerOf(context).scale(72.0).clamp(72.0, 92.0);

    return PopScope(
      canPop: !hasSelection && !_isSearching,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (finProvider.isSelectionMode) {
          finProvider.clearSelection();
        } else if (splitProvider?.isSelectionMode ?? false) {
          splitProvider!.clearSelection();
        } else if (_isSearching) {
          setState(() {
            _isSearching = false;
            _searchController.clear();
          });
          finProvider.setSearchQuery('');
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          onRefresh: _handlePullToRefresh,
          edgeOffset: topBarHeight,
          displacement: 28.0,
          color: colorScheme.primary,
          backgroundColor: colorScheme.surfaceContainerHigh,
          strokeWidth: 2.5,
          elevation: 2.0,
          child: AnimationLimiter(
            child: CustomScrollView(
              controller: _scrollController,
              scrollCacheExtent: const ScrollCacheExtent.pixels(600.0),
              slivers: _buildSlivers(
                colorScheme,
                textTheme,
                currency,
                settings,
                finProvider,
                topBarHeight,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSlivers(
    ColorScheme colorScheme,
    TextTheme textTheme,
    String currency,
    SettingsProvider settings,
    FinancialManagerProvider finProvider,
    double topBarHeight,
  ) {
    final showBudgets = settings.enableBudgetsAndAnalytics;
    final showSplitBills = settings.showSplitBills;
    final effectiveTab = (showBudgets || _selectedTab != 'Budgets') && (showSplitBills || _selectedTab != 'Split Bills')
        ? _selectedTab
        : 'Ledger';

    return [
            SliverAppBar(
              pinned: true,
              floating: false,
              snap: false,
              primary: false,
              backgroundColor: Colors.transparent,
              elevation: 0,
              toolbarHeight: topBarHeight,
              titleSpacing: 0,
              automaticallyImplyLeading: false,
              flexibleSpace: Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: MediaQuery.paddingOf(context).top + 6,
                    start: 16 + MediaQuery.paddingOf(context).left,
                    end: 16 + MediaQuery.paddingOf(context).right,
                    bottom: 6,
                  ),
                  child: Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      height: MediaQuery.textScalerOf(context).scale(60.0).clamp(60.0, 80.0),
                      child: FinanceTopBar(
                      isSearching: _isSearching,
                      searchController: _searchController,
                      currency: currency,
                      onExitSearch: () {
                        setState(() {
                          _isSearching = false;
                          _searchController.clear();
                        });
                        context.read<FinancialManagerProvider>().setSearchQuery('');
                      },
                      onStartSearch: () {
                        setState(() {
                          if (_selectedTab != 'Ledger' && _selectedTab != 'Split Bills') {
                            _selectedTab = 'Ledger';
                          }
                          _isSearching = true;
                        });
                      },
                      onSelectDateRange: () => _selectDateRange(context),
                      onQuickImportRecentSms: _quickImportRecentSms,
                      onOpenSavingsGoals: () => setState(() => _selectedTab = 'Budgets'),
                      onRefreshTransactions: _refreshTransactions,
                    ),
                  ),
                ),
              ),
            ),
            ),

            SliverToBoxAdapter(
              child: Builder(
                builder: (context) {
                  final reduceMotion = AppLayout.shouldReduceMotion(context);
                  final showBanner =
                      finProvider.isSmsSyncing && settings.enableSmsImport;
                  return AnimatedSize(
                    duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                    curve: AppLayout.curveStrongEaseOut,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration:
                          reduceMotion ? Duration.zero : AppLayout.animFast,
                      switchInCurve: AppLayout.curveStrongEaseOut,
                      switchOutCurve: AppLayout.curveEmphasizedAccelerate,
                      transitionBuilder: (child, animation) =>
                          AppLayout.scaleFadeTransitionBuilder(
                        child,
                        animation,
                        reduceMotion: reduceMotion,
                      ),
                      child: showBanner
                          ? FinanceSmsSyncBanner(
                              key: const ValueKey('finance_sms_sync_banner'),
                              progress: finProvider.smsSyncProgress,
                              onCancel: () {
                                _smsSyncMinBeatTimer?.cancel();
                                _smsSyncMinBeatTimer = null;
                                finProvider.cancelSmsSync();
                              },
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('finance_sms_sync_banner_empty'),
                            ),
                    ),
                  );
                },
              ),
            ),

            // ── Hero summary card (net + income/expense breakdown) ────────
            // Only displayed for Ledger & Budgets tabs; Split Bills has its own dedicated Split Summary Hero Card
            if (effectiveTab != 'Split Bills')
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  position: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _buildHeroSummaryCard(
                        finProvider, colorScheme, textTheme, currency),
                  ),
                ),
              ),

            // ── Tab selector ──────────────────────────────────────────────
            if (showBudgets || showSplitBills)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: _buildTabSelector(colorScheme, settings),
                ),
              )
            else
              const SliverToBoxAdapter(
                child: SizedBox(height: 12),
              ),
            if (effectiveTab == 'Ledger') ...[
        // ── Active search query badge indicator & Search All Time toggle ──
        if (finProvider.searchQuery.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!_isSearching)
                    InputChip(
                      avatar: Icon(Icons.search, size: 16, color: colorScheme.onPrimaryContainer),
                      label: Text('Search: "${finProvider.searchQuery}"'),
                      backgroundColor: colorScheme.primaryContainer,
                      onDeleted: () {
                        _searchController.clear();
                        finProvider.setSearchQuery('');
                      },
                    ),
                  FilterChip(
                    label: const Text('Search All Time'),
                    selected: finProvider.searchAllTime,
                    onSelected: (val) => finProvider.setSearchAllTime(val),
                  ),
                ],
              ),
            ),
          ),

        // ── Category & compact chart toggle chips ─────────────────────
        if (finProvider.activeCategories.isNotEmpty ||
            (showBudgets &&
                (finProvider.categoryExpenses.isNotEmpty ||
                    finProvider.monthlyData.isNotEmpty))) ...[
          SliverToBoxAdapter(
            child: StaggeredEntrance(
              position: 4,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: EdgeFadeMask(
                  axis: EdgeFadeAxis.horizontalRight,
                  fadeColor: colorScheme.surface,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                    children: [
                      if (showBudgets &&
                          (finProvider.categoryExpenses.isNotEmpty ||
                              finProvider.monthlyData.isNotEmpty)) ...[
                        FilterChip(
                          showCheckmark: false,
                          avatar: Icon(
                            Icons.show_chart_rounded,
                            size: 16,
                            color: _showLedgerCharts
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                          ),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Trends'),
                              const SizedBox(width: 2),
                              AnimatedRotation(
                                turns: _showLedgerCharts ? 0.5 : 0.0,
                                duration: AppLayout.shouldReduceMotion(context)
                                    ? Duration.zero
                                    : AppLayout.animFast,
                                curve: AppLayout.curveStrongEaseOut,
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: _showLedgerCharts
                                      ? colorScheme.onPrimaryContainer
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          selected: _showLedgerCharts,
                          selectedColor: colorScheme.primaryContainer,
                          labelStyle: TextStyle(
                            color: _showLedgerCharts
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                            fontWeight: _showLedgerCharts ? FontWeight.w600 : FontWeight.normal,
                          ),
                          side: BorderSide(
                            color: _showLedgerCharts
                                ? colorScheme.primary
                                : colorScheme.outlineVariant,
                            width: _showLedgerCharts ? 1.2 : 0.8,
                          ),
                          onSelected: (selected) {
                            setState(() {
                              _showLedgerCharts = selected;
                            });
                          },
                        ),
                        if (finProvider.activeCategories.isNotEmpty)
                          Container(
                            width: 1,
                            height: 20,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                          ),
                      ],
                      if (finProvider.activeCategories.isNotEmpty) ...[
                        FilterChip(
                          showCheckmark: false,
                          avatar: const Icon(Icons.all_inclusive, size: 16),
                          label: const Text('All Categories'),
                          selected: finProvider.selectedCategory == null,
                          onSelected: (_) {
                            finProvider.setSelectedCategory(null);
                          },
                        ),
                        const SizedBox(width: 8),
                        ...finProvider.activeCategories.map((cat) {
                          final catColor = TransactionCategory.adaptiveColor(context, cat);
                          final catIcon = TransactionCategory.iconFor(cat);
                          final selected = finProvider.selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: FilterChip(
                              showCheckmark: false,
                              avatar: Icon(
                                catIcon,
                                size: 16,
                                color: selected ? catColor : colorScheme.onSurfaceVariant,
                              ),
                              label: Text(cat),
                              selected: selected,
                              onSelected: (_) {
                                finProvider.setSelectedCategory(selected ? null : cat);
                              },
                              selectedColor: catColor.withValues(alpha: 0.2),
                              checkmarkColor: catColor,
                              labelStyle: TextStyle(
                                color: selected ? catColor : colorScheme.onSurfaceVariant,
                                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                              ),
                              side: BorderSide(
                                color: selected ? catColor : colorScheme.outline,
                                width: selected ? 1.5 : 0.5,
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                ),
              ),
            ),
          ),
        ],

        // ── Collapsible Minimalist Chart Deck (collapsed by default for immediate ledger feed) ──
        if (_showLedgerCharts &&
            showBudgets &&
            (finProvider.categoryExpenses.isNotEmpty || finProvider.monthlyData.isNotEmpty))
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Builder(
                builder: (context) {
                  final forecast =
                      SpendingForecastService.calculateMonthlyForecast(
                    transactions: finProvider.allTransactions,
                    categoryBudgets: settings.categoryBudgets,
                  );
                  return MinimalChartDeck(
                    monthlyData: finProvider.monthlyData,
                    categoryExpenses: finProvider.categoryExpenses,
                    totalExpense: finProvider.totalDateExpense,
                    currency: currency,
                    forecast: forecast,
                    onTapDetailsWithPage: (page) {
                      _setActiveTab('Budgets', analyticsSubView: (page == 2) ? 1 : 0);
                    },
                    onTapDetails: () {
                      _setActiveTab('Budgets', analyticsSubView: 0);
                    },
                  );
                },
              ),
            ),
          ),

        // ── Transaction list ──────────────────────────────────────────
            if (finProvider.isLoading)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  AppLayout.bottomScrollClearance(context),
                ),
                sliver: const SliverToBoxAdapter(
                  child: SkeletonPulseScope(
                    child: Column(
                      children: [
                        SkeletonCard.transactionRow(),
                        SizedBox(height: AppLayout.spaceS),
                        SkeletonCard.transactionRow(),
                        SizedBox(height: AppLayout.spaceS),
                        SkeletonCard.transactionRow(),
                        SizedBox(height: AppLayout.spaceS),
                        SkeletonCard.transactionRow(),
                        SizedBox(height: AppLayout.spaceS),
                        SkeletonCard.transactionRow(),
                      ],
                    ),
                  ),
                ),
              )
            else
              FinancialLedgerTab(
                groupedTransactions: _buildGroupedTransactions(context, finProvider.transactions, currency),
                currency: currency,
                onRefresh: _refreshTransactions,
                onDuplicate: (transaction) async {
                  final duplicate = TransactionModel(
                    amount: transaction.amount,
                    description: '${transaction.description} (Copy)',
                    date: DateTime.now(),
                    isExpense: transaction.isExpense,
                    category: transaction.category,
                    smsId: null,
                    account: transaction.account,
                  );
                  await finProvider.addTransaction(duplicate);
                  if (mounted) {
                    AppSnackBar.showSuccess(
                      context,
                      message: 'Duplicated "${transaction.description}"',
                    );
                  }
                },
                onDelete: (transaction) async {
                  if (transaction.id != null) {
                    await finProvider.deleteTransaction(transaction.id!);
                  }

                  if (mounted) {
                    AppSnackBar.show(
                      context,
                      message: 'Deleted "${transaction.description}"',
                      icon: Icons.delete_outline_rounded,
                      action: SnackBarAction(
                        label: 'UNDO',
                        onPressed: () async {
                          if (transaction.id != null) {
                            await finProvider.restoreTransaction(transaction.id!);
                          }
                        },
                      ),
                    );
                  }
                },
                onUndoDelete: (transaction) async {
                  if (transaction.id != null) {
                    await finProvider.restoreTransaction(transaction.id!);
                  }
                },
                onAddFirstTransaction: () async {
                  if (!mounted) return;
                  await AppRouter.push(context, const TransactionEditorScreen());
                  await _refreshTransactions();
                },
              ),
      ] else if (effectiveTab == 'Budgets') ...[
        // ── Tab 2: Insights, Budgets & Intelligence Dashboard ─────────────
        FinancialAnalyticsTab(
          transactions: finProvider.accountDateFiltered,
          monthlyData: finProvider.monthlyData,
          currentMonthCategoryExpenses: finProvider.currentMonthCategoryExpenses,
          currency: currency,
          settings: settings,
          onRefresh: _refreshTransactions,
          initialDeckIndex: _analyticsSubView,
          onCategoryDrillDown: (category) {
            finProvider.setSelectedCategory(category);
            _setActiveTab('Ledger');
          },
        ),
      ] else if (effectiveTab == 'Split Bills') ...[
        // ── Tab 3: Split Bills & Shared Liabilities (flattened sliver) ──
        const SplitBillsTab(),
      ],
    ];
  }

  // Helper tab selector: 2 or 3-segment toggle for Ledger, Budgets & Split Bills
  Widget _buildTabSelector(ColorScheme colorScheme, SettingsProvider settings) {
    final showBudgets = settings.enableBudgetsAndAnalytics;
    final showSplitBills = settings.showSplitBills;

    if (!showBudgets && !showSplitBills) {
      return const SizedBox.shrink();
    }

    final effectiveSelected = (showBudgets || _selectedTab != 'Budgets') && (showSplitBills || _selectedTab != 'Split Bills')
        ? _selectedTab
        : 'Ledger';

    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment<String>(
            value: 'Ledger',
            label: Text(l10n?.ledger ?? 'Ledger', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
          ),
          if (showBudgets)
            const ButtonSegment<String>(
              value: 'Budgets',
              label: Text('Insights', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
              icon: Icon(Icons.insights_rounded, size: 18),
            ),
          if (showSplitBills)
            ButtonSegment<String>(
              value: 'Split Bills',
              label: Text(l10n?.splitBillsTitle ?? 'Split Bills', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
              icon: const Icon(Icons.pie_chart_outline_rounded, size: 18),
            ),
        ],
        selected: {effectiveSelected},
        onSelectionChanged: (Set<String> newSelection) {
          final finProvider = Provider.of<FinancialManagerProvider>(context, listen: false);
          if (finProvider.isSelectionMode) {
            finProvider.clearSelection();
          }
          final splitProvider = Provider.of<SplitBillProvider?>(context, listen: false);
          if (splitProvider?.isSelectionMode ?? false) {
            splitProvider!.clearSelection();
          }
          _setActiveTab(newSelection.first);
          if (_scrollController.hasClients && _scrollController.offset > 0) {
            _scrollController.jumpTo(0.0);
          }
        },
        style: SegmentedButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.padded,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          selectedBackgroundColor: colorScheme.secondaryContainer,
          selectedForegroundColor: colorScheme.onSecondaryContainer,
          backgroundColor: colorScheme.surfaceContainerLow,
          foregroundColor: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
