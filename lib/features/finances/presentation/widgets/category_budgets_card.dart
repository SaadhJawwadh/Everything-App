import 'package:flutter/material.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../data/transaction_category.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_snack_bar.dart';

/// Modular Material 3 Card displaying category budget progress and over-budget warnings.
class CategoryBudgetsCard extends StatelessWidget {
  final Map<String, double> categoryExpenses;
  final SettingsProvider settings;
  final String currency;
  final VoidCallback onBudgetChanged;

  const CategoryBudgetsCard({
    super.key,
    required this.categoryExpenses,
    required this.settings,
    required this.currency,
    required this.onBudgetChanged,
  });

  void _showSetBudgetDialog(BuildContext context, String category, double currentBudget) {
    final spent = categoryExpenses[category] ?? 0.0;
    final controller = TextEditingController(
      text: currentBudget > 0 ? currentBudget.toStringAsFixed(0) : '',
    );

    AppBottomSheet.show(
      context: context,
      title: 'Monthly Budget: $category',
      child: Builder(
        builder: (sheetCtx) {
          final cs = Theme.of(sheetCtx).colorScheme;
          final tt = Theme.of(sheetCtx).textTheme;
          final catColor = TransactionCategory.adaptiveColor(sheetCtx, category);
          final presets = <double>{
            if (spent > 0) (spent * 1.2).ceilToDouble(),
            if (currentBudget > 0) (currentBudget * 1.25).ceilToDouble(),
            1000,
            5000,
            10000,
          }.toList()
            ..sort();

          Future<void> saveVal(double val) async {
            await settings.setCategoryBudget(category, val);
            AppHaptics.mediumImpact();
            onBudgetChanged();
            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
            if (context.mounted) {
              AppSnackBar.showSuccess(
                context,
                message: val > 0
                    ? 'Set $category budget to $currency ${val.toStringAsFixed(0)}'
                    : 'Cleared budget for $category',
              );
            }
          }

          return SingleChildScrollView(
            padding: EdgeInsets.only(bottom: AppBottomSheet.keyboardInsetOf(sheetCtx) + AppLayout.spaceS),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: catColor.withValues(alpha: 0.16),
                      child: Icon(TransactionCategory.iconFor(category), size: 18, color: catColor),
                    ),
                    const SizedBox(width: AppLayout.spaceM),
                    Expanded(
                      child: Text(
                        spent > 0
                            ? 'Spent this month: $currency ${spent.toStringAsFixed(0)}'
                            : 'Enter a monthly spending limit for $category',
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppLayout.spaceM),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  decoration: InputDecoration(
                    prefixText: '$currency ',
                    hintText: 'Enter monthly limit (e.g. 5000)',
                    helperText: 'Enter 0 or leave empty to remove budget',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppLayout.spaceM),
                Wrap(
                  spacing: AppLayout.spaceXS,
                  runSpacing: AppLayout.spaceXS,
                  children: [
                    for (final preset in presets.take(4))
                      ActionChip(
                        label: Text('$currency ${preset.toStringAsFixed(0)}'),
                        onPressed: () {
                          AppHaptics.selectionClick();
                          controller.text = preset.toStringAsFixed(0);
                        },
                      ),
                    if (currentBudget > 0)
                      ActionChip(
                        label: const Text('Clear Limit'),
                        onPressed: () => saveVal(0.0),
                      ),
                  ],
                ),
                const SizedBox(height: AppLayout.spaceL),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppLayout.spaceM),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          final val = double.tryParse(controller.text.trim()) ?? 0.0;
                          saveVal(val);
                        },
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final budgets = settings.categoryBudgets;

    final allDisplayCategories = <String>{
      ...budgets.keys.where((k) => (budgets[k] ?? 0) > 0),
      ...categoryExpenses.keys,
    }.toList();

    if (allDisplayCategories.isEmpty) {
      allDisplayCategories.addAll(TransactionCategory.all.take(5));
    }

    final now = DateTime.now();
    final totalDays = DateTime(now.year, now.month + 1, 0).day;
    final elapsedFraction = (now.day / totalDays).clamp(0.01, 1.0);

    int severityScore(String cat) {
      final spent = categoryExpenses[cat] ?? 0.0;
      final budget = budgets[cat] ?? 0.0;
      if (budget <= 0) return 3;
      if (spent > budget) return 0; // Exceeded
      final paceRatio = spent / (budget * elapsedFraction);
      if (paceRatio > 1.15) return 1; // Warning / Fast burn
      return 2; // Healthy budgeted
    }

    allDisplayCategories.sort((a, b) {
      final sa = severityScore(a);
      final sb = severityScore(b);
      if (sa != sb) return sa.compareTo(sb);
      final ra = (budgets[a] ?? 0) > 0 ? (categoryExpenses[a] ?? 0) / budgets[a]! : -1.0;
      final rb = (budgets[b] ?? 0) > 0 ? (categoryExpenses[b] ?? 0) / budgets[b]! : -1.0;
      if (ra != rb) return rb.compareTo(ra);
      return a.compareTo(b);
    });

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_outline, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Category Budgets',
                  style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(48, 40),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Budget'),
                onPressed: () async {
                  final pickedCat = await AppBottomSheet.show<String>(
                    context: context,
                    title: 'Select Category to Budget',
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: TransactionCategory.allNames.length,
                        itemBuilder: (ctx, i) {
                          final c = TransactionCategory.allNames[i];
                          return ListTile(
                            leading: Icon(TransactionCategory.iconFor(c), color: TransactionCategory.adaptiveColor(ctx, c)),
                            title: Text(c),
                            trailing: (budgets[c] ?? 0) > 0
                                ? Text('$currency ${budgets[c]!.toStringAsFixed(0)}', style: textTheme.labelMedium)
                                : null,
                            onTap: () => Navigator.pop(ctx, c),
                          );
                        },
                      ),
                    ),
                  );
                  if (pickedCat != null && context.mounted) {
                    _showSetBudgetDialog(context, pickedCat, budgets[pickedCat] ?? 0.0);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: allDisplayCategories.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final category = allDisplayCategories[index];
              final spent = categoryExpenses[category] ?? 0.0;
              final budget = budgets[category] ?? 0.0;
              final hasBudget = budget > 0;
              final ratio = hasBudget ? (spent / budget) : 0.0;
              final progress = ratio.clamp(0.0, 1.0);
              final isOverBudget = spent > budget && hasBudget;

              final paceRatio = hasBudget ? (spent / (budget * elapsedFraction)) : 0.0;

              final Color progressColor;
              final String? paceTag;
              final Color? paceTagColor;

              final semantic = theme.extension<AppSemanticColors>();
              final successColor = semantic?.success ?? colorScheme.primary;

              if (isOverBudget) {
                progressColor = colorScheme.error;
                paceTag = 'Exceeded';
                paceTagColor = colorScheme.error;
              } else if (hasBudget) {
                if (paceRatio > 1.15) {
                  progressColor = colorScheme.error.withValues(alpha: 0.85);
                  paceTag = 'Fast Burn';
                  paceTagColor = colorScheme.error.withValues(alpha: 0.85);
                } else if (paceRatio <= 0.85) {
                  progressColor = colorScheme.tertiary;
                  paceTag = 'Safe';
                  paceTagColor = colorScheme.tertiary;
                } else {
                  progressColor = colorScheme.primary;
                  paceTag = 'On Track';
                  paceTagColor = successColor;
                }
              } else {
                progressColor = colorScheme.primary;
                paceTag = null;
                paceTagColor = null;
              }

              return InkWell(
                onTap: () => _showSetBudgetDialog(context, category, budget),
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            TransactionCategory.iconFor(category),
                            size: 16,
                            color: TransactionCategory.adaptiveColor(context, category),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    category,
                                    style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (paceTag != null) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '· $paceTag',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: paceTagColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Text(
                            hasBudget
                                ? '$currency ${spent.toStringAsFixed(0)} / ${budget.toStringAsFixed(0)}'
                                : '$currency ${spent.toStringAsFixed(0)}',
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: isOverBudget ? colorScheme.error : colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: hasBudget ? progress : 0.0,
                        minHeight: 6,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                        borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
                      ),
                      if (isOverBudget)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Exceeded by $currency ${(spent - budget).toStringAsFixed(0)}',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.error,
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
