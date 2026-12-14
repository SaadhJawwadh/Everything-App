import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_card.dart';
import '../../core/ui/app_chip.dart';
import '../../core/ui/module_lock_gate.dart';
import '../../data/note_model.dart';
import '../../data/period_log_model.dart';
import '../../data/transaction_category.dart';
import '../../data/transaction_model.dart';
import '../../features/finances/presentation/screens/transaction_editor_screen.dart';
import '../../features/finances/providers/financial_manager_provider.dart';
import '../../features/health/presentation/screens/period_tracker_screen.dart';
import '../../features/notes/presentation/screens/note_editor_screen.dart';
import '../../features/notes/providers/note_provider.dart';
import '../../features/settings/providers/settings_provider.dart';
import '../../utils/app_globals.dart';
import 'universal_search_overlay.dart';

/// Modular search tile & helper widgets extracted from [UniversalSearchOverlay].

class SearchScopeChip extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const SearchScopeChip({
    super.key,
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final displayText = count > 0 ? '$label ($count)' : label;
    return AppChip(
      label: displayText,
      isSelected: isSelected,
      onTap: onTap,
    );
  }
}

class SearchSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const SearchSectionHeader({
    super.key,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

class SearchSettingsCard extends StatelessWidget {
  final SettingsSearchResult result;
  final String query;
  final AppCardGroupPosition groupPosition;

  const SearchSettingsCard({
    super.key,
    required this.result,
    required this.query,
    required this.groupPosition,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
          fontFamily: AppTheme.fontGoogleSansFlex,
          fontFamilyFallback: AppTheme.fontFallbacks,
          fontWeight: FontWeight.w600,
        ) ??
        const TextStyle(fontWeight: FontWeight.w600, fontSize: 14);
    final subtitleStyle = theme.textTheme.bodyMedium?.copyWith(
          fontSize: 13.0,
          color: theme.colorScheme.onSurfaceVariant,
        ) ??
        TextStyle(fontSize: 13.0, color: theme.colorScheme.onSurfaceVariant);

    final colorScheme = theme.colorScheme;
    final tileRadius = AppCard.resolveGroupedBorderRadius(groupPosition);

    return AppCard(
      groupPosition: groupPosition,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.zero,
      backgroundColor: colorScheme.surfaceContainer,
      border: BorderSide(
        color: colorScheme.outlineVariant.withValues(alpha: 0.25),
        width: 1.0,
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: tileRadius),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(result.icon, color: primaryColor, size: 18),
        ),
        title: HighlightedText(
          text: result.title,
          query: query,
          style: titleStyle,
          highlightStyle: titleStyle.copyWith(color: primaryColor),
        ),
        subtitle: HighlightedText(
          text: '${result.section} · ${result.subtitle}',
          query: query,
          style: subtitleStyle,
          highlightStyle: subtitleStyle.copyWith(
            fontWeight: FontWeight.w600,
            color: primaryColor,
          ),
          maxLines: 2,
        ),
        trailing: result.trailingWidget ??
            Icon(Icons.chevron_right_rounded,
                size: 20, color: colorScheme.onSurfaceVariant),
        onTap: result.onTap,
      ),
    );
  }
}

class SearchTransactionCard extends StatelessWidget {
  final TransactionModel transaction;
  final String query;
  final AppCardGroupPosition groupPosition;
  final VoidCallback onReturned;

  const SearchTransactionCard({
    super.key,
    required this.transaction,
    required this.query,
    required this.groupPosition,
    required this.onReturned,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final catColor = TransactionCategory.colorFor(transaction.category);
    final catIcon = TransactionCategory.iconFor(transaction.category);
    final primaryColor = theme.colorScheme.primary;
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
          fontFamily: AppTheme.fontGoogleSansFlex,
          fontFamilyFallback: AppTheme.fontFallbacks,
          fontWeight: FontWeight.w600,
        ) ??
        const TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

    final tileRadius = AppCard.resolveGroupedBorderRadius(groupPosition);

    return AppCard(
      groupPosition: groupPosition,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.zero,
      backgroundColor: theme.colorScheme.surfaceContainer,
      border: BorderSide(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
        width: 1.0,
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: tileRadius),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: catColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(catIcon, color: catColor, size: 18),
        ),
        title: HighlightedText(
          text: transaction.description,
          query: query,
          style: titleStyle,
          highlightStyle: titleStyle.copyWith(color: primaryColor),
          maxLines: 2,
        ),
        subtitle: Text(
          "${transaction.category} • ${DateFormat.yMMMd().format(transaction.date)}",
          style: theme.textTheme.bodyMedium?.copyWith(
            fontSize: 13.0,
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        trailing: Text(
          "${transaction.isExpense ? '-' : '+'}${context.select<SettingsProvider, String>((s) => s.currencySymbol)} ${transaction.amount.toStringAsFixed(2)}",
          style: theme.textTheme.titleSmall?.copyWith(
            fontFamily: AppTheme.fontGoogleSansFlex,
            fontFamilyFallback: AppTheme.fontFallbacks,
            color: transaction.isExpense
                ? theme.colorScheme.error
                : (theme.extension<AppSemanticColors>()?.success ?? theme.colorScheme.primary),
            fontWeight: FontWeight.bold,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        onTap: () {
          final settings = context.read<SettingsProvider>();
          if (ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances')) {
            appTabNavigationRequest.value = 'finances';
            return;
          }
          AppRouter.push(context, TransactionEditorScreen(transaction: transaction)).then((_) {
            if (!context.mounted) return;
            onReturned();
            context.read<FinancialManagerProvider?>()?.loadTransactions();
          });
        },
      ),
    );
  }
}

class SearchPeriodLogCard extends StatelessWidget {
  final PeriodLog log;
  final String query;
  final AppCardGroupPosition groupPosition;

  const SearchPeriodLogCard({
    super.key,
    required this.log,
    required this.query,
    required this.groupPosition,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthColor = theme.colorScheme.error;
    final primaryColor = theme.colorScheme.primary;
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
          fontFamily: AppTheme.fontGoogleSansFlex,
          fontFamilyFallback: AppTheme.fontFallbacks,
          fontWeight: FontWeight.w600,
        ) ??
        const TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

    final tileRadius = AppCard.resolveGroupedBorderRadius(groupPosition);

    return AppCard(
      groupPosition: groupPosition,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.zero,
      backgroundColor: theme.colorScheme.surfaceContainer,
      border: BorderSide(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
        width: 1.0,
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: tileRadius),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: healthColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.water_drop_outlined, color: healthColor, size: 18),
        ),
        title: HighlightedText(
          text: context.select<SettingsProvider, bool>((s) => s.isDiscreetHealthMode)
              ? "Wellness Log: ${log.intensity}"
              : "Period Log: ${log.intensity}",
          query: query,
          style: titleStyle,
          highlightStyle: titleStyle.copyWith(color: primaryColor),
        ),
        subtitle: Text(
          "Started: ${DateFormat.yMMMd().format(log.startDate)}",
          style: theme.textTheme.bodyMedium?.copyWith(
            fontSize: 13.0,
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: () {
          // Focus day on Health tab directly inside HomeScreen's IndexedStack rather than pushing a duplicate screen.
          PeriodTrackerScreen.focusDayNotifier.value = log.startDate;
          appTabNavigationRequest.value = 'health';
          context.read<NoteProvider?>()?.setSearchQuery('');
        },
      ),
    );
  }
}

class SearchNoteCard extends StatelessWidget {
  final Note note;
  final String query;
  final AppCardGroupPosition groupPosition;

  const SearchNoteCard({
    super.key,
    required this.note,
    required this.query,
    required this.groupPosition,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
          fontFamily: AppTheme.fontGoogleSansFlex,
          fontFamilyFallback: AppTheme.fontFallbacks,
          fontWeight: FontWeight.w600,
        ) ??
        const TextStyle(fontWeight: FontWeight.w600, fontSize: 14);
    final subtitleStyle = theme.textTheme.bodyMedium?.copyWith(
          fontSize: 13.0,
          color: theme.colorScheme.onSurfaceVariant,
        ) ??
        TextStyle(fontSize: 13.0, color: theme.colorScheme.onSurfaceVariant);

    final tileRadius = AppCard.resolveGroupedBorderRadius(groupPosition);

    return AppCard(
      groupPosition: groupPosition,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.zero,
      backgroundColor: theme.colorScheme.surfaceContainer,
      border: BorderSide(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
        width: 1.0,
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: tileRadius),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: note.isLocked
                ? theme.colorScheme.error.withValues(alpha: 0.15)
                : primaryColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(
            note.isLocked
                ? Icons.lock_outline_rounded
                : (note.isPinned ? Icons.push_pin_rounded : Icons.note_alt_outlined),
            color: note.isLocked ? theme.colorScheme.error : primaryColor,
            size: 18,
          ),
        ),
        title: HighlightedText(
          text: note.title.isNotEmpty ? note.title : 'Untitled',
          query: query,
          style: titleStyle,
          highlightStyle: titleStyle.copyWith(color: primaryColor),
        ),
        subtitle: note.isLocked
            ? Text(
                'Locked note (tap to unlock)',
                style: subtitleStyle.copyWith(fontStyle: FontStyle.italic),
              )
            : HighlightedText(
                text: note.previewText ?? '',
                query: query,
                style: subtitleStyle,
                highlightStyle: subtitleStyle.copyWith(
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
                maxLines: 2,
              ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: () {
          AppRouter.push(context, NoteEditorScreen(note: note)).then((_) {
            if (context.mounted) {
              context.read<NoteProvider>().refreshNotes();
            }
          });
        },
      ),
    );
  }
}
