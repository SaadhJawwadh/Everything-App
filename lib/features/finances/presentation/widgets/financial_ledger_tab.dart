import 'package:flutter/material.dart';
import 'package:animations/animations.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';
import '../../../../data/transaction_model.dart';
import '../../../../data/transaction_category.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../settings/providers/settings_provider.dart';
import '../../providers/financial_manager_provider.dart';
import '../screens/transaction_editor_screen.dart';

/// Structured two-sided date group header passed from [FinancialManagerScreen]
/// so the ledger renders the localized date on start and net delta on end.
class LedgerDateGroupHeader {
  final String dateLabel;
  final double netDelta;

  const LedgerDateGroupHeader({
    required this.dateLabel,
    required this.netDelta,
  });
}

/// Modular Ledger Tab widget for FinancialManagerScreen displaying transactions list and date grouping.
class FinancialLedgerTab extends StatelessWidget {
  final List<dynamic> groupedTransactions;
  final String currency;
  final VoidCallback onRefresh;
  final Function(TransactionModel) onDuplicate;
  final Function(TransactionModel) onDelete;
  final Function(TransactionModel) onUndoDelete;
  final VoidCallback onAddFirstTransaction;

  const FinancialLedgerTab({
    super.key,
    required this.groupedTransactions,
    required this.currency,
    required this.onRefresh,
    required this.onDuplicate,
    required this.onDelete,
    required this.onUndoDelete,
    required this.onAddFirstTransaction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    if (groupedTransactions.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 64,
                color: colorScheme.outlineVariant,
              ),
              const SizedBox(height: 16),
              Text(
                'No transactions found',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Add a transaction or adjust your date filter.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onAddFirstTransaction,
                icon: const Icon(Icons.add),
                label: const Text('Add Transaction'),
              ),
            ],
          ),
        ),
      );
    }

    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final settings = Provider.of<SettingsProvider?>(context);
    final semantic = theme.extension<AppSemanticColors>();
    final incomeColor = semantic?.success ?? colorScheme.primary;

    AppCardGroupPosition resolveGroupPos(int idx) {
      final hasPrevTx = idx > 0 && groupedTransactions[idx - 1] is TransactionModel;
      final hasNextTx = idx + 1 < groupedTransactions.length && groupedTransactions[idx + 1] is TransactionModel;
      if (!hasPrevTx && !hasNextTx) return AppCardGroupPosition.single;
      if (!hasPrevTx && hasNextTx) return AppCardGroupPosition.first;
      if (hasPrevTx && hasNextTx) return AppCardGroupPosition.middle;
      return AppCardGroupPosition.last;
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppLayout.bottomScrollClearance(context),
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = groupedTransactions[index];

            // Two-sided date group header
            if (item is LedgerDateGroupHeader) {
              final hasDelta = item.netDelta.abs() > 0.004;
              final isPositive = item.netDelta >= 0;
              final formattedDelta = AppFormatters.formatSmartAmount(
                context,
                item.netDelta.abs(),
                currency: currency,
              );
              return AnimationConfiguration.staggeredList(
                key: ValueKey('hdr_${item.dateLabel}'),
                position: index.clamp(0, 8),
                duration: AppLayout.animShort,
                child: SlideAnimation(
                  verticalOffset: reduceMotion ? 0.0 : 16.0,
                  curve: AppLayout.curveStrongEaseOut,
                  child: FadeInAnimation(
                    curve: AppLayout.curveStrongEaseOut,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 4, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.dateLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (hasDelta) ...[
                            const SizedBox(width: AppLayout.spaceS),
                            Text(
                              '${isPositive ? '+' : '-'}$formattedDelta',
                              style: textTheme.labelMedium?.copyWith(
                                color: isPositive ? incomeColor : colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            if (item is String) {
              return AnimationConfiguration.staggeredList(
                key: ValueKey('hdr_$item'),
                position: index.clamp(0, 8),
                duration: AppLayout.animShort,
                child: SlideAnimation(
                  verticalOffset: reduceMotion ? 0.0 : 16.0,
                  curve: AppLayout.curveStrongEaseOut,
                  child: FadeInAnimation(
                    curve: AppLayout.curveStrongEaseOut,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 4, 8),
                      child: Text(
                        item,
                        style: textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final transaction = item as TransactionModel;
            final groupPos = resolveGroupPos(index);
            final isConnectedAbove = groupPos == AppCardGroupPosition.first || groupPos == AppCardGroupPosition.middle;
            return AnimationConfiguration.staggeredList(
              key: ValueKey('tx_${transaction.id ?? index}'),
              position: index.clamp(0, 8),
              duration: AppLayout.animShort,
              child: SlideAnimation(
                verticalOffset: reduceMotion ? 0.0 : 16.0,
                curve: AppLayout.curveStrongEaseOut,
                child: FadeInAnimation(
                  curve: AppLayout.curveStrongEaseOut,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isConnectedAbove ? 2.0 : AppLayout.spaceS),
                    child: OpenContainer<bool>(
                      tappable: false,
                      transitionType: ContainerTransitionType.fadeThrough,
                      transitionDuration: reduceMotion ? Duration.zero : AppLayout.animModal,
                      openBuilder: (context, _) => TransactionEditorScreen(transaction: transaction),
                      closedElevation: 0,
                      openElevation: 0,
                      closedColor: colorScheme.surfaceContainerHigh,
                      openColor: colorScheme.surface,
                      closedShape: RoundedRectangleBorder(
                        borderRadius: AppCard.resolveGroupedBorderRadius(groupPos),
                      ),
                      onClosed: (updated) {
                        if (updated == true) onRefresh();
                      },
                      closedBuilder: (context, openContainer) {
                        final selState = context.select<FinancialManagerProvider, ({bool isSelectionMode, bool isSelected})>(
                          (p) => (
                            isSelectionMode: p.isSelectionMode,
                            isSelected: transaction.id != null && p.selectedTransactionIds.contains(transaction.id),
                          ),
                        );
                        final isSelected = selState.isSelected;
                        final isSelectionMode = selState.isSelectionMode;
                        final catColor = TransactionCategory.adaptiveColor(context, transaction.category);
                        final isDark = theme.brightness == Brightness.dark;
                        final formattedAmount = AppFormatters.formatAmountFixed(transaction.amount);
                        final formattedTime = AppFormatters.formatTime(context, transaction.date);
                        final isTransfer = transaction.isTransfer;
                        final accountLabel = transaction.account == AccountType.savings
                            ? (settings?.account2Name ?? 'Savings')
                            : (settings?.account1Name ?? 'Daily');
                        final iconColor = isTransfer ? colorScheme.onSurfaceVariant : catColor;

                        return AppCard(
                          groupPosition: groupPos,
                          padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM, vertical: AppLayout.spaceXS),
                          backgroundColor: isSelected
                              ? colorScheme.primaryContainer.withValues(alpha: isDark ? 0.35 : 0.45)
                              : null,
                          border: isSelected
                              ? BorderSide(color: colorScheme.primary, width: 1.5)
                              : null,
                          child: Semantics(
                            label:
                                '${transaction.description}, ${transaction.category}, ${transaction.isExpense ? 'Expense' : 'Income'} of $currency $formattedAmount, at $formattedTime.',
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: AnimatedSwitcher(
                                duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                                transitionBuilder: AppLayout.scaleFadeTransitionBuilder,
                                child: isSelected
                                    ? Container(
                                        key: const ValueKey('selected'),
                                        padding: const EdgeInsets.all(AppLayout.spaceS),
                                        decoration: BoxDecoration(
                                          color: colorScheme.primary,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.check_rounded,
                                          color: colorScheme.onPrimary,
                                          size: 20,
                                        ),
                                      )
                                    : isSelectionMode
                                        ? Container(
                                            key: const ValueKey('unselected'),
                                            padding: const EdgeInsets.all(AppLayout.spaceS),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: colorScheme.outline.withValues(alpha: 0.6),
                                                width: 1.5,
                                              ),
                                            ),
                                            child: const SizedBox(width: 20, height: 20),
                                          )
                                        : Container(
                                            key: const ValueKey('category_icon'),
                                            padding: const EdgeInsets.all(AppLayout.spaceS),
                                            decoration: BoxDecoration(
                                              color: iconColor.withValues(alpha: 0.15),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: iconColor.withValues(alpha: 0.3),
                                                width: 1,
                                              ),
                                            ),
                                            child: Icon(
                                              isTransfer
                                                  ? (transaction.isExpense
                                                      ? Icons.north_east_rounded
                                                      : Icons.south_west_rounded)
                                                  : TransactionCategory.iconFor(transaction.category),
                                              color: iconColor,
                                              size: 20,
                                            ),
                                          ),
                              ),
                              title: Text(
                                transaction.description,
                                style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '$accountLabel • ${isTransfer ? (transaction.isExpense ? 'Transfer Out' : 'Transfer In') : transaction.category} • $formattedTime',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              trailing: Text(
                                '${transaction.isExpense ? '-' : '+'}$currency $formattedAmount',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  color: isTransfer
                                      ? colorScheme.onSurfaceVariant
                                      : (transaction.isExpense ? colorScheme.error : incomeColor),
                                ),
                              ),
                              onTap: () {
                                final finProvider = context.read<FinancialManagerProvider>();
                                if (finProvider.isSelectionMode && transaction.id != null) {
                                  AppHaptics.selectionClick();
                                  finProvider.toggleSelection(transaction.id!);
                                } else {
                                  openContainer();
                                }
                              },
                              onLongPress: () {
                                if (transaction.id != null) {
                                  final finProvider = context.read<FinancialManagerProvider>();
                                  AppHaptics.mediumImpact();
                                  if (finProvider.isSelectionMode) {
                                    finProvider.toggleSelection(transaction.id!);
                                  } else {
                                    finProvider.startSelection(transaction.id!);
                                  }
                                }
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
          childCount: groupedTransactions.length,
        ),
      ),
    );
  }
}
