import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_router.dart';
import '../../core/services/app_haptics.dart';
import '../../core/theme/app_layout.dart';
import '../../core/ui/app_card.dart';
import '../../core/ui/app_chip.dart';
import '../../core/ui/edge_fade_mask.dart';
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
import '../../l10n/app_localizations.dart';
import '../../utils/app_globals.dart';
import 'a2ui_smart_action_card.dart';
import 'universal_search_overlay.dart';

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
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 120),
      transitionBuilder: (ctx, animation, _, child) {
        return FadeTransition(
          opacity: reduceMotion
              ? animation.drive(CurveTween(curve: Curves.easeOut))
              : animation,
          child: child,
        );
      },
      pageBuilder: (ctx, _, __) => const DisplayFeatureSubScreen(
        anchorPoint: Offset.zero,
        child: GlobalCommandPalette(),
      ),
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
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _listScrollController = ScrollController();
  List<RecurringRule> _recurringRules = const [];
  int _selectedIndex = 0;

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
    _inputFocusNode.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  ({String effectiveQuery, String? slashPrefix, String a2uiQuery}) _parseSlashQuery(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('/')) {
      return (effectiveQuery: trimmed, slashPrefix: null, a2uiQuery: trimmed);
    }
    final spaceIdx = trimmed.indexOf(' ');
    final cmd = (spaceIdx == -1 ? trimmed : trimmed.substring(0, spaceIdx)).toLowerCase();
    final rest = spaceIdx == -1 ? '' : trimmed.substring(spaceIdx + 1).trim();
    switch (cmd) {
      case '/note':
        return (
          effectiveQuery: rest,
          slashPrefix: 'note',
          a2uiQuery: rest.isEmpty ? '' : 'note $rest',
        );
      case '/spend':
        return (
          effectiveQuery: rest,
          slashPrefix: 'spend',
          a2uiQuery: rest.isEmpty ? '' : 'spent $rest',
        );
      case '/split':
        return (
          effectiveQuery: rest,
          slashPrefix: 'split',
          a2uiQuery: rest.isEmpty ? '' : 'split $rest',
        );
      case '/health':
        return (
          effectiveQuery: rest,
          slashPrefix: 'health',
          a2uiQuery: rest,
        );
      case '/theme':
      case '/settings':
        return (
          effectiveQuery: rest.isEmpty ? 'theme' : rest,
          slashPrefix: 'theme',
          a2uiQuery: '',
        );
      default:
        return (
          effectiveQuery: trimmed.substring(1),
          slashPrefix: null,
          a2uiQuery: trimmed.substring(1),
        );
    }
  }

  String _sectionHeaderLabel(CommandPaletteCategory category) {
    switch (category) {
      case CommandPaletteCategory.folder:
        return 'Folders';
      case CommandPaletteCategory.note:
        return 'Notes';
      case CommandPaletteCategory.transaction:
        return 'Transactions';
      case CommandPaletteCategory.splitBill:
        return 'Split Bills';
      case CommandPaletteCategory.savingsGoal:
        return 'Savings Goals';
      case CommandPaletteCategory.recurringRule:
        return 'Recurring Rules';
      case CommandPaletteCategory.periodLog:
        return 'Health Logs';
      case CommandPaletteCategory.settings:
        return 'Settings';
      case CommandPaletteCategory.unlockModule:
        return 'Locked Modules';
    }
  }

  void _ensureSelectionVisible(int index) {
    if (!_listScrollController.hasClients) return;
    final approxOffset = (index * 68.0).clamp(
      0.0,
      _listScrollController.position.maxScrollExtent,
    );
    if ((approxOffset - _listScrollController.offset).abs() > 220.0) {
      if (AppLayout.shouldReduceMotion(context)) {
        _listScrollController.jumpTo(approxOffset);
      } else {
        _listScrollController.animateTo(
          approxOffset,
          duration: AppLayout.animFast,
          curve: AppLayout.curveEmphasizedDecelerate,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final noteProvider = context.watch<NoteProvider>();
    final finProvider = Provider.of<FinancialManagerProvider?>(context);
    final splitProvider = Provider.of<SplitBillProvider?>(context);
    final goalProvider = Provider.of<SavingsGoalProvider?>(context);
    final healthProvider = Provider.of<PeriodTrackerProvider?>(context);

    final rawQuery = _controller.text.trim();
    final parsedSlash = _parseSlashQuery(rawQuery);
    final query = parsedSlash.effectiveQuery;

    final settingsResults = query.isEmpty
        ? (parsedSlash.slashPrefix == 'theme'
            ? SettingsSearchIndex.items
                .where((i) => i.matches('theme'))
                .toList()
            : const <SettingsIndexItem>[])
        : SettingsSearchIndex.items.where((i) => i.matches(query)).toList();

    final allEntries = GlobalCommandPalette.buildEntries(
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

    final entries = switch (parsedSlash.slashPrefix) {
      'note' => allEntries
          .where((e) =>
              e.category == CommandPaletteCategory.note ||
              e.category == CommandPaletteCategory.folder)
          .toList(),
      'spend' => allEntries
          .where((e) =>
              e.category == CommandPaletteCategory.transaction ||
              e.category == CommandPaletteCategory.savingsGoal ||
              e.category == CommandPaletteCategory.recurringRule ||
              e.category == CommandPaletteCategory.unlockModule)
          .toList(),
      'split' => allEntries
          .where((e) =>
              e.category == CommandPaletteCategory.splitBill ||
              e.category == CommandPaletteCategory.unlockModule)
          .toList(),
      'health' => allEntries
          .where((e) =>
              e.category == CommandPaletteCategory.periodLog ||
              e.category == CommandPaletteCategory.unlockModule)
          .toList(),
      'theme' => allEntries
          .where((e) => e.category == CommandPaletteCategory.settings)
          .toList(),
      _ => allEntries,
    };

    if (entries.isEmpty) {
      _selectedIndex = 0;
    } else if (_selectedIndex >= entries.length) {
      _selectedIndex = entries.length - 1;
    }

    final size = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final availableHeight = math.max(260.0, size.height - bottomInset - 96.0);
    final maxDialogHeight = math.min(580.0, availableHeight);

    void moveSelection(int delta) {
      if (entries.isEmpty) return;
      AppHaptics.selectionClick();
      final next = (_selectedIndex + delta) % entries.length;
      final wrapped = next < 0 ? entries.length - 1 : next;
      setState(() => _selectedIndex = wrapped);
      _ensureSelectionVisible(wrapped);
    }

    void executeSelected() {
      if (entries.isEmpty) return;
      entries[_selectedIndex].onExecute();
    }

    const slashTriggers = [
      ('/note ', Icons.note_add_outlined, '/note'),
      ('/spend ', Icons.receipt_long_outlined, '/spend'),
      ('/split ', Icons.call_split_rounded, '/split'),
      ('/health ', Icons.spa_outlined, '/health'),
      ('/theme', Icons.palette_outlined, '/theme'),
    ];

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => moveSelection(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => moveSelection(-1),
        const SingleActivator(LogicalKeyboardKey.tab): () => moveSelection(1),
        const SingleActivator(LogicalKeyboardKey.enter): executeSelected,
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
      },
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            top: size.width >= AppLayout.breakpointCompact ? 48.0 : 16.0,
            left: 16.0,
            right: 16.0,
            bottom: 16.0 + bottomInset,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: Material(
              color: colorScheme.surfaceContainerHigh,
              elevation: 6,
              shadowColor: colorScheme.shadow.withValues(alpha: 0.25),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
                side: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                  width: 1.0,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 640,
                  maxHeight: maxDialogHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppLayout.spaceL),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _controller,
                        focusNode: _inputFocusNode,
                        autofocus: true,
                        onChanged: (_) => setState(() => _selectedIndex = 0),
                        onSubmitted: (_) => executeSelected(),
                        decoration: InputDecoration(
                          hintText: l10n?.spotlightSearchHint ??
                              'Search notes, finances, health, settings or type /...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: rawQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: l10n?.clearQuery ?? 'Clear query',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _controller.clear();
                                    setState(() => _selectedIndex = 0);
                                  },
                                )
                              : null,
                        ),
                      ),
                      if (rawQuery.isEmpty || rawQuery.startsWith('/')) ...[
                        const SizedBox(height: AppLayout.spaceS),
                        EdgeFadeMask(
                          axis: EdgeFadeAxis.horizontalRight,
                          fadeColor: colorScheme.surfaceContainerHigh,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: slashTriggers.map((item) {
                                final (insertText, icon, label) = item;
                                return Padding(
                                  padding: const EdgeInsetsDirectional.only(end: 6.0),
                                  child: AppChip(
                                    label: label,
                                    icon: icon,
                                    isCompact: true,
                                    isSelected: rawQuery.toLowerCase().startsWith(label),
                                    onTap: () {
                                      AppHaptics.selectionClick();
                                      _controller.value = TextEditingValue(
                                        text: insertText,
                                        selection: TextSelection.collapsed(
                                          offset: insertText.length,
                                        ),
                                      );
                                      setState(() => _selectedIndex = 0);
                                      _inputFocusNode.requestFocus();
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppLayout.spaceS),
                      if (parsedSlash.a2uiQuery.isNotEmpty)
                        A2uiSmartActionCard(
                          query: parsedSlash.a2uiQuery,
                          onActionExecuted: () {
                            if (mounted) Navigator.of(context).pop();
                          },
                        ),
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
                            : ListView.builder(
                                controller: _listScrollController,
                                physics: const BouncingScrollPhysics(),
                                itemCount: entries.length,
                                itemBuilder: (ctx, i) {
                                  final item = entries[i];
                                  final isFocused = i == _selectedIndex;
                                  final showHeader = i == 0 ||
                                      entries[i - 1].category != item.category;
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (showHeader)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            top: i == 0 ? 4.0 : 12.0,
                                            bottom: 6.0,
                                            left: 4.0,
                                            right: 4.0,
                                          ),
                                          child: Text(
                                            _sectionHeaderLabel(item.category),
                                            style: theme.textTheme.labelMedium?.copyWith(
                                              color: colorScheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      AppCard(
                                        padding: EdgeInsets.zero,
                                        margin: const EdgeInsets.only(bottom: 6),
                                        isSelected: isFocused,
                                        backgroundColor: isFocused
                                            ? colorScheme.primaryContainer.withValues(alpha: 0.35)
                                            : colorScheme.surfaceContainerLow,
                                        child: ListTile(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(AppLayout.radiusL),
                                          ),
                                          leading: Icon(
                                            item.icon,
                                            color: isFocused
                                                ? colorScheme.primary
                                                : colorScheme.onSurfaceVariant,
                                          ),
                                          title: HighlightedText(
                                            text: item.title,
                                            query: query,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ) ??
                                                const TextStyle(fontWeight: FontWeight.w600),
                                            highlightStyle: theme.textTheme.titleSmall?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: colorScheme.primary,
                                                ) ??
                                                TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: colorScheme.primary,
                                                ),
                                          ),
                                          subtitle: HighlightedText(
                                            text: item.subtitle,
                                            query: query,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall?.copyWith(
                                                  color: colorScheme.onSurfaceVariant,
                                                ) ??
                                                TextStyle(color: colorScheme.onSurfaceVariant),
                                            highlightStyle: theme.textTheme.bodySmall?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                  color: colorScheme.primary,
                                                ) ??
                                                TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: colorScheme.primary,
                                                ),
                                          ),
                                          trailing: isFocused
                                              ? Icon(
                                                  Icons.keyboard_return_rounded,
                                                  size: 16,
                                                  color: colorScheme.primary,
                                                )
                                              : null,
                                          onTap: item.onExecute,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: AppLayout.spaceS),
                      const Row(
                        children: [
                          _KeycapHint(keycap: '↑↓', label: 'Navigate'),
                          SizedBox(width: AppLayout.spaceM),
                          _KeycapHint(keycap: '↵', label: 'Open'),
                          Spacer(),
                          _KeycapHint(keycap: 'Esc', label: 'Close'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeycapHint extends StatelessWidget {
  final String keycap;
  final String label;

  const _KeycapHint({required this.keycap, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Text(
            keycap,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
