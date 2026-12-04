import '../../../data/recurring_rule_model.dart';
import '../../../data/transaction_model.dart';

enum FinanceInsightKind {
  duplicateCharge,
  categorySpike,
  undetectedSubscription,
}

class FinanceInsight {
  final FinanceInsightKind kind;
  final String title;
  final String subtitle;
  final double? amount;
  final String? category;

  const FinanceInsight({
    required this.kind,
    required this.title,
    required this.subtitle,
    this.amount,
    this.category,
  });
}

/// Pure on-device financial anomaly, spike, and subscription detector.
class FinanceAnomalyDetectorService {
  FinanceAnomalyDetectorService._();

  static String _normalizeMerchant(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'\b(card|pos|purchase|payment|debit|credit|transfer|at|to)\b'), ' ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<FinanceInsight> analyze({
    required List<TransactionModel> transactions,
    List<RecurringRule> recurringRules = const [],
    String currency = 'Rs.',
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final insights = <FinanceInsight>[];

    final activeExpenses = transactions
        .where((t) =>
            t.deletedAt == null &&
            t.isExpense &&
            !t.isTransfer &&
            t.category != '__reversal__' &&
            t.amount > 0)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    if (activeExpenses.isEmpty) return const [];

    // 1. Potential Duplicate Charges (same amount & merchant within 48 hours)
    final seenDupPairs = <String>{};
    for (int i = 0; i < activeExpenses.length; i++) {
      final a = activeExpenses[i];
      if (now.difference(a.date).inDays > 30) continue;
      final normA = _normalizeMerchant(a.description);
      if (normA.isEmpty) continue;
      for (int j = i + 1; j < activeExpenses.length; j++) {
        final b = activeExpenses[j];
        final hourDiff = a.date.difference(b.date).inHours.abs();
        if (hourDiff > 48) break;
        if ((a.amount - b.amount).abs() <= 0.01 &&
            _normalizeMerchant(b.description) == normA) {
          final key = '$normA|${a.amount.toStringAsFixed(2)}';
          if (seenDupPairs.add(key)) {
            insights.add(FinanceInsight(
              kind: FinanceInsightKind.duplicateCharge,
              title: 'Possible duplicate: ${a.description}',
              subtitle: '$currency ${a.amount.toStringAsFixed(0)} charged twice within ${hourDiff == 0 ? '<1' : hourDiff}h',
              amount: a.amount,
              category: a.category,
            ));
          }
        }
      }
    }

    // 2. Category Spending Spikes (current month > 1.5x historical monthly avg with >= 2 prior months)
    final currentMonthTotals = <String, double>{};
    final priorMonthlyTotals = <String, Map<String, double>>{};
    for (final tx in activeExpenses) {
      final ym = '${tx.date.year}-${tx.date.month}';
      if (tx.date.year == now.year && tx.date.month == now.month) {
        currentMonthTotals[tx.category] =
            (currentMonthTotals[tx.category] ?? 0.0) + tx.amount;
      } else {
        final byMonth = priorMonthlyTotals.putIfAbsent(tx.category, () => {});
        byMonth[ym] = (byMonth[ym] ?? 0.0) + tx.amount;
      }
    }

    for (final entry in currentMonthTotals.entries) {
      final prior = priorMonthlyTotals[entry.key];
      if (prior == null || prior.length < 2) continue;
      final avg = prior.values.fold<double>(0.0, (a, b) => a + b) / prior.length;
      if (avg > 0 && entry.value > avg * 1.5) {
        final pct = (((entry.value - avg) / avg) * 100).round();
        insights.add(FinanceInsight(
          kind: FinanceInsightKind.categorySpike,
          title: '${entry.key} spending up +$pct%',
          subtitle: 'This month $currency ${entry.value.toStringAsFixed(0)} vs avg $currency ${avg.toStringAsFixed(0)}',
          amount: entry.value,
          category: entry.key,
        ));
      }
    }

    // 3. Undetected Recurring Subscriptions (>= 2 consecutive months, similar amount, no active rule)
    final byMerchant = <String, List<TransactionModel>>{};
    for (final tx in activeExpenses) {
      final norm = _normalizeMerchant(tx.description);
      if (norm.length < 3) continue;
      byMerchant.putIfAbsent(norm, () => []).add(tx);
    }

    final existingRuleDescs = recurringRules
        .map((r) => _normalizeMerchant(r.description))
        .where((s) => s.isNotEmpty)
        .toSet();

    for (final entry in byMerchant.entries) {
      if (existingRuleDescs.contains(entry.key)) continue;
      final txs = entry.value;
      if (txs.length < 2) continue;
      final months = txs
          .map((t) => DateTime(t.date.year, t.date.month))
          .toSet()
          .toList()
        ..sort();
      if (months.length < 2) continue;

      final firstAmt = txs.first.amount;
      final similarAmount = txs.every((t) => (t.amount - firstAmt).abs() <= firstAmt * 0.05);
      if (!similarAmount) continue;

      bool hasConsecutive = false;
      for (int i = 1; i < months.length; i++) {
        final diffMonths = (months[i].year - months[i - 1].year) * 12 +
            (months[i].month - months[i - 1].month);
        if (diffMonths == 1) {
          hasConsecutive = true;
          break;
        }
      }
      if (hasConsecutive) {
        insights.add(FinanceInsight(
          kind: FinanceInsightKind.undetectedSubscription,
          title: 'Recurring pattern: ${txs.first.description}',
          subtitle: '$currency ${firstAmt.toStringAsFixed(0)}/mo across ${months.length} months — add rule?',
          amount: firstAmt,
          category: txs.first.category,
        ));
      }
    }

    return insights.take(8).toList();
  }
}
