import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/services/app_haptics.dart';
import '../../core/theme/app_layout.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_card.dart';
import '../../core/ui/app_chip.dart';
import '../../core/ui/module_lock_gate.dart';
import '../../data/note_model.dart';
import '../../data/transaction_category.dart';
import '../../data/transaction_model.dart';
import '../../features/finances/data/models/split_bill_model.dart';
import '../../features/finances/data/transaction_repository.dart';
import '../../features/finances/presentation/screens/financial_manager_screen.dart';
import '../../features/finances/presentation/screens/split_bill_editor_screen.dart';
import '../../features/finances/presentation/screens/transaction_editor_screen.dart';
import '../../features/finances/providers/financial_manager_provider.dart';
import '../../features/finances/providers/savings_goal_provider.dart';
import '../../features/finances/providers/split_bill_provider.dart';
import '../../features/health/data/models/daily_health_log_model.dart';
import '../../features/health/providers/period_tracker_provider.dart';
import '../../features/notes/data/note_repository.dart';
import '../../features/notes/presentation/screens/note_editor_screen.dart';
import '../../features/notes/providers/note_provider.dart';
import '../../features/settings/providers/settings_provider.dart';
import '../../screens/app_lock_screen.dart';
import '../../services/local_ai_service.dart';
import '../../services/offline_ai_fallback_service.dart';
import '../../utils/app_constants.dart';
import '../../utils/app_globals.dart';
import '../../utils/rich_text_utils.dart';
import '../../utils/widget_helper.dart';
import 'quick_add_todo_sheet.dart';
import '../../core/routes/app_router.dart';

/// Material 3 Expressive Agent-to-UI (A2UI) Smart Action Card rendered at the top of
/// Universal Search when a user types a natural-language command (e.g. "Spent 450 on coffee",
/// "Todo buy milk", "Split 1200 dinner by 3", "Note flight AB123").
class A2uiSmartActionCard extends StatefulWidget {
  final String query;
  final VoidCallback? onActionExecuted;

  const A2uiSmartActionCard({
    super.key,
    required this.query,
    this.onActionExecuted,
  });

  @override
  State<A2uiSmartActionCard> createState() => _A2uiSmartActionCardState();
}

class _A2uiSmartActionCardState extends State<A2uiSmartActionCard> {
  Map<String, dynamic>? _parsedAction;
  bool _isRefiningWithAi = false;
  bool _isRefinedByAi = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    AppLockScreen.moduleSessionEpoch.addListener(_onModuleSessionChanged);
    _parseDeterministic();
  }

  @override
  void dispose() {
    AppLockScreen.moduleSessionEpoch.removeListener(_onModuleSessionChanged);
    super.dispose();
  }

  void _onModuleSessionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant A2uiSmartActionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _isRefinedByAi = false;
      _isRefiningWithAi = false;
      _parseDeterministic();
    }
  }

  void _parseDeterministic() {
    final categories = TransactionCategory.allNames;
    _parsedAction = OfflineAiFallbackService.parseNaturalLanguageAction(
      widget.query,
      categories,
    );
  }

  Future<void> _refineWithAi() async {
    if (_isRefiningWithAi) return;
    final aiService = Provider.of<LocalAiService>(context, listen: false);
    setState(() => _isRefiningWithAi = true);
    AppHaptics.selectionClick();

    try {
      final categories = TransactionCategory.allNames;
      final refined = await aiService.parseNaturalLanguageAction(
        widget.query,
        categories,
      );
      if (mounted && refined != null) {
        setState(() {
          _parsedAction = refined;
          _isRefinedByAi = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isRefiningWithAi = false);
      }
    }
  }

  void _toggleAccountType() {
    if (_parsedAction == null) return;
    AppHaptics.selectionClick();
    final current = (_parsedAction!['accountType'] as String?) ?? AccountType.daily;
    setState(() {
      _parsedAction = Map<String, dynamic>.from(_parsedAction!)
        ..['accountType'] =
            current == AccountType.daily ? AccountType.savings : AccountType.daily;
    });
  }

  Future<void> _executePrimaryAction(SettingsProvider settings) async {
    final action = _parsedAction;
    if (action == null || _isSaving) return;

    final type = action['type'] as String?;
    if ((type == 'transaction' || type == 'split_bill' || type == 'savings_goal') &&
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances')) {
      return;
    }
    if (type == 'health_log' &&
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'health')) {
      return;
    }

    setState(() => _isSaving = true);
    AppHaptics.mediumImpact();

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final finProvider = Provider.of<FinancialManagerProvider?>(context, listen: false);
    final noteProvider = Provider.of<NoteProvider?>(context, listen: false);
    final splitProvider = Provider.of<SplitBillProvider?>(context, listen: false);
    final goalProvider = Provider.of<SavingsGoalProvider?>(context, listen: false);
    final healthProvider = Provider.of<PeriodTrackerProvider?>(context, listen: false);

    try {
      if (type == 'transaction') {
        final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
        final description = (action['description'] as String?) ?? 'Quick Expense';
        final category = (action['category'] as String?) ?? TransactionCategory.other;
        final isExpense = (action['isExpense'] as bool?) ?? true;
        final accountType = (action['accountType'] as String?) ?? AccountType.daily;

        final tx = TransactionModel(
          amount: amount,
          description: description,
          date: DateTime.now(),
          isExpense: isExpense,
          category: category,
          account: accountType,
          isAiRefined: _isRefinedByAi,
        );

        final created = await TransactionRepository.instance.createTransaction(tx);
        if (finProvider != null) {
          unawaited(finProvider.loadTransactions());
        }
        FinancialManagerScreen.refreshNotifier.value++;

        final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;
        final formattedAmt = '$currencySymbol ${NumberFormat('#,##0.##').format(amount)}';
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              isExpense
                  ? 'Logged expense: $description ($formattedAmt)'
                  : 'Logged income: $description ($formattedAmt)',
            ),
            action: created.id != null
                ? SnackBarAction(
                    label: 'Undo',
                    onPressed: () async {
                      await TransactionRepository.instance.deleteTransaction(created.id!);
                      await finProvider?.loadTransactions();
                      FinancialManagerScreen.refreshNotifier.value++;
                    },
                  )
                : null,
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'savings_goal') {
        final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
        final goalQuery = (action['goalQuery'] as String?) ?? '';
        final goals = goalProvider?.activeGoals ?? goalProvider?.goals ?? const [];
        final qLower = goalQuery.toLowerCase();
        final matchedGoal = goals
                .where((g) => g.title.toLowerCase().contains(qLower) || qLower.contains(g.title.toLowerCase()))
                .firstOrNull ??
            (goals.isNotEmpty ? goals.first : null);

        if (matchedGoal == null || goalProvider == null) {
          messenger.clearSnackBars();
          messenger.showSnackBar(
            const SnackBar(content: Text('No savings goal found. Create one in Finances first.')),
          );
          return;
        }
        await goalProvider.deposit(
          goalId: matchedGoal.id,
          amount: amount,
          note: 'Quick command transfer',
        );
        await finProvider?.loadTransactions();
        FinancialManagerScreen.refreshNotifier.value++;
        final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Transferred $currencySymbol ${NumberFormat('#,##0.##').format(amount)} to ${matchedGoal.title}',
            ),
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'health_log') {
        if (healthProvider == null) return;
        final togglePeriod = action['togglePeriod'] == true;
        if (togglePeriod) {
          await healthProvider.togglePeriodStatus();
        } else {
          final todayKey = DailyHealthLog.formatDateKey(DateTime.now());
          final existing = healthProvider.getDailyLogForDay(DateTime.now());
          final symptom = action['symptom'] as String?;
          final mood = action['mood'] as String?;
          final updatedSymptoms = <String>{
            ...?existing?.symptoms,
            if (symptom != null && symptom.isNotEmpty) symptom,
          }.toList();
          await healthProvider.saveDailyHealthLog(
            DailyHealthLog(
              dateKey: todayKey,
              flowIntensity: existing?.flowIntensity,
              mood: mood ?? existing?.mood,
              energyLevel: existing?.energyLevel,
              symptoms: updatedSymptoms,
              notes: existing?.notes ?? '',
            ),
          );
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(content: Text((action['title'] as String?) ?? 'Health check-in saved')),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'todo') {
        final taskText = (action['taskText'] as String?) ?? '';
        final savedNote = await WidgetHelper.quickAddTask(taskText: taskText);
        if (noteProvider != null) {
          unawaited(noteProvider.refreshNotes());
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Added to checklist: $taskText'),
            action: savedNote != null
                ? SnackBarAction(
                    label: 'Open',
                    onPressed: () {
                      if (!navigator.mounted) return;
                      navigator.push(
                        AppRouter.pageRoute(NoteEditorScreen(note: savedNote)),
                      );
                    },
                  )
                : null,
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'savings_goal') {
        final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
        final goalQuery = (action['goalQuery'] as String?) ?? '';
        final goals = goalProvider?.activeGoals ?? goalProvider?.goals ?? const [];
        final qLower = goalQuery.toLowerCase();
        final matchedGoal = goals
                .where((g) => g.title.toLowerCase().contains(qLower) || qLower.contains(g.title.toLowerCase()))
                .firstOrNull ??
            (goals.isNotEmpty ? goals.first : null);

        if (matchedGoal == null || goalProvider == null) {
          messenger.clearSnackBars();
          messenger.showSnackBar(
            const SnackBar(content: Text('No savings goal found. Create one in Finances first.')),
          );
          return;
        }
        await goalProvider.deposit(
          goalId: matchedGoal.id,
          amount: amount,
          note: 'Quick command transfer',
        );
        await finProvider?.loadTransactions();
        FinancialManagerScreen.refreshNotifier.value++;
        final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Transferred $currencySymbol ${NumberFormat('#,##0.##').format(amount)} to ${matchedGoal.title}',
            ),
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'health_log') {
        if (healthProvider == null) return;
        final togglePeriod = action['togglePeriod'] == true;
        if (togglePeriod) {
          await healthProvider.togglePeriodStatus();
        } else {
          final todayKey = DailyHealthLog.formatDateKey(DateTime.now());
          final existing = healthProvider.getDailyLogForDay(DateTime.now());
          final symptom = action['symptom'] as String?;
          final mood = action['mood'] as String?;
          final updatedSymptoms = <String>{
            ...?existing?.symptoms,
            if (symptom != null && symptom.isNotEmpty) symptom,
          }.toList();
          await healthProvider.saveDailyHealthLog(
            DailyHealthLog(
              dateKey: todayKey,
              flowIntensity: existing?.flowIntensity,
              mood: mood ?? existing?.mood,
              energyLevel: existing?.energyLevel,
              symptoms: updatedSymptoms,
              notes: existing?.notes ?? '',
            ),
          );
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(content: Text((action['title'] as String?) ?? 'Health check-in saved')),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'note') {
        final title = (action['title'] as String?) ?? 'Quick Note';
        final content = (action['content'] as String?) ?? '';
        final now = DateTime.now();
        final selectedFolder = noteProvider?.selectedFolder;
        final newNote = Note(
          id: const Uuid().v4(),
          title: title,
          content: RichTextUtils.deltaToJson(
            RichTextUtils.markdownToDelta(content),
          ),
          dateCreated: now,
          dateModified: now,
          category: (selectedFolder == null || selectedFolder == 'All Notes')
              ? 'Notes'
              : selectedFolder,
        );
        await NoteRepository.instance.createNote(newNote);
        if (noteProvider != null) {
          unawaited(noteProvider.refreshNotes());
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Saved note: $title'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                await NoteRepository.instance.deleteNote(newNote.id);
                await noteProvider?.refreshNotes();
              },
            ),
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'savings_goal') {
        final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
        final goalQuery = (action['goalQuery'] as String?) ?? '';
        final goals = goalProvider?.activeGoals ?? goalProvider?.goals ?? const [];
        final qLower = goalQuery.toLowerCase();
        final matchedGoal = goals
                .where((g) => g.title.toLowerCase().contains(qLower) || qLower.contains(g.title.toLowerCase()))
                .firstOrNull ??
            (goals.isNotEmpty ? goals.first : null);

        if (matchedGoal == null || goalProvider == null) {
          messenger.clearSnackBars();
          messenger.showSnackBar(
            const SnackBar(content: Text('No savings goal found. Create one in Finances first.')),
          );
          return;
        }
        await goalProvider.deposit(
          goalId: matchedGoal.id,
          amount: amount,
          note: 'Quick command transfer',
        );
        await finProvider?.loadTransactions();
        FinancialManagerScreen.refreshNotifier.value++;
        final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Transferred $currencySymbol ${NumberFormat('#,##0.##').format(amount)} to ${matchedGoal.title}',
            ),
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'health_log') {
        if (healthProvider == null) return;
        final togglePeriod = action['togglePeriod'] == true;
        if (togglePeriod) {
          await healthProvider.togglePeriodStatus();
        } else {
          final todayKey = DailyHealthLog.formatDateKey(DateTime.now());
          final existing = healthProvider.getDailyLogForDay(DateTime.now());
          final symptom = action['symptom'] as String?;
          final mood = action['mood'] as String?;
          final updatedSymptoms = <String>{
            ...?existing?.symptoms,
            if (symptom != null && symptom.isNotEmpty) symptom,
          }.toList();
          await healthProvider.saveDailyHealthLog(
            DailyHealthLog(
              dateKey: todayKey,
              flowIntensity: existing?.flowIntensity,
              mood: mood ?? existing?.mood,
              energyLevel: existing?.energyLevel,
              symptoms: updatedSymptoms,
              notes: existing?.notes ?? '',
            ),
          );
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(content: Text((action['title'] as String?) ?? 'Health check-in saved')),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'split_bill') {
        final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
        final title = (action['title'] as String?) ?? 'Group Expense';
        final rawHints = (action['contactHints'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
        final savedContacts = splitProvider?.recentContacts ?? const <SplitContactModel>[];
        final matchedNames = <String>[];
        for (final hint in rawHints) {
          final hintLower = hint.toLowerCase();
          final matched = savedContacts
              .where((c) => c.name.toLowerCase().contains(hintLower) || hintLower.contains(c.name.toLowerCase()))
              .firstOrNull;
          matchedNames.add(matched?.name ?? hint);
        }
        final count = matchedNames.isNotEmpty
            ? matchedNames.length + 1
            : ((action['participantCount'] as int?) ?? 2);
        final safeCount = count < 1 ? 1 : count;
        final share = double.parse((amount / safeCount).toStringAsFixed(2));
        final billId = const Uuid().v4();

        final tx = await TransactionRepository.instance.createTransaction(
          TransactionModel(
            amount: amount,
            description: '$title (Split Bill)',
            date: DateTime.now(),
            isExpense: true,
            category: TransactionCategory.fromDescriptionCached(title),
            account: AccountType.daily,
          ),
        );

        final participants = <SplitParticipantModel>[
          SplitParticipantModel(
            id: const Uuid().v4(),
            billId: billId,
            contactName: 'You',
            shareAmount: share,
            hasPaid: true,
            paidAt: DateTime.now(),
          ),
          if (matchedNames.isNotEmpty)
            ...matchedNames.map(
              (name) => SplitParticipantModel(
                id: const Uuid().v4(),
                billId: billId,
                contactName: name,
                shareAmount: share,
                hasPaid: false,
              ),
            )
          else
            for (int i = 1; i < safeCount; i++)
              SplitParticipantModel(
                id: const Uuid().v4(),
                billId: billId,
                contactName: safeCount == 2 ? 'Friend' : 'Friend $i',
                shareAmount: share,
                hasPaid: false,
              ),
        ];

        final bill = SplitBillModel(
          id: billId,
          transactionId: tx.id,
          title: title,
          totalAmount: amount,
          payerName: 'You',
          isPayerUser: true,
          splitMode: SplitMode.equal,
          date: DateTime.now(),
          status: SplitStatus.unsettled,
          participants: participants,
        );

        if (splitProvider != null) {
          await splitProvider.createBill(bill);
        }
        if (finProvider != null) {
          unawaited(finProvider.loadTransactions());
        }
        FinancialManagerScreen.refreshNotifier.value++;

        final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;
        final formattedShare = '$currencySymbol ${NumberFormat('#,##0.##').format(share)}';
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Created split: $title ($formattedShare / person)'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                if (splitProvider != null) {
                  await splitProvider.deleteBill(billId);
                }
                if (tx.id != null) {
                  await TransactionRepository.instance.deleteTransaction(tx.id!);
                }
                await finProvider?.loadTransactions();
                FinancialManagerScreen.refreshNotifier.value++;
              },
            ),
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'savings_goal') {
        final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
        final goalQuery = (action['goalQuery'] as String?) ?? '';
        final goals = goalProvider?.activeGoals ?? goalProvider?.goals ?? const [];
        final qLower = goalQuery.toLowerCase();
        final matchedGoal = goals
                .where((g) => g.title.toLowerCase().contains(qLower) || qLower.contains(g.title.toLowerCase()))
                .firstOrNull ??
            (goals.isNotEmpty ? goals.first : null);

        if (matchedGoal == null || goalProvider == null) {
          messenger.clearSnackBars();
          messenger.showSnackBar(
            const SnackBar(content: Text('No savings goal found. Create one in Finances first.')),
          );
          return;
        }
        await goalProvider.deposit(
          goalId: matchedGoal.id,
          amount: amount,
          note: 'Quick command transfer',
        );
        await finProvider?.loadTransactions();
        FinancialManagerScreen.refreshNotifier.value++;
        final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Transferred $currencySymbol ${NumberFormat('#,##0.##').format(amount)} to ${matchedGoal.title}',
            ),
          ),
        );
        widget.onActionExecuted?.call();
      } else if (type == 'health_log') {
        if (healthProvider == null) return;
        final togglePeriod = action['togglePeriod'] == true;
        if (togglePeriod) {
          await healthProvider.togglePeriodStatus();
        } else {
          final todayKey = DailyHealthLog.formatDateKey(DateTime.now());
          final existing = healthProvider.getDailyLogForDay(DateTime.now());
          final symptom = action['symptom'] as String?;
          final mood = action['mood'] as String?;
          final updatedSymptoms = <String>{
            ...?existing?.symptoms,
            if (symptom != null && symptom.isNotEmpty) symptom,
          }.toList();
          await healthProvider.saveDailyHealthLog(
            DailyHealthLog(
              dateKey: todayKey,
              flowIntensity: existing?.flowIntensity,
              mood: mood ?? existing?.mood,
              energyLevel: existing?.energyLevel,
              symptoms: updatedSymptoms,
              notes: existing?.notes ?? '',
            ),
          );
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(content: Text((action['title'] as String?) ?? 'Health check-in saved')),
        );
        widget.onActionExecuted?.call();
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _openEditor(SettingsProvider settings) async {
    final action = _parsedAction;
    if (action == null) return;
    final type = action['type'] as String?;
    if ((type == 'transaction' || type == 'split_bill') &&
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances')) {
      return;
    }
    AppHaptics.selectionClick();
    if (type == 'transaction') {
      final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
      final description = (action['description'] as String?) ?? '';
      final category = (action['category'] as String?) ?? TransactionCategory.other;
      final isExpense = (action['isExpense'] as bool?) ?? true;
      final accountType = (action['accountType'] as String?) ?? AccountType.daily;

      await AppRouter.push(context, TransactionEditorScreen(
            transaction: TransactionModel(
              amount: amount,
              description: description,
              date: DateTime.now(),
              isExpense: isExpense,
              category: category,
              account: accountType,
            ),
          ));
    } else if (type == 'split_bill') {
      final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
      final title = (action['title'] as String?) ?? 'Group Expense';
      await AppRouter.push(context, SplitBillEditorScreen(
            initialTitle: title,
            initialAmount: amount,
            initialDate: DateTime.now(),
          ));
    } else if (type == 'todo') {
      await QuickAddTodoSheet.show(
        context,
        'ALL_NOTES',
        initialText: (action['taskText'] as String?) ?? '',
      );
    } else if (type == 'note') {
      final content = (action['content'] as String?) ?? '';
      final noteProvider = Provider.of<NoteProvider>(context, listen: false);
      await AppRouter.push(context, NoteEditorScreen(
            initialSharedText: content,
            initialFolder: noteProvider.selectedFolder,
          ));
    } else if (type == 'savings_goal') {
      Navigator.of(context).popUntil((route) => route.isFirst);
      appTabNavigationRequest.value = 'finances';
    } else if (type == 'health_log') {
      Navigator.of(context).popUntil((route) => route.isFirst);
      appTabNavigationRequest.value = 'health';
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final action = _parsedAction;
    if (action == null) return const SizedBox.shrink();

    final type = action['type'] as String?;
    final isFinancesLocked =
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances');
    final isHealthLocked =
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'health');
    if ((type == 'transaction' || type == 'savings_goal') &&
        (!settings.showFinancialManager || isFinancesLocked)) {
      return const SizedBox.shrink();
    }
    if (type == 'split_bill' &&
        (!settings.showFinancialManager ||
            !settings.showSplitBills ||
            isFinancesLocked)) {
      return const SizedBox.shrink();
    }
    if (type == 'health_log' &&
        (!settings.isPeriodTrackerEnabled || isHealthLocked)) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final currencySymbol = AppConstants.getCurrencyInfo(settings.currency).symbol;

    late final IconData leadingIcon;
    late final Color accentColor;
    late final String badgeLabel;
    late final String headlineText;
    late final String subtitleText;
    late final String primaryButtonLabel;

    if (type == 'transaction') {
      final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
      final description = (action['description'] as String?) ?? 'Quick Expense';
      final category = (action['category'] as String?) ?? TransactionCategory.other;
      final isExpense = (action['isExpense'] as bool?) ?? true;
      final accountType = (action['accountType'] as String?) ?? AccountType.daily;

      leadingIcon = TransactionCategory.iconFor(category);
      accentColor = TransactionCategory.colorFor(category);
      badgeLabel = isExpense ? 'Instant Expense' : 'Instant Income';
      headlineText =
          '$description • $currencySymbol ${NumberFormat('#,##0.##').format(amount)}';
      subtitleText =
          '$category • ${accountType == AccountType.savings ? 'Savings Vault' : 'Daily Operating'}';
      primaryButtonLabel = isExpense ? 'Log Expense' : 'Log Income';
    } else if (type == 'split_bill') {
      final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
      final title = (action['title'] as String?) ?? 'Group Expense';
      final count = (action['participantCount'] as int?) ?? 2;
      final safeCount = count < 1 ? 1 : count;
      final share = amount / safeCount;

      leadingIcon = Icons.call_split_rounded;
      accentColor = colorScheme.tertiary;
      badgeLabel = 'Instant Split Bill';
      headlineText =
          '$title • $currencySymbol ${NumberFormat('#,##0.##').format(amount)}';
      subtitleText =
          '$count people • $currencySymbol ${NumberFormat('#,##0.##').format(share)} / person';
      primaryButtonLabel = 'Create Split';
    } else if (type == 'todo') {
      final taskText = (action['taskText'] as String?) ?? '';
      leadingIcon = Icons.task_alt_rounded;
      accentColor = colorScheme.primary;
      badgeLabel = 'Instant Checklist Task';
      headlineText = taskText;
      subtitleText = 'Appends to your active pinned checklist note';
      primaryButtonLabel = 'Add Task';
    } else if (type == 'savings_goal') {
      final amount = (action['amount'] as num?)?.toDouble() ?? 0.0;
      final goalQuery = (action['goalQuery'] as String?) ?? 'Savings Goal';
      final goals = Provider.of<SavingsGoalProvider?>(context)?.activeGoals ?? const [];
      final qLower = goalQuery.toLowerCase();
      final matched = goals
              .where((g) => g.title.toLowerCase().contains(qLower) || qLower.contains(g.title.toLowerCase()))
              .firstOrNull ??
          (goals.isNotEmpty ? goals.first : null);
      leadingIcon = Icons.savings_outlined;
      accentColor = colorScheme.tertiary;
      badgeLabel = 'Savings Goal Transfer';
      headlineText =
          '${matched?.title ?? goalQuery} • $currencySymbol ${NumberFormat('#,##0.##').format(amount)}';
      subtitleText = matched != null
          ? 'Progress: $currencySymbol ${NumberFormat('#,##0.##').format(matched.currentAmount)} / ${NumberFormat('#,##0.##').format(matched.targetAmount)}'
          : 'Deposits from Daily Operating to Savings Vault';
      primaryButtonLabel = 'Transfer Now';
    } else if (type == 'health_log') {
      leadingIcon = Icons.spa_rounded;
      accentColor = colorScheme.error;
      badgeLabel = 'Quick Wellness Action';
      headlineText = (action['title'] as String?) ?? 'Health Check-in';
      subtitleText = (action['subtitle'] as String?) ?? 'Updates today\'s cycle or wellness journal';
      primaryButtonLabel = 'Log Now';
    } else {
      final title = (action['title'] as String?) ?? 'Quick Note';
      final content = (action['content'] as String?) ?? '';
      leadingIcon = Icons.note_add_outlined;
      accentColor = colorScheme.secondary;
      badgeLabel = 'Instant Note';
      headlineText = title;
      subtitleText = content;
      primaryButtonLabel = 'Save Note';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppLayout.spaceM),
      child: AppCard.tonal(
        key: const ValueKey('a2ui_smart_action_card'),
        color: colorScheme.primaryContainer.withValues(alpha: isDark ? 0.22 : 0.50),
        borderColor: colorScheme.primary.withValues(alpha: 0.32),
        borderRadius: AppLayout.radiusL,
        padding: const EdgeInsets.all(AppLayout.spaceM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: isDark ? 0.25 : 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    leadingIcon,
                    color: accentColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppLayout.spaceM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 14,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            badgeLabel,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontFamily: AppTheme.fontGoogleSansFlex,
                              fontFamilyFallback: AppTheme.fontFallbacks,
                              fontSize: 13.0,
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.0,
                              fontVariations: AppTheme.buildFontVariations(
                                size: 13.0,
                                brightness: theme.brightness,
                                weight: 600,
                              ),
                            ),
                          ),
                          if (_isRefinedByAi) ...[
                            const SizedBox(width: AppLayout.spaceXS),
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color: colorScheme.tertiary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        headlineText,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontFamily: AppTheme.fontGoogleSansFlex,
                          fontFamilyFallback: AppTheme.fontFallbacks,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontVariations: AppTheme.buildFontVariations(
                            size: 16.0,
                            brightness: theme.brightness,
                            weight: 700,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subtitleText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13.0,
                          color: colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (settings.isAiActive && !_isRefinedByAi)
                  Semantics(
                    button: true,
                    label: 'AI Refine action details',
                    child: Padding(
                      padding: const EdgeInsets.only(left: AppLayout.spaceXS),
                      child: AppChip(
                        label: _isRefiningWithAi ? 'Refining...' : 'AI Refine',
                        icon: Icons.auto_awesome_rounded,
                        isCompact: true,
                        onTap: _isRefiningWithAi ? null : _refineWithAi,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppLayout.spaceM),
            Wrap(
              spacing: AppLayout.spaceS,
              runSpacing: AppLayout.spaceXS,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  button: true,
                  label: primaryButtonLabel,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: FilledButton.icon(
                      key: const ValueKey('a2ui_primary_action_button'),
                      onPressed: _isSaving ? null : () => _executePrimaryAction(settings),
                      icon: const Icon(Icons.add_task_rounded, size: 18),
                      label: Text(primaryButtonLabel),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Edit before saving',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: OutlinedButton.icon(
                      key: const ValueKey('a2ui_edit_action_button'),
                      onPressed: () => _openEditor(settings),
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('Edit'),
                    ),
                  ),
                ),
                if (type == 'transaction')
                  Semantics(
                    button: true,
                    label: 'Switch account type',
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Center(
                        widthFactor: 1.0,
                        child: AppChip(
                          key: const ValueKey('a2ui_account_toggle_chip'),
                          label: (action['accountType'] == AccountType.savings)
                              ? 'Savings Vault'
                              : 'Daily Account',
                          icon: (action['accountType'] == AccountType.savings)
                              ? Icons.savings_outlined
                              : Icons.account_balance_wallet_outlined,
                          isSelected: action['accountType'] == AccountType.savings,
                          onTap: _toggleAccountType,
                        ),
                      ),
                    ),
                  ),
                if (type == 'split_bill')
                  ...(Provider.of<SplitBillProvider?>(context)?.recentContacts ?? const [])
                      .take(2)
                      .map((c) => AppChip(
                            label: c.name,
                            icon: Icons.person_outline_rounded,
                            isCompact: true,
                          )),
                if (type == 'health_log')
                  AppChip(
                    label: DateFormat.MMMd().format(DateTime.now()),
                    icon: Icons.today_rounded,
                    isCompact: true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
