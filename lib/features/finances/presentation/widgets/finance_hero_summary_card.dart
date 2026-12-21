import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../widgets/skeleton_card.dart';
import '../../../../data/transaction_model.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../settings/providers/settings_provider.dart';
import 'account_transfer_sheet.dart';

/// Focused, high-signal operational hero summary card displaying:
/// - Net Cash Flow (Income vs Expense)
/// - Range Label and Trend Indicator
/// - Dual-Account Quick Filter Badges (Daily Checking vs. Savings Vault)
/// - Direct Account Transfer Shortcut
///
/// Predictive forecasting metrics (Pacing, Burn Rate gauges, and Month-End
/// projections) are consolidated cleanly on the Budgets & Analytics tab.
class FinanceHeroSummaryCard extends StatefulWidget {
  final bool isLoading;
  final double totalIncome;
  final double totalExpense;
  final double? allTimeIncome;
  final double? allTimeExpense;
  final double dailyCashFlow;
  final double savingsVaultCashFlow;
  final double? dailyBalance;
  final double? savingsVaultBalance;
  final DateTimeRange selectedRange;
  final List<TransactionModel> transactions;
  final String currency;
  final String selectedAccount;
  final ValueChanged<String> onAccountSelected;
  final int? heroCardMode;
  final PageController? heroPageController;
  final ValueChanged<int>? onModeChanged;
  final VoidCallback? onPauseAutoCycle;

  const FinanceHeroSummaryCard({
    super.key,
    required this.isLoading,
    required this.totalIncome,
    required this.totalExpense,
    this.allTimeIncome,
    this.allTimeExpense,
    required this.dailyCashFlow,
    required this.savingsVaultCashFlow,
    this.dailyBalance,
    this.savingsVaultBalance,
    required this.selectedRange,
    required this.transactions,
    required this.currency,
    required this.selectedAccount,
    required this.onAccountSelected,
    this.heroCardMode,
    this.heroPageController,
    this.onModeChanged,
    this.onPauseAutoCycle,
  });

  @override
  State<FinanceHeroSummaryCard> createState() => _FinanceHeroSummaryCardState();
}

class _FinanceHeroSummaryCardState extends State<FinanceHeroSummaryCard> {
  bool _showRunningBalance = false;

  Widget _miniStat(
    BuildContext context,
    TextTheme tt,
    IconData icon,
    String label,
    double amount,
    String currency,
    Color labelColor,
    Color accentColor,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: accentColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: tt.labelSmall?.copyWith(color: labelColor),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          AppFormatters.formatSmartAmount(context, amount, currency: currency),
          style: tt.titleSmall?.copyWith(
            color: accentColor,
            fontWeight: FontWeight.bold,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final reduceMotion = AppLayout.shouldReduceMotion(context);

    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : AppLayout.animFast,
      switchInCurve: AppLayout.curveStrongEaseOut,
      switchOutCurve: AppLayout.curveEmphasizedAccelerate,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: widget.isLoading
          ? const SkeletonCard.heroMetric(
              key: ValueKey('hero_loading'),
              height: 176,
            )
          : KeyedSubtree(
              key: const ValueKey('hero_loaded'),
              child: _buildLoadedCard(context, cs, tt, l10n),
            ),
    );
  }

  Widget _buildLoadedCard(
    BuildContext context,
    ColorScheme cs,
    TextTheme tt,
    AppLocalizations? l10n,
  ) {

    final hasRunningBalances = widget.dailyBalance != null && widget.savingsVaultBalance != null;
    final effectiveRunning = _showRunningBalance && hasRunningBalances;
    final totalIncome = effectiveRunning ? (widget.allTimeIncome ?? widget.totalIncome) : widget.totalIncome;
    final totalExpense = effectiveRunning ? (widget.allTimeExpense ?? widget.totalExpense) : widget.totalExpense;
    final selectedRange = widget.selectedRange;
    final currency = widget.currency;
    final selectedAccount = widget.selectedAccount;
    final onAccountSelected = widget.onAccountSelected;
    final displayDaily = effectiveRunning ? widget.dailyBalance! : widget.dailyCashFlow;
    final displaySavings = effectiveRunning ? widget.savingsVaultBalance! : widget.savingsVaultCashFlow;

    final net = effectiveRunning ? (displayDaily + displaySavings) : (totalIncome - totalExpense);
    final isPositive = net >= 0;
    final onColor = isPositive ? cs.onTertiaryContainer : cs.onErrorContainer;
    final semantic = Theme.of(context).extension<AppSemanticColors>();
    final incomeColor = Color.lerp(semantic?.success ?? onColor, onColor, 0.25) ?? onColor;
    final expenseColor = Color.lerp(cs.error, onColor, 0.25) ?? onColor;
    final rangeLabel = effectiveRunning
        ? 'All-Time Running Balance'
        : (selectedRange.duration.inDays == 0
            ? AppFormatters.formatDate(context, selectedRange.start)
            : '${AppFormatters.formatShortDate(context, selectedRange.start)} – ${AppFormatters.formatShortDate(context, selectedRange.end)}');

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = Color.alphaBlend(
      isPositive
          ? cs.tertiaryContainer.withValues(alpha: isDark ? 0.22 : 0.55)
          : cs.errorContainer.withValues(alpha: isDark ? 0.22 : 0.52),
      cs.surface,
    );
    final subtleOnColor = Color.alphaBlend(onColor.withValues(alpha: 0.86), cardBg);
    final settings = Provider.of<SettingsProvider>(context, listen: false);

    return AppCard(
      backgroundColor: cardBg,
      borderRadius: AppLayout.radiusXL,
      border: BorderSide(
        color: isPositive
            ? cs.tertiary.withValues(alpha: isDark ? 0.35 : 0.45)
            : cs.error.withValues(alpha: isDark ? 0.35 : 0.45),
        width: 1.2,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar: Range Label + Running Balance Toggle + Trend Icon
          Row(
            children: [
              Expanded(
                child: Text(
                  rangeLabel,
                  style: tt.labelMedium?.copyWith(color: onColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (hasRunningBalances) ...[
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: effectiveRunning
                      ? 'Showing all-time running balance. Tap to switch to period cash flow'
                      : 'Showing period cash flow. Tap to switch to all-time running balance',
                  child: InkWell(
                    onTap: () {
                      AppHaptics.selectionClick();
                      setState(() => _showRunningBalance = !_showRunningBalance);
                    },
                    borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      child: Center(
                        widthFactor: 1.0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: onColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                effectiveRunning ? 'Running' : 'Period',
                                style: tt.labelSmall?.copyWith(color: onColor, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.swap_horiz_rounded, size: 13, color: onColor),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Icon(
                isPositive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                size: 20,
                color: onColor,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Primary Metric: Net Cash Flow
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  '${isPositive ? '+' : '-'}${AppFormatters.formatSmartAmount(context, net.abs(), currency: currency)}',
                  style: tt.headlineMedium?.copyWith(
                    fontFamily: AppTheme.fontGoogleSansFlex,
                    fontFamilyFallback: AppTheme.fontFallbacks,
                    color: onColor,
                    fontWeight: FontWeight.bold,
                    fontVariations: AppTheme.buildFontVariations(
                      size: tt.headlineMedium?.fontSize ?? 28.0,
                      brightness: Theme.of(context).brightness,
                      weight: 700.0,
                      grade: 30.0,
                    ),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                effectiveRunning
                    ? 'Total account balance'
                    : (isPositive ? 'Net cash flow' : 'Net deficit'),
                style: tt.labelSmall?.copyWith(color: subtleOnColor),
              ),
            ],
          ),

          const SizedBox(height: 14.0),

          // Income / Expense breakdown Row
          Row(
            children: [
              Expanded(
                child: _miniStat(
                  context,
                  tt,
                  Icons.south_west,
                  l10n?.income ?? 'Income',
                  totalIncome,
                  currency,
                  onColor,
                  isPositive ? incomeColor : onColor,
                ),
              ),
              const SizedBox(width: 8.0),
              Expanded(
                child: _miniStat(
                  context,
                  tt,
                  Icons.arrow_outward,
                  l10n?.expense ?? 'Expense',
                  totalExpense,
                  currency,
                  onColor,
                  isPositive ? onColor : expenseColor,
                ),
              ),
            ],
          ),

          if (settings.enableSavingsVault) ...[
            const SizedBox(height: 12.0),

            // Dual Account Quick-Filter Badges (Daily Operating vs. Savings Vault)
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Filter by ${settings.account1Name}',
                    selected: selectedAccount == AccountType.daily,
                    child: InkWell(
                      onTap: () {
                        final newAccount = selectedAccount == AccountType.daily ? 'all' : AccountType.daily;
                        onAccountSelected(newAccount);
                      },
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: selectedAccount == AccountType.daily ? onColor.withValues(alpha: 0.18) : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppLayout.radiusM),
                          border: Border.all(color: onColor.withValues(alpha: selectedAccount == AccountType.daily ? 0.4 : 0.15)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.credit_card_outlined, size: 12, color: subtleOnColor),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    settings.account1Name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    semanticsLabel: l10n?.dailyBalanceLabel ?? settings.account1Name,
                                    style: tt.labelSmall?.copyWith(
                                      color: subtleOnColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                AppFormatters.formatSmartAmount(context, displayDaily, currency: currency),
                                style: tt.labelMedium?.copyWith(
                                  fontFamily: AppTheme.fontGoogleSansFlex,
                                  fontFamilyFallback: AppTheme.fontFallbacks,
                                  color: onColor,
                                  fontWeight: selectedAccount == AccountType.daily ? FontWeight.bold : FontWeight.w600,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  fontVariations: AppTheme.buildFontVariations(
                                    size: tt.labelMedium?.fontSize ?? 12.0,
                                    brightness: Theme.of(context).brightness,
                                    weight: selectedAccount == AccountType.daily ? 700.0 : 600.0,
                                    grade: selectedAccount == AccountType.daily ? 30.0 : null,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Tooltip(
                  message: 'Transfer between accounts',
                  child: Semantics(
                    button: true,
                    label: 'Transfer funds between ${settings.account1Name} and ${settings.account2Name}',
                    child: InkWell(
                      onTap: () {
                        AppHaptics.selectionClick();
                        AccountTransferSheet.show(context);
                      },
                      borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: onColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                          border: Border.all(color: onColor.withValues(alpha: 0.25)),
                        ),
                        child: Icon(
                          Icons.swap_horiz_rounded,
                          size: 18,
                          color: onColor,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Filter by ${settings.account2Name}',
                    selected: selectedAccount == AccountType.savings,
                    child: InkWell(
                      onTap: () {
                        final newAccount = selectedAccount == AccountType.savings ? 'all' : AccountType.savings;
                        onAccountSelected(newAccount);
                      },
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: selectedAccount == AccountType.savings ? onColor.withValues(alpha: 0.18) : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppLayout.radiusM),
                          border: Border.all(color: onColor.withValues(alpha: selectedAccount == AccountType.savings ? 0.4 : 0.15)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.account_balance_outlined, size: 12, color: subtleOnColor),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    settings.account2Name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    semanticsLabel: l10n?.savingsBalanceLabel ?? settings.account2Name,
                                    style: tt.labelSmall?.copyWith(
                                      color: subtleOnColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                AppFormatters.formatSmartAmount(context, displaySavings, currency: currency),
                                style: tt.labelMedium?.copyWith(
                                  fontFamily: AppTheme.fontGoogleSansFlex,
                                  fontFamilyFallback: AppTheme.fontFallbacks,
                                  color: onColor,
                                  fontWeight: selectedAccount == AccountType.savings ? FontWeight.bold : FontWeight.w600,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  fontVariations: AppTheme.buildFontVariations(
                                    size: tt.labelMedium?.fontSize ?? 12.0,
                                    brightness: Theme.of(context).brightness,
                                    weight: selectedAccount == AccountType.savings ? 700.0 : 600.0,
                                    grade: selectedAccount == AccountType.savings ? 30.0 : null,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
