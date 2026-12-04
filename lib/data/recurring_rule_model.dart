import 'database_constants.dart';
import 'transaction_model.dart';

enum RecurringFrequency {
  daily('daily', 'Daily', 'day'),
  weekly('weekly', 'Weekly', 'week'),
  biweekly('biweekly', 'Biweekly', '2 weeks'),
  monthly('monthly', 'Monthly', 'month'),
  quarterly('quarterly', 'Quarterly', 'quarter'),
  yearly('yearly', 'Yearly', 'year');

  final String value;
  final String label;
  final String unitName;
  const RecurringFrequency(this.value, this.label, this.unitName);

  static RecurringFrequency fromValue(String value) =>
      RecurringFrequency.values.firstWhere(
        (f) => f.value == value,
        orElse: () => RecurringFrequency.monthly,
      );
}

/// A template that materializes into a real transaction every time its
/// [nextDue] date passes (rent, subscriptions, salary, ...).
class RecurringRule {
  final String id;
  final String description;
  final double amount;
  final String category;
  final bool isExpense;
  final RecurringFrequency frequency;
  final DateTime nextDue;
  final String account;
  final int? _anchorDay;
  final DateTime? updatedAt;
  final bool isPaused;

  /// Normalized monthly cost/income for budgeting & fixed-commitments header.
  double get monthlyEquivalent {
    switch (frequency) {
      case RecurringFrequency.daily:
        return amount * 30.0;
      case RecurringFrequency.weekly:
        return amount * 4.333;
      case RecurringFrequency.biweekly:
        return amount * 2.167;
      case RecurringFrequency.monthly:
        return amount;
      case RecurringFrequency.quarterly:
        return amount / 3.0;
      case RecurringFrequency.yearly:
        return amount / 12.0;
    }
  }

  /// The original intended day-of-month for recurrence (e.g. 31),
  /// preserved across month-length clamping in shorter months.
  int get anchorDay => _anchorDay ?? nextDue.day;

  const RecurringRule({
    required this.id,
    required this.description,
    required this.amount,
    required this.category,
    required this.isExpense,
    required this.frequency,
    required this.nextDue,
    this.account = AccountType.daily,
    int? anchorDay,
    this.updatedAt,
    this.isPaused = false,
  }) : _anchorDay = anchorDay;

  RecurringRule copyWith({
    String? id,
    String? description,
    double? amount,
    String? category,
    bool? isExpense,
    RecurringFrequency? frequency,
    DateTime? nextDue,
    String? account,
    int? anchorDay,
    DateTime? updatedAt,
    bool? isPaused,
  }) =>
      RecurringRule(
        id: id ?? this.id,
        description: description ?? this.description,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        isExpense: isExpense ?? this.isExpense,
        frequency: frequency ?? this.frequency,
        nextDue: nextDue ?? this.nextDue,
        account: account ?? this.account,
        anchorDay: anchorDay ?? this.anchorDay,
        updatedAt: updatedAt ?? this.updatedAt,
        isPaused: isPaused ?? this.isPaused,
      );

  DateTime advance(DateTime from) {
    switch (frequency) {
      case RecurringFrequency.daily:
        return DateTime(from.year, from.month, from.day + 1, from.hour, from.minute);
      case RecurringFrequency.weekly:
        return DateTime(from.year, from.month, from.day + 7, from.hour, from.minute);
      case RecurringFrequency.biweekly:
        return DateTime(from.year, from.month, from.day + 14, from.hour, from.minute);
      case RecurringFrequency.monthly:
        final targetDay = anchorDay;
        final nextMonth = DateTime(from.year, from.month + 1, 1);
        final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
        return DateTime(
          nextMonth.year,
          nextMonth.month,
          targetDay > lastDay ? lastDay : targetDay,
          from.hour,
          from.minute,
        );
      case RecurringFrequency.quarterly:
        final targetDay = anchorDay;
        final nextMonth = DateTime(from.year, from.month + 3, 1);
        final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
        return DateTime(
          nextMonth.year,
          nextMonth.month,
          targetDay > lastDay ? lastDay : targetDay,
          from.hour,
          from.minute,
        );
      case RecurringFrequency.yearly:
        final targetDay = anchorDay;
        final nextYearMonth = DateTime(from.year + 1, from.month, 1);
        final lastDay = DateTime(nextYearMonth.year, nextYearMonth.month + 1, 0).day;
        return DateTime(
          nextYearMonth.year,
          nextYearMonth.month,
          targetDay > lastDay ? lastDay : targetDay,
          from.hour,
          from.minute,
        );
    }
  }

  Map<String, Object?> toJson() => {
        RecurringRuleFields.id: id,
        RecurringRuleFields.description: description,
        RecurringRuleFields.amount: amount,
        RecurringRuleFields.category: category,
        RecurringRuleFields.isExpense: isExpense ? 1 : 0,
        RecurringRuleFields.frequency: frequency.value,
        RecurringRuleFields.nextDue: nextDue.toIso8601String(),
        RecurringRuleFields.account: account,
        RecurringRuleFields.anchorDay: anchorDay,
        if (updatedAt != null) RecurringRuleFields.updatedAt: updatedAt!.toIso8601String(),
        RecurringRuleFields.isPaused: isPaused ? 1 : 0,
      };

  static RecurringRule fromJson(Map<String, Object?> json) {
    final parsedNextDue = DateTime.tryParse(
            (json[RecurringRuleFields.nextDue] as String?) ?? '') ??
        DateTime.now();
    return RecurringRule(
      id: json[RecurringRuleFields.id] as String,
      description: (json[RecurringRuleFields.description] as String?) ?? '',
      amount: (json[RecurringRuleFields.amount] as num? ?? 0).toDouble(),
      category: (json[RecurringRuleFields.category] as String?) ?? 'Other',
      isExpense: json[RecurringRuleFields.isExpense] == 1,
      frequency: RecurringFrequency.fromValue(
          (json[RecurringRuleFields.frequency] as String?) ?? 'monthly'),
      nextDue: parsedNextDue,
      account:
          (json[RecurringRuleFields.account] as String?) ?? AccountType.daily,
      anchorDay: (json[RecurringRuleFields.anchorDay] as num?)?.toInt(),
      updatedAt: json[RecurringRuleFields.updatedAt] != null
          ? DateTime.tryParse(json[RecurringRuleFields.updatedAt] as String)
          : null,
      isPaused: ((json[RecurringRuleFields.isPaused] as num?)?.toInt() ?? 0) == 1,
    );
  }
}
