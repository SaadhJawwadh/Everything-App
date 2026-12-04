import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_router.dart';
import '../../core/services/app_haptics.dart';
import '../../core/theme/app_layout.dart';
import '../../core/ui/app_card.dart';
import '../../core/ui/app_dialog.dart';
import '../../core/ui/module_lock_gate.dart';
import '../../data/note_model.dart';
import '../../data/period_log_model.dart';
import '../../data/recurring_rule_model.dart';
import '../../data/repositories/recurring_rule_repository.dart';
import '../../data/transaction_category.dart';
import '../../data/transaction_model.dart';
import '../../features/finances/data/models/savings_goal_model.dart';
import '../../features/finances/data/models/split_bill_model.dart';
import '../../features/finances/presentation/screens/split_bill_editor_screen.dart';
import '../../features/finances/presentation/screens/transaction_editor_screen.dart';
import '../../features/finances/providers/financial_manager_provider.dart';
import '../../features/finances/providers/savings_goal_provider.dart';
import '../../features/finances/providers/split_bill_provider.dart';
import '../../features/health/presentation/screens/period_tracker_screen.dart';
import '../../features/health/providers/period_tracker_provider.dart';
import '../../features/notes/presentation/screens/note_editor_screen.dart';
import '../../features/notes/providers/note_provider.dart';
import '../../features/settings/data/settings_search_index.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/settings/providers/settings_provider.dart';
import '../../utils/app_globals.dart';

enum CommandPaletteCategory {
  settings,
  note,
  folder,
  transaction,
  splitBill,
  savingsGoal,
  recurringRule,
  periodLog,
  unlockModule,
}

class CommandPaletteEntry {
  final CommandPaletteCategory category;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onExecute;

  const CommandPaletteEntry({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onExecute,
  });
}

/// Unified Ctrl/Cmd + K Global Command Palette spanning all modules, folders, rules, and settings.
class GlobalCommandPalette extends StatefulWidget {
  const GlobalCommandPalette({super.key});

  static Future<void> show(BuildContext context) {
    AppHaptics.selectionClick();
    return AppDialog.show<void>(
      context: context,
      builder: (_) => const GlobalCommandPalette(),
    );
  }

  /// Pure deterministic matcher used by both the modal UI and unit tests.
  static List<CommandPaletteEntry> buildEntries({
    required String query,
    required List<SettingsIndexItem> settingsResults,
    required List<Note> notes,
    required List<String> folders,
    required List<TransactionModel> transactions,
    required List<SplitBillModel> splitBills,
    required List<SavingsGoalModel> savingsGoals,
    required List<RecurringRule> recurringRules,
    required List<PeriodLog> periodLogs,
    required bool financesLocked,
    required bool healthLocked,
    required bool showFinances,
    required bool showHealth,
    required String currencySymbol,
    required bool isDiscreetHealth,
    required void Function(SettingsIndexItem) onOpenSetting,
    required void Function(Note) onOpenNote,
    required void Function(String folder) onOpenFolder,
    required void Function(TransactionModel) onOpenTransaction,
    required void Function(SplitBillModel) onOpenSplitBill,
    required VoidCallback onOpenSavingsGoals,
    required VoidCallback onOpenRecurringRules,
    required void Function(PeriodLog) onOpenPeriodLog,
    required VoidCallback onUnlockFinances,
    required VoidCallback onUnlockHealth,
  }) {
    final q = query.trim().toLowerCase();
    final entries = <CommandPaletteEntry>[];

    bool matches(String a, [String b = '']) =>
        q.isEmpty || a.toLowerCase().contains(q) || b.toLowerCase().contains(q);

    for (final f in folders.where((f) => matches(f, 'folder'))) {
      entries.add(CommandPaletteEntry(
        category: CommandPaletteCategory.folder,
        title: 'Folder: $f',
        subtitle: 'Switch Notes filter to $f',
        icon: Icons.folder_outlined,
        onExecute: () => onOpenFolder(f),
      ));
    }

    for (final n in notes.where((n) => matches(n.title, n.searchText ?? n.previewText ?? '')).take(6)) {
      entries.add(CommandPaletteEntry(
        category: CommandPaletteCategory.note,
        title: n.title.isEmpty ? 'Untitled Note' : n.title,
        subtitle: n.isLocked ? 'Locked Note' : '${n.category} · Note',
        icon: n.isLocked ? Icons.lock_outline_rounded : Icons.description_outlined,
        onExecute: () => onOpenNote(n),
      ));
    }

    if (showFinances) {
      if (financesLocked) {
        if (q.isEmpty || 'finances budget split goal transaction'.contains(q) || transactions.isEmpty) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.unlockModule,
            title: 'Unlock Finances Module',
            subtitle: 'Finances results are hidden until authenticated',
            icon: Icons.lock_open_rounded,
            onExecute: onUnlockFinances,
          ));
        }
      } else {
        for (final g in savingsGoals.where((g) => matches(g.title, 'savings goal')).take(4)) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.savingsGoal,
            title: 'Goal: ${g.title}',
            subtitle: '$currencySymbol ${g.currentAmount.toStringAsFixed(0)} / ${g.targetAmount.toStringAsFixed(0)}',
            icon: Icons.savings_outlined,
            onExecute: onOpenSavingsGoals,
          ));
        }
        for (final r in recurringRules.where((r) => matches(r.description, r.category)).take(4)) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.recurringRule,
            title: 'Recurring: ${r.description}',
            subtitle: '${r.frequency.name} · $currencySymbol ${r.amount.toStringAsFixed(0)}',
            icon: Icons.repeat_rounded,
            onExecute: onOpenRecurringRules,
          ));
        }
        for (final b in splitBills.where((b) => matches(b.title, b.payerName)).take(4)) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.splitBill,
            title: 'Split: ${b.title}',
            subtitle: '$currencySymbol ${b.totalAmount.toStringAsFixed(2)} · Paid by ${b.payerName}',
            icon: Icons.call_split_rounded,
            onExecute: () => onOpenSplitBill(b),
          ));
        }
        for (final t in transactions
            .where((t) => matches(t.description, '${t.category} ${t.amount.toStringAsFixed(2)}'))
            .take(5)) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.transaction,
            title: t.description,
            subtitle:
                '${t.isExpense ? '-' : '+'}$currencySymbol ${t.amount.toStringAsFixed(2)} · ${t.category}',
            icon: TransactionCategory.iconFor(t.category),
            onExecute: () => onOpenTransaction(t),
          ));
        }
      }
    }

    if (showHealth) {
      if (healthLocked) {
        if (q.isEmpty || 'health period cycle wellness'.contains(q)) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.unlockModule,
            title: 'Unlock Health Tracker',
            subtitle: 'Health logs are hidden until authenticated',
            icon: Icons.lock_open_rounded,
            onExecute: onUnlockHealth,
          ));
        }
      } else {
        for (final p in periodLogs
            .where((p) => matches('${p.intensity} ${p.notes} ${p.symptoms.join(' ')}', 'period cycle'))
            .take(4)) {
          entries.add(CommandPaletteEntry(
            category: CommandPaletteCategory.periodLog,
            title: isDiscreetHealth ? 'Wellness Cycle Entry' : 'Period: ${p.intensity}',
            subtitle: 'Started ${DateFormat.yMMMd().format(p.startDate)}',
            icon: Icons.water_drop_outlined,
            onExecute: () => onOpenPeriodLog(p),
          ));
        }
      }
    }

    for (final s in settingsResults.take(6)) {
      entries.add(CommandPaletteEntry(
        category: CommandPaletteCategory.settings,
        title: s.title,
        subtitle: '${s.section} · ${s.subtitle}',
        icon: s.icon,
        onExecute: () => onOpenSetting(s),
      ));
    }

    return entries;
  }

  @override
  State<GlobalCommandPalette> createState() => _GlobalCommandPaletteState();
}

class _GlobalCommandPaletteState extends State<GlobalCommandPalette> {
  final TextEditingController _controller = TextEditingController();
  List<RecurringRule> _recurringRules = const [];

  @override
  void initState() {
    super.initState();
    RecurringRuleRepository.instance.readAllRules().then((rules) {
      if (mounted) {
        setState(() => _recurringRules = rules);
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = context.watch<SettingsProvider>();
    final noteProvider = context.watch<NoteProvider>();
    final finProvider = Provider.of<FinancialManagerProvider?>(context);
    final splitProvider = Provider.of<SplitBillProvider?>(context);
    final goalProvider = Provider.of<SavingsGoalProvider?>(context);
    final healthProvider = Provider.of<PeriodTrackerProvider?>(context);

    final query = _controller.text.trim();
    final settingsResults = query.isEmpty
        ? const <SettingsIndexItem>[]
        : SettingsSearchIndex.items.where((i) => i.matches(query)).toList();

    final entries = GlobalCommandPalette.buildEntries(
      query: query,
      settingsResults: settingsResults,
      notes: noteProvider.notes,
      folders: noteProvider.folders,
      transactions: finProvider?.transactions ?? const [],
      splitBills: splitProvider?.bills ?? const [],
      savingsGoals: goalProvider?.goals ?? const [],
      recurringRules: _recurringRules,
      periodLogs: healthProvider?.logs ?? const [],
      financesLocked: ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances'),
      healthLocked: ModuleLockGate.isModuleCurrentlyLocked(settings, 'health'),
      showFinances: settings.showFinancialManager,
      showHealth: settings.isPeriodTrackerEnabled,
      currencySymbol: settings.currencySymbol,
      isDiscreetHealth: settings.isDiscreetHealthMode,
      onOpenSetting: (s) {
        Navigator.of(context).pop();
        AppRouter.push(context, SettingsScreen(initialQuery: s.title));
      },
      onOpenNote: (n) {
        Navigator.of(context).pop();
        AppRouter.push(context, NoteEditorScreen(note: n));
      },
      onOpenFolder: (f) {
        Navigator.of(context).pop();
        noteProvider.setFolder(f);
        appTabNavigationRequest.value = 'notes';
      },
      onOpenTransaction: (t) {
        Navigator.of(context).pop();
        AppRouter.push(context, TransactionEditorScreen(transaction: t));
      },
      onOpenSplitBill: (b) {
        Navigator.of(context).pop();
        AppRouter.push(context, SplitBillEditorScreen(existingBill: b));
      },
      onOpenSavingsGoals: () {
        Navigator.of(context).pop();
        appTabNavigationRequest.value = 'finances';
      },
      onOpenRecurringRules: () {
        Navigator.of(context).pop();
        appTabNavigationRequest.value = 'finances';
      },
      onOpenPeriodLog: (p) {
        Navigator.of(context).pop();
        PeriodTrackerScreen.focusDayNotifier.value = p.startDate;
        appTabNavigationRequest.value = 'health';
      },
      onUnlockFinances: () async {
        final ok = await ModuleLockGate.ensureUnlocked(
          context,
          settings,
          moduleKey: 'finances',
          moduleTitle: 'Finances',
        );
        if (ok && mounted) setState(() {});
      },
      onUnlockHealth: () async {
        final ok = await ModuleLockGate.ensureUnlocked(
          context,
          settings,
          moduleKey: 'health',
          moduleTitle: 'Health',
        );
        if (ok && mounted) setState(() {});
      },
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(AppLayout.spaceL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Jump to notes, folders, transactions, goals, settings...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _controller.clear()),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppLayout.spaceM),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          'No matching commands or records',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: entries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (ctx, i) {
                          final item = entries[i];
                          return AppCard(
                            padding: EdgeInsets.zero,
                            backgroundColor: colorScheme.surfaceContainerLow,
                            child: ListTile(
                              leading: Icon(item.icon, color: colorScheme.primary),
                              title: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                item.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              onTap: item.onExecute,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
