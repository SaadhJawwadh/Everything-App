import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/edge_fade_mask.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../core/ui/expressive_floating_toolbar.dart';
import '../../../../data/database_helper.dart';
import '../../../../data/database_constants.dart';
import '../../../../data/transaction_model.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import '../../../../data/transaction_category.dart';
import '../../data/models/split_bill_model.dart';
import '../../data/transaction_repository.dart';
import '../../providers/financial_manager_provider.dart';
import '../../providers/split_bill_provider.dart';
import '../../services/debt_simplifier_service.dart';
import '../../services/split_share_service.dart';
import '../screens/financial_manager_screen.dart';
import '../screens/split_bill_editor_screen.dart';
import 'settle_up_sheet.dart';
import '../../../../core/routes/app_router.dart';

class SplitBillsTab extends StatefulWidget {
  const SplitBillsTab({super.key});

  @override
  State<SplitBillsTab> createState() => _SplitBillsTabState();
}

class _SplitBillsTabState extends State<SplitBillsTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _selectedBillIds = {};

  bool get _isSelectionMode => _selectedBillIds.isNotEmpty;

  void _toggleSelection(String id) {
    AppHaptics.selectionClick();
    setState(() {
      if (_selectedBillIds.contains(id)) {
        _selectedBillIds.remove(id);
      } else {
        _selectedBillIds.add(id);
      }
    });
  }

  Future<int?> _unsettleParticipant(
    BuildContext context,
    SplitBillProvider splitProvider,
    SplitParticipantModel p,
    SplitBillModel bill,
  ) async {
    int? removedTxId = await splitProvider.toggleParticipantPaid(p.id, false);

    // Fallback for legacy records before schema v25 that lack a linked settlementTransactionId.
    if (removedTxId == null) {
      final contactName = p.contactName.trim().toLowerCase() == 'you' ? bill.payerName.trim() : p.contactName.trim();
      try {
        final db = await DatabaseHelper.instance.database;
        final settlementRows = await db.query(
          TableNames.transactions,
          columns: [TransactionFields.id],
          where: '${TransactionFields.deletedAt} IS NULL AND (${TransactionFields.description} LIKE ? OR ${TransactionFields.description} LIKE ?)',
          whereArgs: ['%$contactName - Split settlement%', '%Paid $contactName - Split settlement%'],
          orderBy: '${TransactionFields.date} DESC',
          limit: 1,
        );
        if (settlementRows.isNotEmpty) {
          final txId = settlementRows.first[TransactionFields.id] as int;
          await TransactionRepository.instance.deleteTransaction(txId);
          removedTxId = txId;
        }
      } catch (_) {}
    }

    if (context.mounted) {
      try {
        await Provider.of<FinancialManagerProvider>(context, listen: false).loadTransactions();
      } catch (_) {}
    }
    return removedTxId;
  }

  Widget _buildSimplifyGroupDebtsCard(
    BuildContext context,
    String groupTag,
    List<SplitBillModel> groupBills,
    String currency,
  ) {
    final transfers = DebtSimplifierService.simplifyGroupDebts(groupBills);
    if (transfers.isEmpty) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM, vertical: AppLayout.spaceS),
      child: Row(
        children: [
          Icon(Icons.auto_fix_high_rounded, color: colorScheme.primary, size: 20),
          const SizedBox(width: AppLayout.spaceS),
          Expanded(
            child: Text(
              'Simplify "$groupTag" (${transfers.length} transfer${transfers.length == 1 ? '' : 's'})',
              style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () {
              AppHaptics.selectionClick();
              AppBottomSheet.show(
                context: context,
                title: 'Simplified Plan: $groupTag',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final t in transfers)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.swap_horiz_rounded),
                        title: Text('${t.from} → ${t.to}'),
                        trailing: Text(
                          '$currency ${t.amount.toStringAsFixed(2).replaceAll('.00', '')}',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    const SizedBox(height: AppLayout.spaceM),
                    FilledButton.icon(
                      onPressed: () async {
                        final msg = SplitShareService.formatGroupSettlementMessage(
                          groupTag,
                          transfers,
                          currencySymbol: currency,
                        );
                        Navigator.pop(context);
                        await SplitShareService.shareText(
                          msg,
                          subject: 'Settlement Plan: $groupTag',
                        );
                      },
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share Plan'),
                    ),
                  ],
                ),
              );
            },
            child: const Text('View'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmUnsettleContact(
    BuildContext context,
    SplitBillProvider splitProvider,
    String contactName,
  ) async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Reopen Bills with $contactName?',
      message: 'This will undo the settlement for $contactName, reopen unpaid balances, and remove the settlement transaction from your ledger.',
      confirmLabel: 'Reopen Bills',
      isDestructive: false,
    );
    if (confirmed != true) return;

    final removedTxIds = await splitProvider.unsettleAllForContact(contactName);

    // Legacy fallback for records before schema v25 when no linked transaction IDs were stored.
    if (removedTxIds.isEmpty) {
      try {
        final db = await DatabaseHelper.instance.database;
        final settlementRows = await db.query(
          TableNames.transactions,
          columns: [TransactionFields.id],
          where: '${TransactionFields.deletedAt} IS NULL AND (${TransactionFields.description} LIKE ? OR ${TransactionFields.description} LIKE ?)',
          whereArgs: ['%$contactName - Split settlement%', '%Paid $contactName - Split settlement%'],
          orderBy: '${TransactionFields.date} DESC',
          limit: 1,
        );
        if (settlementRows.isNotEmpty) {
          final txId = settlementRows.first[TransactionFields.id] as int;
          await TransactionRepository.instance.deleteTransaction(txId);
        }
      } catch (_) {}
    }

    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Provider.of<FinancialManagerProvider>(context, listen: false).loadTransactions();
    } catch (_) {}
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text('Settlement undone. Bills with $contactName are reopened.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _clearSelection() {
    AppHaptics.selectionClick();
    setState(() {
      _selectedBillIds.clear();
    });
  }

  Future<void> _bulkDeleteBills(SplitBillProvider splitProvider) async {
    final count = _selectedBillIds.length;
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete $count Split Bill${count == 1 ? "" : "s"}?',
      message: 'Are you sure you want to delete the selected split bills?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed == true) {
      final idsToDelete = List<String>.from(_selectedBillIds);
      for (final id in idsToDelete) {
        await splitProvider.deleteBill(id);
      }
      setState(() => _selectedBillIds.clear());
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted $count split bill${count == 1 ? "" : "s"}'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () async {
                for (final id in idsToDelete) {
                  await splitProvider.restoreBill(id);
                }
              },
            ),
          ),
        );
      }
    }
  }

  Future<void> _bulkShareReminders(SplitBillProvider splitProvider) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final currency = settings.currencySymbol;
    final selectedBills = splitProvider.bills.where((b) => _selectedBillIds.contains(b.id)).toList();
    if (selectedBills.isEmpty) return;
    for (final bill in selectedBills) {
      if (!bill.isFullySettled && mounted) {
        await SplitShareService.shareToWhatsAppOrSystem(
          bill,
          defaultPaymentInfo: settings.defaultPaymentInfo,
          currencySymbol: currency,
        );
      }
    }
    setState(() => _selectedBillIds.clear());
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<SplitBillProvider>(context, listen: false).loadSplitBills(showLoading: true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final splitProvider = Provider.of<SplitBillProvider>(context);
    final currency = context.select<SettingsProvider, String>((s) => s.currencySymbol);

    final bills = splitProvider.filteredBills.where((b) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return b.title.toLowerCase().contains(q) ||
          b.payerName.toLowerCase().contains(q) ||
          b.participants.any((p) => p.contactName.toLowerCase().contains(q));
    }).toList();

    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _clearSelection();
      },
      child: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () => splitProvider.loadSplitBills(showLoading: false),
            child: AnimationLimiter(
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                scrollCacheExtent: const ScrollCacheExtent.pixels(600.0),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(AppLayout.spaceM, AppLayout.spaceS, AppLayout.spaceM, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Dynamic Split Summary Hero Card
                          _buildHeroSummaryCard(context, splitProvider, isDark, currency),

                          const SizedBox(height: AppLayout.spaceM),

                          // 2. View Mode Selector (People vs Bills)
                          Center(
                            child: SegmentedButton<int>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment<int>(
                                  value: 0,
                                  label: Text(
                                    'People (${splitProvider.contactBalances.length})',
                                    style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
                                  ),
                                  icon: const Icon(Icons.people_alt_outlined, size: 18),
                                ),
                                ButtonSegment<int>(
                                  value: 1,
                                  label: Text(
                                    'Bills (${splitProvider.bills.length})',
                                    style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
                                  ),
                                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                                ),
                              ],
                              selected: {splitProvider.activeViewMode},
                              onSelectionChanged: (set) {
                                if (_isSelectionMode) _clearSelection();
                                splitProvider.setViewMode(set.first);
                              },
                              style: SegmentedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                selectedBackgroundColor: colorScheme.secondaryContainer,
                                selectedForegroundColor: colorScheme.onSecondaryContainer,
                                backgroundColor: colorScheme.surfaceContainerLow,
                              ),
                            ),
                          ),

                          const SizedBox(height: AppLayout.spaceM),

                          // Search Field (Material 3 SearchBar)
                          SearchBar(
                            controller: _searchController,
                            hintText: 'Search friends or bills...',
                            leading: const Icon(Icons.search_rounded, size: 20),
                            trailing: [
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                            ],
                            elevation: const WidgetStatePropertyAll(0),
                            backgroundColor: WidgetStatePropertyAll(colorScheme.surfaceContainerHigh),
                            shape: WidgetStatePropertyAll(
                              RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppLayout.radiusMAX)),
                            ),
                            constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
                            padding: const WidgetStatePropertyAll(
                              EdgeInsets.symmetric(horizontal: 16),
                            ),
                            onChanged: (val) => setState(() => _searchQuery = val.trim()),
                          ),

                          const SizedBox(height: AppLayout.spaceM),

                          // 3. Filter Chips Bar
                          _buildFilterBar(context, splitProvider),

                          if (splitProvider.activeGroupTag != null &&
                              splitProvider.activeGroupTag!.trim().isNotEmpty) ...[
                            const SizedBox(height: AppLayout.spaceS),
                            _buildSimplifyGroupDebtsCard(
                              context,
                              splitProvider.activeGroupTag!,
                              splitProvider.bills
                                  .where((b) => b.deletedAt == null && b.groupTag == splitProvider.activeGroupTag)
                                  .toList(),
                              currency,
                            ),
                          ],

                          const SizedBox(height: AppLayout.spaceS),
                        ],
                      ),
                    ),
                  ),

                  // 4. Content Section (People View vs Bills View)
                  if (splitProvider.isLoading && splitProvider.bills.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: ExpressiveShapeMorphIndicator(size: 42)),
                      ),
                    )
                  else if (splitProvider.activeViewMode == 0)
                    _buildPeopleSliver(context, splitProvider)
                  else
                    _buildBillsSliver(context, bills, splitProvider),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppLayout.fabBottomPadding + 96),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: AppLayout.spaceM,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: AppLayout.shouldReduceMotion(context) ? Duration.zero : AppLayout.animFast,
              switchInCurve: AppLayout.curveStrongEaseOut,
              switchOutCurve: AppLayout.curveEmphasizedAccelerate,
              transitionBuilder: (child, animation) {
                if (AppLayout.shouldReduceMotion(context)) {
                  return FadeTransition(opacity: animation, child: child);
                }
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.0, 1.0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                );
              },
              child: _isSelectionMode
                  ? SafeArea(
                      key: const ValueKey('split_bills_selection_toolbar'),
                      top: false,
                      child: Center(
                        child: ExpressiveFloatingToolbar(
                          isVibrant: true,
                          mainAxisSize: MainAxisSize.min,
                          margin: EdgeInsets.zero,
                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                          children: [
                            ExpressiveFloatingToolbar.labeledActionButton(
                              icon: Icons.share_rounded,
                              label: 'Remind',
                              color: colorScheme.primary,
                              onPressed: () => _bulkShareReminders(splitProvider),
                            ),
                            ExpressiveFloatingToolbar.spacer(),
                            ExpressiveFloatingToolbar.labeledActionButton(
                              icon: Icons.delete_outline_rounded,
                              label: 'Delete',
                              color: colorScheme.error,
                              onPressed: () => _bulkDeleteBills(splitProvider),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSummaryCard(BuildContext context, SplitBillProvider splitProvider, bool isDark, String currency) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    final successColor = semantic?.success ?? colorScheme.primary;
    final debtColor = colorScheme.error;
    final owedToUser = splitProvider.totalOwedToUser;
    final userOwes = splitProvider.totalUserOwes;
    final net = splitProvider.netBalance;

    final heroAlpha = isDark ? 0.20 : 0.50;
    final heroBg = colorScheme.primaryContainer.withValues(alpha: heroAlpha);

    return AppCard(
      padding: const EdgeInsets.all(AppLayout.spaceL),
      backgroundColor: heroBg,
      border: BorderSide(
        color: colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.25),
        width: 1.2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.pie_chart_outline_rounded, color: colorScheme.primary, size: 20),
                    const SizedBox(width: AppLayout.spaceS),
                    Flexible(
                      child: Text(
                        'Split Summary',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppLayout.spaceS),
              // Net Position (plain typographic hierarchy)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    net >= 0
                        ? '+$currency ${net.toStringAsFixed(2).replaceAll('.00', '')} net owed'
                        : '-$currency ${net.abs().toStringAsFixed(2).replaceAll('.00', '')} net you owe',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: net >= 0 ? successColor : debtColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppLayout.spaceL),
          Row(
            children: [
              // You are owed metric (flat tonal surface, no nested border cage)
              Expanded(
                child: InkWell(
                  onTap: () {
                    splitProvider.setFilter('i_am_owed');
                  },
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  child: Container(
                    padding: const EdgeInsets.all(AppLayout.spaceM),
                    decoration: BoxDecoration(
                      color: successColor.withValues(alpha: isDark ? 0.12 : 0.08),
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.arrow_downward_rounded, color: successColor, size: 16),
                            const SizedBox(width: AppLayout.spaceXS),
                            Text(
                              'You are owed',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: successColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppLayout.spaceXS),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$currency ${owedToUser.toStringAsFixed(2).replaceAll('.00', '')}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: successColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppLayout.spaceM),
              // You owe metric (flat tonal surface, no nested border cage)
              Expanded(
                child: InkWell(
                  onTap: () {
                    splitProvider.setFilter('i_owe');
                  },
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  child: Container(
                    padding: const EdgeInsets.all(AppLayout.spaceM),
                    decoration: BoxDecoration(
                      color: debtColor.withValues(alpha: isDark ? 0.12 : 0.08),
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.arrow_upward_rounded, color: debtColor, size: 16),
                            const SizedBox(width: AppLayout.spaceXS),
                            Text(
                              'You owe',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: debtColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppLayout.spaceXS),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$currency ${userOwes.toStringAsFixed(2).replaceAll('.00', '')}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: debtColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(BuildContext context, SplitBillProvider splitProvider) {
    final filters = [
      {'id': 'all', 'label': 'All', 'icon': null},
      {'id': 'unsettled', 'label': 'Unsettled', 'icon': Icons.hourglass_top_rounded},
      {'id': 'settled', 'label': 'Settled', 'icon': Icons.check_circle_outline_rounded},
      {'id': 'i_am_owed', 'label': 'I am owed', 'icon': Icons.arrow_downward_rounded},
      {'id': 'i_owe', 'label': 'I owe', 'icon': Icons.arrow_upward_rounded},
    ];

    return EdgeFadeMask(
      axis: EdgeFadeAxis.horizontalRight,
      fadeStop: 0.92,
      fadeColor: Theme.of(context).colorScheme.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: AppLayout.spaceM),
        child: Row(
        children: [
          ...filters.map((f) {
            final id = f['id']! as String;
            final label = f['label']! as String;
            final icon = f['icon'] as IconData?;
            final isSelected = splitProvider.activeFilter == id && splitProvider.activeGroupTag == null;

            return Padding(
              padding: const EdgeInsets.only(right: AppLayout.spaceS),
              child: FilterChip(
                showCheckmark: false,
                avatar: icon != null ? Icon(icon, size: 16) : null,
                label: Text(label),
                selected: isSelected,
                onSelected: (_) {
                  splitProvider.setFilter(id);
                  splitProvider.setGroupTag(null);
                },
              ),
            );
          }),
          // Group tags
          ...splitProvider.availableGroupTags.map((tag) {
            final isSelected = splitProvider.activeGroupTag == tag;
            return Padding(
              padding: const EdgeInsets.only(right: AppLayout.spaceS),
              child: FilterChip(
                showCheckmark: false,
                label: Text('# $tag'),
                selected: isSelected,
                onSelected: (sel) {
                  splitProvider.setGroupTag(sel ? tag : null);
                },
              ),
            );
          }),
        ],
      ),
      ),
    );
  }

  Widget _buildPeopleSliver(BuildContext context, SplitBillProvider splitProvider) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final balances = splitProvider.contactBalances;
    final contacts = splitProvider.recentContacts;

    if (balances.isEmpty && contacts.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.people_outline_rounded, size: 48, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
                const SizedBox(height: AppLayout.spaceM),
                Text(
                  'No friend balances yet',
                  style: theme.textTheme.titleMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppLayout.spaceXS),
                Text(
                  'Create a split bill to track who owes you and who you owe.',
                  style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppLayout.spaceM),
                FilledButton.icon(
                  onPressed: () {
                    AppRouter.push(context, const SplitBillEditorScreen());
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Split a New Bill'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final allPersonNames = balances.keys.toList();
    for (final c in contacts) {
      if (!allPersonNames.contains(c.name)) {
        allPersonNames.add(c.name);
      }
    }

    final personNames = allPersonNames.where((name) {
      if (_searchQuery.isNotEmpty && !name.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }

      // Filter by active group tag: person must be part of at least one active bill matching groupTag
      if (splitProvider.activeGroupTag != null) {
        final matchesGroup = splitProvider.bills.any((b) {
          if (b.groupTag != splitProvider.activeGroupTag) return false;
          if (b.isPayerUser) {
            return b.participants.any((p) => p.contactName.trim().toLowerCase() == name.trim().toLowerCase());
          } else {
            return b.payerName.trim().toLowerCase() == name.trim().toLowerCase();
          }
        });
        if (!matchesGroup) return false;
      }

      // Filter by active filter status ('all', 'unsettled', 'settled', 'i_am_owed', 'i_owe')
      final netBalance = balances[name] ?? 0.0;
      if (splitProvider.activeFilter == 'unsettled') {
        return netBalance != 0.0;
      } else if (splitProvider.activeFilter == 'settled') {
        return netBalance == 0.0;
      } else if (splitProvider.activeFilter == 'i_am_owed') {
        return netBalance > 0.0;
      } else if (splitProvider.activeFilter == 'i_owe') {
        return netBalance < 0.0;
      }

      return true;
    }).toList();

    if (personNames.isEmpty && _searchQuery.isNotEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.person_search_rounded, size: 48, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
                const SizedBox(height: AppLayout.spaceM),
                Text(
                  'No friends match "$_searchQuery"',
                  style: theme.textTheme.titleMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppLayout.spaceXS),
                Text(
                  'Try searching with a different name or clear the search filter.',
                  style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final semantic = theme.extension<AppSemanticColors>();
    final successColor = semantic?.success ?? colorScheme.primary;
    final debtColor = colorScheme.error;
    final currency = Provider.of<SettingsProvider>(context, listen: false).currencySymbol;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM),
      sliver: SliverList.separated(
        itemCount: personNames.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppLayout.spaceS),
        itemBuilder: (context, index) {
          final name = personNames[index];
          final netBalance = balances[name] ?? 0.0;
          final isOwed = netBalance > 0;
          final owes = netBalance < 0;
          final isSettled = netBalance == 0;

          final openBills = splitProvider.openBillsForContact(name);

          return AnimationConfiguration.staggeredList(
            key: ValueKey('split_person_$name'),
            position: index.clamp(0, 8),
            duration: AppLayout.animShort,
            child: SlideAnimation(
              verticalOffset: AppLayout.shouldReduceMotion(context) ? 0.0 : 16.0,
              curve: AppLayout.curveStrongEaseOut,
              child: FadeInAnimation(
                curve: AppLayout.curveStrongEaseOut,
                child: AppCard(
                  onTap: () => _showContactBillsHistorySheet(
                    context,
                    name,
                    splitProvider,
                    netBalance,
                    currency,
                  ),
                  padding: const EdgeInsets.all(AppLayout.spaceM),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: isOwed
                            ? successColor.withValues(alpha: 0.2)
                            : (owes
                                ? debtColor.withValues(alpha: 0.2)
                                : successColor.withValues(alpha: 0.12)),
                        child: isSettled
                            ? Icon(Icons.check_rounded, size: 18, color: successColor)
                            : Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isOwed ? successColor : (owes ? debtColor : colorScheme.onSurfaceVariant),
                                ),
                              ),
                      ),
                      const SizedBox(width: AppLayout.spaceM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            if (isSettled)
                              Row(
                                children: [
                                  Icon(Icons.check_circle_outline_rounded, size: 13, color: successColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    'All clear • 0 open debts',
                                    style: TextStyle(
                                      color: successColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                isOwed
                                    ? 'Owes you for ${openBills.length} bill${openBills.length == 1 ? '' : 's'}'
                                    : 'You owe for ${openBills.length} bill${openBills.length == 1 ? '' : 's'}',
                                style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            isSettled
                                ? '$currency 0'
                                : (isOwed
                                    ? '+$currency ${netBalance.toStringAsFixed(2).replaceAll('.00', '')}'
                                    : '-$currency ${netBalance.abs().toStringAsFixed(2).replaceAll('.00', '')}'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isOwed ? successColor : (owes ? debtColor : colorScheme.onSurfaceVariant),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (!isSettled) ...[
                            const SizedBox(height: AppLayout.spaceXS),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isOwed) ...[
                                  IconButton(
                                    icon: const Icon(Icons.share_outlined, size: 18),
                                    tooltip: 'Remind on WhatsApp',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      final settings = Provider.of<SettingsProvider>(context, listen: false);
                                      final text = SplitShareService.formatPersonPendingStatement(
                                        contactName: name,
                                        openBills: openBills,
                                        totalAmount: netBalance,
                                        currencySymbol: currency,
                                        defaultPaymentInfo: settings.defaultPaymentInfo,
                                      );
                                      SplitShareService.shareText(
                                        text,
                                        subject: 'Split Balance Reminder - $name',
                                      );
                                    },
                                  ),
                                  const SizedBox(width: AppLayout.spaceXS),
                                ],
                                FilledButton.tonal(
                                  onPressed: () => SettleUpSheet.show(
                                    context,
                                    contactName: name,
                                    netAmount: netBalance,
                                  ),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: const Text('Settle Up', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          ] else ...[
                            Builder(
                              builder: (ctx) {
                                if (!splitProvider.contactHasSettledBills(name)) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: AppLayout.spaceXS),
                                  child: TextButton.icon(
                                    onPressed: () => _confirmUnsettleContact(context, splitProvider, name),
                                    icon: const Icon(Icons.undo_rounded, size: 14),
                                    label: const Text('Undo Settle', style: TextStyle(fontSize: 11)),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBillsSliver(
    BuildContext context,
    List<SplitBillModel> bills,
    SplitBillProvider splitProvider,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final semantic = theme.extension<AppSemanticColors>();
    final successColor = semantic?.success ?? colorScheme.primary;
    final debtColor = colorScheme.error;
    final currency = Provider.of<SettingsProvider>(context, listen: false).currencySymbol;

    if (bills.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 48, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5)),
                const SizedBox(height: AppLayout.spaceM),
                Text(
                  'No split bills found',
                  style: theme.textTheme.titleMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppLayout.spaceM),
                FilledButton.icon(
                  onPressed: () {
                    AppRouter.push(context, const SplitBillEditorScreen());
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Split a New Bill'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM),
      sliver: SliverList.separated(
        itemCount: bills.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppLayout.spaceS),
        itemBuilder: (context, index) {
          final bill = bills[index];
          final isSettled = bill.isFullySettled;
          final totalReceived = bill.totalReceived;
          final totalExpected = bill.totalOthersShare;
          final progress = totalExpected > 0 ? (totalReceived / totalExpected).clamp(0.0, 1.0) : 1.0;

          final isSelected = _selectedBillIds.contains(bill.id);

          return AnimationConfiguration.staggeredList(
            key: ValueKey('split_bill_${bill.id}'),
            position: index.clamp(0, 8),
            duration: AppLayout.animShort,
            child: SlideAnimation(
              verticalOffset: AppLayout.shouldReduceMotion(context) ? 0.0 : 16.0,
              curve: AppLayout.curveStrongEaseOut,
              child: FadeInAnimation(
                curve: AppLayout.curveStrongEaseOut,
                child: InkWell(
                  onTap: () {
                    if (_isSelectionMode) {
                      _toggleSelection(bill.id);
                    } else {
                      AppRouter.push(context, SplitBillEditorScreen(existingBill: bill));
                    }
                  },
                  onLongPress: () {
                    AppHaptics.mediumImpact();
                    _toggleSelection(bill.id);
                  },
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  child: AppCard(
                    padding: const EdgeInsets.all(AppLayout.spaceM),
                    backgroundColor: isSelected
                        ? colorScheme.primaryContainer.withValues(alpha: isDark ? 0.35 : 0.45)
                        : null,
                    border: isSelected
                        ? BorderSide(color: colorScheme.primary, width: 1.5)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title & Status
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (isSelected) ...[
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 18,
                                          color: colorScheme.primary,
                                        ),
                                        const SizedBox(width: AppLayout.spaceXS),
                                      ],
                                      Expanded(
                                        child: Text(
                                          bill.title,
                                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (bill.groupTag != null && bill.groupTag!.isNotEmpty) ...[
                                        const SizedBox(width: AppLayout.spaceXS),
                                        Text(
                                          '#${bill.groupTag!}',
                                          style: theme.textTheme.labelMedium?.copyWith(
                                            color: TransactionCategory.colorFor(bill.groupTag!),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${DateFormat('MMM d, yyyy').format(bill.date)} • Paid by ${bill.payerName}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppLayout.spaceM),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$currency ${bill.totalAmount.toStringAsFixed(2).replaceAll('.00', '')}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Builder(
                                  builder: (context) {
                                    final String statusLabel;
                                    final Color statusColor;
                                    if (!bill.isPayerUser) {
                                      if (bill.isUserSharePaid) {
                                        statusLabel = 'Settled for You';
                                        statusColor = successColor;
                                      } else {
                                        statusLabel = 'You Owe $currency ${bill.userShare.toStringAsFixed(2).replaceAll('.00', '')}';
                                        statusColor = debtColor;
                                      }
                                    } else {
                                      if (isSettled) {
                                        statusLabel = 'Settled';
                                        statusColor = successColor;
                                      } else if (bill.totalReceived > 0) {
                                        statusLabel = 'Partial';
                                        statusColor = colorScheme.primary;
                                      } else {
                                        statusLabel = 'Unsettled';
                                        statusColor = colorScheme.tertiary;
                                      }
                                    }

                                    return Text(
                                      statusLabel,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: statusColor,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),

                        // Action row when Someone Else Paid (flat 1px divider, no duplicate banner)
                        if (!bill.isPayerUser) ...[
                          const SizedBox(height: AppLayout.spaceM),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                          ),
                          const SizedBox(height: AppLayout.spaceS),
                          Row(
                            children: [
                              Icon(
                                bill.isUserSharePaid ? Icons.check_circle_outline_rounded : Icons.pending_actions_rounded,
                                size: 18,
                                color: bill.isUserSharePaid ? successColor : colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  bill.isUserSharePaid
                                      ? 'Your share is settled with ${bill.payerName}'
                                      : 'Settle with ${bill.payerName}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: bill.isUserSharePaid ? successColor : colorScheme.error,
                                  ),
                                ),
                              ),
                              if (bill.isUserSharePaid) ...[
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                  child: IconButton(
                                    icon: const Icon(Icons.undo_rounded, size: 18),
                                    tooltip: 'Reopen your share',
                                    onPressed: () async {
                                      final userPart = bill.userParticipant;
                                      if (userPart != null) {
                                        await _unsettleParticipant(context, splitProvider, userPart, bill);
                                      } else {
                                        final removedTx = await splitProvider.toggleUserShareForBill(bill.id, false);
                                        if (removedTx != null) {
                                          await TransactionRepository.instance.deleteTransaction(removedTx);
                                        }
                                        FinancialManagerScreen.refreshNotifier.value++;
                                        if (context.mounted) {
                                          try {
                                            await Provider.of<FinancialManagerProvider>(context, listen: false).loadTransactions();
                                          } catch (_) {}
                                        }
                                      }
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).clearSnackBars();
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Reopened your share for "${bill.title}"'),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ] else ...[
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: () {
                                    final userPart = bill.userParticipant;
                                    SettleUpSheet.show(
                                      context,
                                      contactName: bill.payerName,
                                      netAmount: -bill.userShare,
                                      specificBill: bill,
                                      specificParticipant: userPart,
                                    );
                                  },
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: const Text('Settle My Share', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ],
                          ),
                        ],

                        // Progress Bar for Payers
                        if (bill.isPayerUser && totalExpected > 0) ...[
                          const SizedBox(height: AppLayout.spaceM),
                          LinearProgressIndicator(
                            value: progress,
                            backgroundColor: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
                          ),
                          const SizedBox(height: AppLayout.spaceXS),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Received $currency ${totalReceived.toStringAsFixed(2).replaceAll('.00', '')} of ${totalExpected.toStringAsFixed(2).replaceAll('.00', '')}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              Text(
                                '${bill.participants.where((p) => p.hasPaid && p.contactName.toLowerCase() != 'you').length}/${bill.participants.where((p) => p.contactName.toLowerCase() != 'you').length} Paid',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ],

                        // Participants Avatars & 1-Tap Toggle
                        const SizedBox(height: AppLayout.spaceM),
                        Wrap(
                          spacing: AppLayout.spaceS,
                          runSpacing: AppLayout.spaceS,
                          children: bill.participants.map((p) {
                            final isYou = p.contactName.trim().toLowerCase() == 'you';
                            final isPayer = (bill.isPayerUser && isYou) ||
                                (!bill.isPayerUser &&
                                    p.contactName.trim().toLowerCase() == bill.payerName.trim().toLowerCase());

                            final formattedAmount = p.shareAmount.toStringAsFixed(2).replaceAll('.00', '');

                            return Semantics(
                              button: !isPayer,
                              label: isYou
                                  ? 'Your share: $currency $formattedAmount, ${isPayer ? 'you paid' : (p.hasPaid ? 'paid' : 'tap to settle')}'
                                  : (bill.isPayerUser
                                      ? 'Mark ${p.contactName} as ${p.hasPaid ? 'unpaid' : 'paid'}'
                                      : '${p.contactName} owes ${bill.payerName}: $currency $formattedAmount, ${p.hasPaid ? 'paid' : 'unpaid'}'),
                              child: InkWell(
                                onTap: isPayer
                                    ? null
                                    : () async {
                                        AppHaptics.selectionClick();
                                        if (isYou) {
                                          if (!p.hasPaid) {
                                            await SettleUpSheet.show(
                                              context,
                                              contactName: bill.payerName,
                                              netAmount: -p.shareAmount,
                                              specificBill: bill,
                                              specificParticipant: p,
                                            );
                                          } else {
                                            final messenger = ScaffoldMessenger.of(context);
                                            FinancialManagerProvider? finProvider;
                                            try {
                                              finProvider = Provider.of<FinancialManagerProvider>(context, listen: false);
                                            } catch (_) {}
                                            final restoredTxId = await _unsettleParticipant(
                                              context,
                                              splitProvider,
                                              p,
                                              bill,
                                            );
                                            messenger.clearSnackBars();
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: const Text('Marked your share as unpaid'),
                                                behavior: SnackBarBehavior.floating,
                                                action: SnackBarAction(
                                                  label: 'UNDO',
                                                  onPressed: () async {
                                                    if (restoredTxId != null) {
                                                      await TransactionRepository.instance.restoreTransaction(restoredTxId);
                                                    }
                                                    await splitProvider.toggleParticipantPaid(
                                                      p.id,
                                                      true,
                                                      settlementTransactionId: restoredTxId,
                                                    );
                                                    try {
                                                      await finProvider?.loadTransactions();
                                                    } catch (_) {}
                                                  },
                                                ),
                                              ),
                                            );
                                          }
                                        } else if (bill.isPayerUser) {
                                          // You paid the bill -> other participants pay YOU back
                                          if (!p.hasPaid) {
                                            await SettleUpSheet.show(
                                              context,
                                              contactName: p.contactName,
                                              netAmount: p.shareAmount,
                                              specificBill: bill,
                                              specificParticipant: p,
                                            );
                                          } else {
                                            final messenger = ScaffoldMessenger.of(context);
                                            FinancialManagerProvider? finProvider;
                                            try {
                                              finProvider = Provider.of<FinancialManagerProvider>(context, listen: false);
                                            } catch (_) {}
                                            final restoredTxId = await _unsettleParticipant(
                                              context,
                                              splitProvider,
                                              p,
                                              bill,
                                            );
                                            messenger.clearSnackBars();
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: Text('Marked ${p.contactName} as unpaid'),
                                                behavior: SnackBarBehavior.floating,
                                                action: SnackBarAction(
                                                  label: 'UNDO',
                                                  onPressed: () async {
                                                    if (restoredTxId != null) {
                                                      await TransactionRepository.instance.restoreTransaction(restoredTxId);
                                                    }
                                                    await splitProvider.toggleParticipantPaid(
                                                      p.id,
                                                      true,
                                                      settlementTransactionId: restoredTxId,
                                                    );
                                                    try {
                                                      await finProvider?.loadTransactions();
                                                    } catch (_) {}
                                                  },
                                                ),
                                              ),
                                            );
                                          }
                                        } else {
                                          // Friend paid the bill -> other friends owe the payer, NOT you!
                                          // Toggling marks it in the split record only; NO ledger transaction.
                                          final messenger = ScaffoldMessenger.of(context);
                                          await splitProvider.toggleParticipantPaid(p.id, !p.hasPaid);
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(p.hasPaid
                                                  ? 'Marked ${p.contactName} as unpaid to ${bill.payerName}'
                                                  : 'Marked ${p.contactName} as paid to ${bill.payerName} (split record only)'),
                                              behavior: SnackBarBehavior.floating,
                                              duration: const Duration(seconds: 2),
                                            ),
                                          );
                                        }
                                      },
                                onLongPress: (!p.hasPaid && !isYou && !isPayer)
                                    ? () async {
                                        final settings = Provider.of<SettingsProvider>(context, listen: false);
                                        AppHaptics.mediumImpact();
                                        final reminder = SplitShareService.formatPersonReminder(
                                          contactName: p.contactName,
                                          billTitle: bill.title,
                                          shareAmount: p.shareAmount,
                                          currencySymbol: currency,
                                          defaultPaymentInfo: settings.defaultPaymentInfo,
                                        );
                                        await SplitShareService.shareText(reminder, subject: 'Split Bill Reminder');
                                      }
                                    : null,
                                borderRadius: BorderRadius.circular(AppLayout.radiusS),
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: p.hasPaid
                                        ? successColor.withValues(alpha: 0.12)
                                        : colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(AppLayout.radiusS),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        p.hasPaid ? Icons.check_circle_rounded : Icons.circle_outlined,
                                        size: 16,
                                        color: p.hasPaid ? successColor : colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isYou
                                            ? 'You: $currency $formattedAmount'
                                            : (bill.isPayerUser
                                                ? '${p.contactName}: $currency $formattedAmount'
                                                : '${p.contactName}: $currency $formattedAmount (owes ${bill.payerName})'),
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: p.hasPaid ? successColor : colorScheme.onSurface,
                                          fontWeight: p.hasPaid ? FontWeight.bold : FontWeight.normal,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        // Action row
                        const SizedBox(height: AppLayout.spaceS),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Semantics(
                              button: true,
                              label: 'Share bill details on WhatsApp',
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                child: IconButton(
                                  icon: const Icon(Icons.share_outlined, size: 20),
                                  tooltip: 'Share on WhatsApp',
                                  onPressed: () => SplitShareService.shareToWhatsAppOrSystem(
                                    bill,
                                    defaultPaymentInfo: context.read<SettingsProvider>().defaultPaymentInfo,
                                    currencySymbol: currency,
                                  ),
                                ),
                              ),
                            ),
                            Semantics(
                              button: true,
                              label: 'Copy bill breakdown to clipboard',
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                child: IconButton(
                                  icon: const Icon(Icons.copy_all_rounded, size: 20),
                                  tooltip: 'Copy Breakdown',
                                  onPressed: () {
                                    final summary = SplitShareService.formatBillSummary(
                                      bill,
                                      defaultPaymentInfo: context.read<SettingsProvider>().defaultPaymentInfo,
                                      currencySymbol: currency,
                                    );
                                    SplitShareService.copyToClipboard(summary);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Bill breakdown copied to clipboard.')),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
    ),
  );
}

  void _showContactBillsHistorySheet(
    BuildContext context,
    String contactName,
    SplitBillProvider splitProvider,
    double netBalance,
    String currency,
  ) {
    AppBottomSheet.show<void>(
      context: context,
      title: '$contactName • Shared Bills',
      child: Consumer<SplitBillProvider>(
        builder: (context, splitProvider, _) {
          final theme = Theme.of(context);
          final colorScheme = theme.colorScheme;
          final semantic = theme.extension<AppSemanticColors>();
          final successColor = semantic?.success ?? colorScheme.primary;
          final debtColor = colorScheme.error;

          final contactBills = splitProvider.bills.where((b) {
            if (b.isPayerUser) {
              return b.participants.any(
                (p) => p.contactName.trim().toLowerCase() == contactName.trim().toLowerCase(),
              );
            } else {
              return b.payerName.trim().toLowerCase() == contactName.trim().toLowerCase();
            }
          }).toList();

          double currentNetBalance = 0.0;
          for (final entry in splitProvider.contactNetBalances.entries) {
            if (entry.key.trim().toLowerCase() == contactName.trim().toLowerCase()) {
              currentNetBalance = entry.value;
              break;
            }
          }

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              AppCard.tonal(
                color: currentNetBalance > 0
                    ? successColor.withValues(alpha: 0.15)
                    : (currentNetBalance < 0
                        ? debtColor.withValues(alpha: 0.15)
                        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.3)),
                borderColor: currentNetBalance > 0
                    ? successColor.withValues(alpha: 0.3)
                    : (currentNetBalance < 0
                        ? debtColor.withValues(alpha: 0.3)
                        : colorScheme.outline.withValues(alpha: 0.2)),
                padding: const EdgeInsets.all(AppLayout.spaceM),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentNetBalance > 0
                                ? 'Owes you in total'
                                : (currentNetBalance < 0 ? 'You owe in total' : 'All debts settled'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currentNetBalance == 0
                                ? '$currency 0'
                                : (currentNetBalance > 0
                                    ? '+$currency ${currentNetBalance.toStringAsFixed(2).replaceAll('.00', '')}'
                                    : '-$currency ${currentNetBalance.abs().toStringAsFixed(2).replaceAll('.00', '')}'),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: currentNetBalance > 0
                                  ? successColor
                                  : (currentNetBalance < 0 ? debtColor : colorScheme.onSurface),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: AppLayout.spaceXS,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (currentNetBalance != 0)
                          FilledButton.tonal(
                            onPressed: () {
                              SettleUpSheet.show(
                                context,
                                contactName: contactName,
                                netAmount: currentNetBalance,
                              );
                            },
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Settle All'),
                          ),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            AppRouter.push(context, SplitBillEditorScreen(
                                  initialTitle: 'Bill with $contactName',
                                ));
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('New Split'),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppLayout.spaceM),
              Text(
                'Bill History (${contactBills.length})',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppLayout.spaceS),
              if (contactBills.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No split bills recorded with $contactName yet.',
                      style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: contactBills.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppLayout.spaceXS),
                    itemBuilder: (context, idx) {
                      final b = contactBills[idx];
                      final isYouPayer = b.isPayerUser;
                      final SplitParticipantModel? targetParticipant;
                      final double shareAmt;
                      final bool isPaid;
                      final DateTime? paidAt;
                      final String directionLabel;

                      if (isYouPayer) {
                        targetParticipant = b.participants.where(
                          (p) => p.contactName.trim().toLowerCase() == contactName.trim().toLowerCase(),
                        ).firstOrNull;
                        shareAmt = targetParticipant?.shareAmount ?? 0.0;
                        isPaid = targetParticipant?.hasPaid ?? false;
                        paidAt = targetParticipant?.paidAt;
                        directionLabel = isPaid ? 'Paid you' : 'Owes you';
                      } else {
                        targetParticipant = b.userParticipant;
                        shareAmt = b.userShare;
                        isPaid = b.isUserSharePaid;
                        paidAt = targetParticipant?.paidAt;
                        directionLabel = isPaid ? 'You paid' : 'You owe';
                      }

                      String subtitle = '${DateFormat('MMM d, yyyy').format(b.date)} • Paid by ${b.payerName}';
                      if (isPaid && paidAt != null) {
                        subtitle += ' • Settled ${DateFormat('MMM d').format(paidAt)}';
                      }

                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppLayout.radiusM)),
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: isPaid
                              ? successColor.withValues(alpha: 0.15)
                              : colorScheme.surfaceContainerHighest,
                          child: Icon(
                            isPaid ? Icons.check_rounded : Icons.receipt_long_rounded,
                            size: 16,
                            color: isPaid ? successColor : colorScheme.onSurfaceVariant,
                          ),
                        ),
                        title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          subtitle,
                          style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$currency ${shareAmt.toStringAsFixed(2).replaceAll('.00', '')}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                    color: isPaid ? successColor : colorScheme.onSurface,
                                  ),
                                ),
                                Text(
                                  directionLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: isPaid ? successColor : (isYouPayer ? colorScheme.tertiary : debtColor),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: AppLayout.spaceS),
                            if (!isPaid)
                              ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                child: FilledButton.tonal(
                                  onPressed: () {
                                    if (isYouPayer) {
                                      SettleUpSheet.show(
                                        context,
                                        contactName: contactName,
                                        netAmount: shareAmt,
                                        specificBill: b,
                                        specificParticipant: targetParticipant,
                                      );
                                    } else {
                                      SettleUpSheet.show(
                                        context,
                                        contactName: b.payerName,
                                        netAmount: -shareAmt,
                                        specificBill: b,
                                        specificParticipant: targetParticipant,
                                      );
                                    }
                                  },
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: const Text('Settle', style: TextStyle(fontSize: 12)),
                                ),
                              )
                            else
                              ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                child: IconButton(
                                  icon: const Icon(Icons.undo_rounded, size: 18),
                                  tooltip: 'Reopen bill',
                                  onPressed: () async {
                                    if (targetParticipant != null) {
                                      await _unsettleParticipant(context, splitProvider, targetParticipant, b);
                                    } else if (!isYouPayer) {
                                      final removedTx = await splitProvider.toggleUserShareForBill(b.id, false);
                                      if (removedTx != null) {
                                        await TransactionRepository.instance.deleteTransaction(removedTx);
                                      }
                                      FinancialManagerScreen.refreshNotifier.value++;
                                      if (context.mounted) {
                                        try {
                                          await Provider.of<FinancialManagerProvider>(context, listen: false).loadTransactions();
                                        } catch (_) {}
                                      }
                                    }
                                  },
                                ),
                              ),
                          ],
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          AppRouter.push(context, SplitBillEditorScreen(existingBill: b));
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppLayout.spaceS),
              ],
            ),
          );
        },
      ),
    );
  }
}
