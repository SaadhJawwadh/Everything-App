import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:note_taking_app/core/services/app_haptics.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/finances/data/transaction_repository.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/receipt_scanner_sheet.dart';
import 'package:note_taking_app/core/ui/app_card.dart';
import 'package:note_taking_app/data/transaction_model.dart';
import 'package:note_taking_app/data/transaction_category.dart';
import 'package:note_taking_app/data/category_definition.dart';
import 'package:note_taking_app/data/recurring_rule_model.dart';
import 'package:note_taking_app/data/repositories/recurring_rule_repository.dart';
import 'package:note_taking_app/widgets/calculator_dialog.dart';
import 'package:note_taking_app/features/finances/presentation/screens/category_management_screen.dart';
import 'package:note_taking_app/services/sms_service.dart';
import 'package:note_taking_app/services/hybrid_local_ai_service.dart';
import 'package:note_taking_app/core/routes/app_router.dart';
import 'package:uuid/uuid.dart';
import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/ui/app_bottom_sheet.dart';
import 'package:note_taking_app/core/ui/app_dialog.dart';
import 'package:note_taking_app/core/ui/editor_bottom_action_bar.dart';
import 'package:note_taking_app/core/ui/expressive_shape_morph_indicator.dart';
import 'package:note_taking_app/core/ui/expressive_sliver_app_bar.dart';
import 'package:note_taking_app/utils/app_globals.dart';
import 'package:note_taking_app/features/finances/providers/financial_manager_provider.dart';
import 'package:note_taking_app/features/finances/data/models/split_bill_model.dart';
import 'package:note_taking_app/features/finances/data/repositories/split_bill_repository.dart';
import 'package:note_taking_app/features/finances/presentation/widgets/transaction_editor_dialogs.dart';
import 'package:note_taking_app/features/voice/presentation/widgets/voice_expense_sheet.dart';
import 'split_bill_editor_screen.dart';

class TransactionEditorScreen extends StatefulWidget {
  final TransactionModel? transaction;
  final double? initialAmount;
  final String? initialDescription;
  final String? initialCategory;
  final String? initialReceiptPath;

  const TransactionEditorScreen({
    super.key,
    this.transaction,
    this.initialAmount,
    this.initialDescription,
    this.initialCategory,
    this.initialReceiptPath,
  });

  @override
  State<TransactionEditorScreen> createState() =>
      _TransactionEditorScreenState();
}

class _TransactionEditorScreenState extends State<TransactionEditorScreen> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isExpense = true;
  bool _isLoading = false;
  bool _isRefiningAi = false;
  String _category = TransactionCategory.other;
  String _account = AccountType.daily;
  String? _receiptImagePath;
  RecurringFrequency? _repeatFrequency;
  String? _matchedRuleId;

  late String _initialCategory;
  late final String _initAmount;
  late final String _initDesc;
  late final String _initNotes;
  late final String? _initReceiptPath;
  late final DateTime _initDate;
  late final bool _initIsExpense;
  late final String _initCategory;
  late final String _initAccount;
  RecurringFrequency? _initRepeatFrequency;
  SplitBillModel? _linkedSplitBill;

  @override
  void initState() {
    super.initState();
    if (widget.transaction != null) {
      _amountController.text =
          widget.transaction!.amount.toStringAsFixed(2).replaceAll('.00', '');
      _descriptionController.text = widget.transaction!.description;
      _notesController.text = widget.transaction!.notes ?? '';
      _receiptImagePath = widget.transaction!.receiptImagePath;
      _selectedDate = widget.transaction!.date;
      _isExpense = widget.transaction!.isExpense;
      _category = widget.transaction!.category;
      _account = widget.transaction!.account;
      _checkExistingRecurringRule();
      _checkExistingSplitBill();
    } else {
      if (widget.initialAmount != null && widget.initialAmount! > 0) {
        _amountController.text =
            widget.initialAmount!.toStringAsFixed(2).replaceAll('.00', '');
      }
      if (widget.initialDescription != null &&
          widget.initialDescription!.isNotEmpty) {
        _descriptionController.text = widget.initialDescription!;
      }
      if (widget.initialCategory != null &&
          widget.initialCategory!.isNotEmpty) {
        _category = widget.initialCategory!;
      }
      if (widget.initialReceiptPath != null &&
          widget.initialReceiptPath!.isNotEmpty) {
        _receiptImagePath = widget.initialReceiptPath;
      }
    }
    _initialCategory = _category;
    _initAmount = _amountController.text.trim();
    _initDesc = _descriptionController.text.trim();
    _initNotes = _notesController.text.trim();
    _initReceiptPath = _receiptImagePath;
    _initDate = _selectedDate;
    _initIsExpense = _isExpense;
    _initCategory = _category;
    _initAccount = _account;
    _initRepeatFrequency = _repeatFrequency;
  }

  Future<void> _checkExistingSplitBill() async {
    if (widget.transaction?.id == null) return;
    try {
      final bill = await SplitBillRepository.instance.getBillByTransactionId(widget.transaction!.id!);
      if (bill != null && mounted) {
        setState(() => _linkedSplitBill = bill);
      }
    } catch (_) {}
  }

  bool get _isDirty {
    if (_amountController.text.trim() != _initAmount) return true;
    if (_descriptionController.text.trim() != _initDesc) return true;
    if (_notesController.text.trim() != _initNotes) return true;
    if (_receiptImagePath != _initReceiptPath) return true;
    if (_isExpense != _initIsExpense) return true;
    if (_category != _initCategory) return true;
    if (_account != _initAccount) return true;
    if (_selectedDate != _initDate) {
      return true;
    }
    if (_repeatFrequency != _initRepeatFrequency) return true;
    return false;
  }

  Future<bool> _showDiscardConfirmation() async {
    final result = await TransactionEditorDialogs.showDiscardConfirmation(context);
    if (result == 'discard') {
      return true;
    } else if (result == 'save') {
      await _saveTransaction();
      return false;
    }
    return false;
  }

  Future<void> _checkExistingRecurringRule() async {
    if (widget.transaction == null) return;
    try {
      final rule = await RecurringRuleRepository.instance.findMatchingRule(
        description: widget.transaction!.description,
        category: widget.transaction!.category,
        isExpense: widget.transaction!.isExpense,
        amount: widget.transaction!.amount,
      );
      if (rule != null && mounted) {
        setState(() {
          _matchedRuleId = rule.id;
          _repeatFrequency = rule.frequency;
          _initRepeatFrequency = rule.frequency;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _scanReceiptIntoTransaction() async {
    final res = await ReceiptScannerSheet.show(context);
    if (res == null || !mounted) return;
    setState(() {
      final total = res['total'];
      if (total is num && total > 0 && _amountController.text.trim().isEmpty) {
        _amountController.text = total.toDouble().toStringAsFixed(2).replaceAll('.00', '');
      }
      final title = res['title']?.toString() ?? '';
      if (title.isNotEmpty && _descriptionController.text.trim().isEmpty) {
        _descriptionController.text = title;
      }
      final imgPath = res['imagePath']?.toString();
      if (imgPath != null && imgPath.isNotEmpty) {
        _receiptImagePath = imgPath;
      }
      final parsedDate = DateTime.tryParse(res['date']?.toString() ?? '');
      if (parsedDate != null) {
        _selectedDate = DateTime(
          parsedDate.year,
          parsedDate.month,
          parsedDate.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      }
    });
  }

  Future<void> _voiceQuickFillTransaction(String currencySymbol) async {
    final draft = await VoiceExpenseSheet.show(
      context,
      currencySymbol: currencySymbol,
    );
    if (draft == null || !mounted) return;
    setState(() {
      _isExpense = draft.isExpense;
      if (draft.hasValidAmount) {
        _amountController.text = draft.amount!
            .toStringAsFixed(2)
            .replaceAll('.00', '');
      }
      if (draft.description.isNotEmpty) {
        _descriptionController.text = draft.description;
      }
      if (draft.predictedCategory.isNotEmpty &&
          draft.predictedCategory != TransactionCategory.other) {
        _category = draft.predictedCategory;
      }
    });
  }

  void _openReceiptFullScreen() {
    if (_receiptImagePath == null) return;
    AppDialog.show<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.file(
                  File(_receiptImagePath!),
                  semanticLabel: 'Receipt full-screen preview',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64),
                ),
              ),
            ),
            PositionedDirectional(
              top: MediaQuery.paddingOf(ctx).top + 8,
              end: 12,
              child: IconButton.filled(
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Close',
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveTransaction() async {
    final amountText = _amountController.text;
    final description = _descriptionController.text.trim();

    if (amountText.isEmpty || description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Amount must be greater than zero')),
      );
      return;
    }

    final enableRecurring =
        Provider.of<SettingsProvider>(context, listen: false).enableRecurringRules;

    setState(() => _isLoading = true);

    final cleanNotes = _notesController.text.trim();
    final transaction = widget.transaction != null
        ? widget.transaction!.copy(
            amount: amount,
            description: description,
            date: _selectedDate,
            isExpense: _isExpense,
            category: _category,
            account: _account,
            isAiRefined: true,
            receiptImagePath: _receiptImagePath,
            notes: cleanNotes.isNotEmpty ? cleanNotes : null,
          )
        : TransactionModel(
            amount: amount,
            description: description,
            date: _selectedDate,
            isExpense: _isExpense,
            category: _category,
            account: _account,
            isAiRefined: true,
            receiptImagePath: _receiptImagePath,
            notes: cleanNotes.isNotEmpty ? cleanNotes : null,
          );

    if (widget.transaction == null) {
      await TransactionRepository.instance.createTransaction(transaction);
    } else {
      await TransactionRepository.instance.updateTransaction(transaction);
    }

    if (_repeatFrequency != null) {
      if (_matchedRuleId != null) {
        // Update existing rule so future materialized transactions reflect the new details
        final allRules = await RecurringRuleRepository.instance.readAllRules();
        RecurringRule? existing;
        for (final r in allRules) {
          if (r.id == _matchedRuleId) {
            existing = r;
            break;
          }
        }
        if (existing != null) {
          final dateChanged = _selectedDate.year != _initDate.year ||
              _selectedDate.month != _initDate.month ||
              _selectedDate.day != _initDate.day;
          final freqChanged = _repeatFrequency != existing.frequency;
          DateTime? newNextDue;
          int? newAnchorDay;
          if ((dateChanged && !_selectedDate.isBefore(existing.nextDue)) || freqChanged) {
            final tempRule = existing.copyWith(
              frequency: _repeatFrequency!,
              nextDue: _selectedDate,
              anchorDay: _selectedDate.day,
            );
            var candidateDue = tempRule.advance(_selectedDate);
            if (!freqChanged && candidateDue.isBefore(existing.nextDue)) {
              candidateDue = existing.nextDue;
            }
            newNextDue = candidateDue;
            newAnchorDay = _selectedDate.day;
          }
          final updatedRule = existing.copyWith(
            description: description,
            amount: amount,
            category: _category,
            isExpense: _isExpense,
            frequency: _repeatFrequency!,
            account: _account,
            nextDue: newNextDue,
            anchorDay: newAnchorDay,
          );
          await RecurringRuleRepository.instance.updateRule(updatedRule);
        } else {
          var rule = RecurringRule(
            id: _matchedRuleId!,
            description: description,
            amount: amount,
            category: _category,
            isExpense: _isExpense,
            frequency: _repeatFrequency!,
            nextDue: _selectedDate,
            account: _account,
            anchorDay: _selectedDate.day,
          );
          rule = rule.copyWith(
            nextDue: rule.advance(_selectedDate),
            anchorDay: _selectedDate.day,
          );
          await RecurringRuleRepository.instance.createRule(rule);
        }
      } else if (enableRecurring) {
        // The transaction covers this period; the rule owns the next one onward.
        var rule = RecurringRule(
          id: const Uuid().v4(),
          description: description,
          amount: amount,
          category: _category,
          isExpense: _isExpense,
          frequency: _repeatFrequency!,
          nextDue: _selectedDate,
          account: _account,
          anchorDay: _selectedDate.day,
        );
        rule = rule.copyWith(
          nextDue: rule.advance(_selectedDate),
          anchorDay: _selectedDate.day,
        );
        await RecurringRuleRepository.instance.createRule(rule);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Repeats ${_repeatFrequency!.label.toLowerCase()}, updated for future payments'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else if (_matchedRuleId != null) {
      // Frequency was removed / set to None on an existing recurring transaction
      await RecurringRuleRepository.instance.deleteRule(_matchedRuleId!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Removed recurring rule for upcoming payments'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    if (widget.transaction != null) {
      // Training Prompt logic
      if (widget.transaction!.smsId != null &&
          widget.transaction!.isExpense != _isExpense) {
        if (!mounted) return;
        final rule = await TransactionEditorDialogs.showTrainingDialog(
          context,
          description,
        );
        if (rule != null && rule.isNotEmpty) {
           if (!mounted) return;
           final settings = Provider.of<SettingsProvider>(context, listen: false);
           await settings.addCustomRule(rule, isExpense: _isExpense);
           try {
             await SmsService.reloadSmsContacts();
           } catch (_) {}
        }
      }

      // Category Training Prompt logic
      if (widget.transaction!.smsId != null &&
          _initialCategory != _category) {
        if (!mounted) return;
        final rule = await TransactionEditorDialogs.showCategoryTrainingDialog(
          context,
          description,
          _category,
        );
        if (rule != null && rule.isNotEmpty) {
          final db = TransactionRepository.instance;
          final defs = await db.getAllCategoryDefinitions();
          CategoryDefinition? targetDef;
          for (final d in defs) {
            if (d.name == _category) {
              targetDef = d;
              break;
            }
          }
          if (targetDef != null) {
            if (!targetDef.keywords.any((k) => k.toLowerCase() == rule.toLowerCase())) {
              final updatedKeywords = List<String>.from(targetDef.keywords)..add(rule.toLowerCase());
              await db.upsertCategoryDefinition(targetDef.copyWith(keywords: updatedKeywords));
              await TransactionCategory.reload();
              HybridLocalAiService().invalidateHistoryCache();
            }
          }
        }
      }
    }

    setState(() => _isLoading = false);
    if (mounted) {
      final navigator = Navigator.of(context);
      AppHaptics.mediumImpact();
      navigator.pop(true);
    }
  }

  Future<void> _deleteTransaction() async {
    if (widget.transaction == null) return;
    final txn = widget.transaction!;
    final isSmsTxn = txn.smsId != null && txn.smsId!.isNotEmpty;
    final decision = await TransactionEditorDialogs.showDeleteConfirmation(
      context,
      isSmsTxn: isSmsTxn,
    );
    final confirm = decision.confirmed;
    final blockSender = decision.blockSender;

    if (confirm) {
      final txnId = txn.id!;
      final desc = txn.description;
      setState(() => _isLoading = true);
      await TransactionRepository.instance.deleteTransaction(txnId);

      if (blockSender && txn.smsId != null) {
        try {
          final contacts = await TransactionRepository.instance.getAllSmsContacts();
          final smsIdLower = txn.smsId!.toLowerCase();
          final descLower = desc.toLowerCase();
          final bankSuffix = desc.contains(' – ')
              ? desc.split(' – ').last.trim().toLowerCase()
              : '';
          for (final c in contacts) {
            final matchesHashSender = smsIdLower.startsWith('hash_') &&
                c.senderIds.any((s) => smsIdLower.startsWith('hash_${s.toLowerCase()}_'));
            final matchesLabel = bankSuffix.isNotEmpty &&
                c.label?.trim().toLowerCase() == bankSuffix;
            final matchesDescSender = c.senderIds.any((s) {
              final sLower = s.trim().toLowerCase();
              if (sLower.length < 3 || RegExp(r'^\d+$').hasMatch(sLower)) return false;
              return RegExp(r'\b' + RegExp.escape(sLower) + r'\b').hasMatch(
                    bankSuffix.isNotEmpty ? bankSuffix : descLower,
                  );
            });
            if (matchesHashSender || matchesLabel || matchesDescSender) {
              await TransactionRepository.instance.setSmsContactBlocked(c.id, true);
            }
          }
          await SmsService.reloadSmsContacts();
        } catch (e) {
          debugPrint('Error blocking contact on delete: $e');
        }
      }

      setState(() => _isLoading = false);
      if (mounted) {
        final navigator = Navigator.of(context);
        AppHaptics.mediumImpact();
        navigator.pop(true);
        appScaffoldMessengerKey.currentState?.clearSnackBars();
        appScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(blockSender ? 'Deleted "$desc" and blocked sender' : 'Deleted "$desc"'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () async {
                await TransactionRepository.instance.restoreTransaction(txnId);
                final ctx = appScaffoldMessengerKey.currentContext;
                if (ctx != null && ctx.mounted) {
                  await Provider.of<FinancialManagerProvider>(ctx, listen: false)
                      .loadTransactions();
                }
              },
            ),
          ),
        );
      }
    }
  }

  static const _stopwords = {
    'debit', 'credit', 'payment', 'purchase', 'transfer', 'card', 'bank',
    'paid', 'sent', 'received', 'withdrawal', 'deposit', 'pos', 'atm',
    'online', 'charge', 'money', 'store', 'shop', 'order', 'total', 'bill',
    'lkr', 'usd', 'eur', 'gbp', 'inr', 'rs', 'at', 'to', 'for', 'from', 'in', 'the', 'a', 'an',
  };

  String? _extractCleanMerchantKeyword(String rawDesc) {
    var cleaned = rawDesc
        .replaceAll(RegExp(r'(?:Debit|Credit|Payment at|Purchase at|Transfer to|Received from)\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'[\d,]+\.?\d*'), '')
        .replaceAll(RegExp(r"[^A-Za-z0-9\s&'\-]"), ' ')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    if (cleaned.length < 3) return null;
    if (_stopwords.contains(cleaned.toLowerCase())) return null;
    return cleaned;
  }

  Future<void> _trainCategoryKeyword(String keyword, String category) async {
    final db = TransactionRepository.instance;
    final defs = await db.getAllCategoryDefinitions();
    CategoryDefinition? targetDef;
    for (final d in defs) {
      if (d.name == category) {
        targetDef = d;
        break;
      }
    }
    if (targetDef != null) {
      final updatedKeywords = List<String>.from(targetDef.keywords);
      if (!updatedKeywords.any((k) => k.toLowerCase() == keyword.toLowerCase())) {
        updatedKeywords.add(keyword);
        await db.upsertCategoryDefinition(targetDef.copyWith(keywords: updatedKeywords));
        await TransactionCategory.reload();
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      final updatedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDate.hour,
        _selectedDate.minute,
        _selectedDate.second,
        _selectedDate.millisecond,
      );
      if (updatedDate != _selectedDate) {
        AppHaptics.selectionClick();
        setState(() => _selectedDate = updatedDate);
      }
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDate),
    );
    if (picked != null) {
      final updatedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        picked.hour,
        picked.minute,
      );
      if (updatedDate != _selectedDate) {
        AppHaptics.selectionClick();
        setState(() => _selectedDate = updatedDate);
      }
    }
  }

  Future<void> _openCalculator() async {
    if (!mounted) return;
    final double? currentVal = double.tryParse(_amountController.text);
    final result = await AppBottomSheet.show<double>(
      context: context,
      padding: EdgeInsets.zero,
      child: CalculatorDialog(initialValue: currentVal),
    );

    if (result != null) {
      setState(() {
        _amountController.text =
            result.toStringAsFixed(2).replaceAll('.00', '');
      });
    }
  }

  Future<void> _refineDescriptionWithAi() async {
    final text = _descriptionController.text.trim();
    if (text.isEmpty && widget.transaction == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a description first or select a transaction.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isRefiningAi = true);

    try {
      final dummyTxn = widget.transaction ??
          TransactionModel(
            amount: double.tryParse(_amountController.text) ?? 0,
            description: text,
            date: _selectedDate,
            isExpense: _isExpense,
            category: _category,
          );

      final refined = await SmsService.refineSingleTransactionWithAi(dummyTxn);
      if (!mounted) return;

      if (refined != null) {
        AppHaptics.mediumImpact();
        setState(() {
          _descriptionController.text = refined.description;
          _category = refined.category;
        });
        messenger.clearSnackBars();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Refined title & category with Gemini Nano'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        messenger.clearSnackBars();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Gemini Nano unavailable on this device or could not refine text.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error refining transaction with AI: $e');
    } finally {
      if (mounted) {
        setState(() => _isRefiningAi = false);
      }
    }
  }

  Future<void> _showNewCategoryDialog() async {
    final def = await TransactionEditorDialogs.showNewCategoryDialog(context);
    if (def != null) {
      await TransactionRepository.instance.upsertCategoryDefinition(def);
      await TransactionCategory.reload();
      if (mounted) {
        setState(() => _category = def.name);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final settings = Provider.of<SettingsProvider>(context);
    final currency = settings.currencySymbol;

    return PopScope(
      canPop: !_isDirty && !_isLoading,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showDiscardConfirmation();
        if (shouldPop == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              ExpressiveSliverAppBar(
                titleText: widget.transaction == null
                    ? 'New Transaction'
                    : 'Edit Transaction',
                showBackButton: true,
                onBackPressed: () => Navigator.maybePop(context),
                actions: [
                  if (settings.isVoiceInputActive)
                    IconButton(
                      key: const ValueKey('transaction_editor_voice_button'),
                      icon: const Icon(Icons.mic_none_rounded),
                      tooltip: 'Voice Quick-Fill',
                      onPressed: () => _voiceQuickFillTransaction(currency),
                    ),
                  IconButton(
                    icon: const Icon(Icons.document_scanner_outlined),
                    tooltip: 'Scan Receipt',
                    onPressed: _scanReceiptIntoTransaction,
                  ),
                  if (widget.transaction != null)
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Delete transaction',
                      color: colorScheme.error,
                      onPressed: _deleteTransaction,
                    ),
                ],
            ),
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Transaction Type Segmented Button
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: true,
                          label: Text('Expense'),
                          icon: Icon(Icons.arrow_outward),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text('Income'),
                          icon: Icon(Icons.south_west),
                        ),
                      ],
                      selected: {_isExpense},
                      onSelectionChanged: (Set<bool> newSelection) {
                        AppHaptics.selectionClick();
                        setState(() {
                          _isExpense = newSelection.first;
                        });
                      },
                      style: ButtonStyle(
                        side: WidgetStateProperty.resolveWith<BorderSide>((states) {
                          return BorderSide(color: colorScheme.outline);
                        }),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Amount Field with Calculator
                    TextFormField(
                      controller: _amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: _isExpense ? colorScheme.error : colorScheme.tertiary,
                      ),
                      decoration: InputDecoration(
                        prefixText: '$currency ',
                        labelText: 'Amount',
                        hintText: '0.00',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppLayout.radiusL),
                        ),
                        suffixIcon: IconButton(
                          onPressed: _openCalculator,
                          icon: const Icon(Icons.calculate_outlined),
                          tooltip: 'Open Calculator',
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Description Field
                    TextFormField(
                      controller: _descriptionController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        hintText: 'e.g., Groceries, Rent',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppLayout.radiusL),
                        ),
                        prefixIcon: const Icon(Icons.description_outlined),
                        suffixIcon: settings.isAiActive
                            ? IconButton(
                                onPressed: _isRefiningAi ? null : _refineDescriptionWithAi,
                                icon: _isRefiningAi
                                    ? ExpressiveShapeMorphIndicator(
                                        size: 18,
                                        color: colorScheme.primary,
                                        semanticLabel: 'Refining description',
                                      )
                                    : const Icon(Icons.auto_awesome_rounded),
                                tooltip: 'Refine Title with AI',
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Category Picker
                    Row(
                      children: [
                        Text(
                          'Category',
                          style: textTheme.labelLarge
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            await AppRouter.push(context, const CategoryManagementScreen());
                            await TransactionCategory.reload();
                            if (!TransactionCategory.allNames.contains(_category)) {
                              _category = TransactionCategory.other;
                            }
                            setState(() {});
                          },
                          icon: const Icon(Icons.tune, size: 16),
                          label: const Text('Manage'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            textStyle: textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ...TransactionCategory.allNames.map((cat) {
                          final catColor = TransactionCategory.colorFor(cat);
                          final catIcon = TransactionCategory.iconFor(cat);
                          final selected = _category == cat;
                          return FilterChip(
                            showCheckmark: false,
                            avatar: Icon(
                              catIcon,
                              size: 16,
                              color: selected ? catColor : colorScheme.onSurfaceVariant,
                            ),
                            label: Text(cat),
                            selected: selected,
                            onSelected: (_) {
                              AppHaptics.selectionClick();
                              setState(() => _category = cat);
                            },
                            selectedColor: catColor.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: selected ? catColor : colorScheme.onSurfaceVariant,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                            ),
                            side: BorderSide(
                              color: selected ? catColor : colorScheme.outline.withValues(alpha: 0.5),
                              width: selected ? 1.5 : 0.5,
                            ),
                            shape: const StadiumBorder(),
                          );
                        }),
                        ActionChip(
                          avatar: Icon(Icons.add, size: 18, color: colorScheme.primary),
                          label: Text('New', style: TextStyle(color: colorScheme.primary)),
                          onPressed: _showNewCategoryDialog,
                          side: BorderSide(color: colorScheme.primary, width: 0.5),
                          shape: const StadiumBorder(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 3,
                      minLines: 1,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: 'Memo / Notes (optional)',
                        hintText: 'Receipt details, warranty info, or context...',
                        prefixIcon: const Icon(Icons.sticky_note_2_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppLayout.radiusL),
                        ),
                      ),
                    ),
                    if (_receiptImagePath != null) ...[
                      const SizedBox(height: 16),
                      AppCard(
                        padding: const EdgeInsets.all(10),
                        backgroundColor: colorScheme.surfaceContainerLow,
                        onTap: _openReceiptFullScreen,
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppLayout.radiusS),
                              child: Image.file(
                                File(_receiptImagePath!),
                                semanticLabel: 'Attached receipt thumbnail',
                                width: 56,
                                height: 56,
                                cacheWidth: 300,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox(
                                  width: 56,
                                  height: 56,
                                  child: Icon(Icons.receipt_long_outlined),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Attached Receipt',
                                    style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'Tap to inspect full resolution',
                                    style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove receipt',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _receiptImagePath = null),
                            ),
                          ],
                        ),
                      ),
                    ],
                    ListenableBuilder(
                      listenable: _descriptionController,
                      builder: (context, _) {
                        final isAiActive = context.select<SettingsProvider, bool>((s) => s.isAiActive);
                        final descText = _descriptionController.text.trim();
                        final candidate = _extractCleanMerchantKeyword(descText);
                        final showMerchantRuleChip = candidate != null && candidate.isNotEmpty;
                        final showAiLearningFeedback = isAiActive &&
                            (widget.transaction != null || descText.length >= 3) &&
                            _category != TransactionCategory.other &&
                            _category.toLowerCase() != 'other';

                        if (!showMerchantRuleChip && !showAiLearningFeedback) {
                          return const SizedBox.shrink();
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showMerchantRuleChip)
                              Padding(
                                padding: const EdgeInsets.only(top: AppLayout.spaceS + 2),
                                child: ActionChip(
                                  avatar: const Icon(Icons.auto_awesome, size: 16, color: Colors.amber),
                                  label: Text(
                                    'Always categorize "$candidate" as $_category',
                                    style: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  backgroundColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                                  side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
                                  shape: const StadiumBorder(),
                                  onPressed: () async {
                                    final messenger = ScaffoldMessenger.of(context);
                                    AppHaptics.selectionClick();
                                    await _trainCategoryKeyword(candidate, _category);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Future SMS matching "$candidate" will be categorized as "$_category"'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            if (showAiLearningFeedback)
                              Padding(
                                padding: const EdgeInsets.only(top: AppLayout.spaceS),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppLayout.spaceM,
                                    vertical: AppLayout.spaceS,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: colorScheme.surfaceContainerLow,
                                    shape: StadiumBorder(
                                      side: BorderSide(
                                        color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.auto_awesome_outlined,
                                        size: 14,
                                        color: colorScheme.primary,
                                      ),
                                      const SizedBox(width: AppLayout.spaceS),
                                      Flexible(
                                        child: Text(
                                          'On-device AI will remember $_category for future transactions from this merchant.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (Provider.of<SettingsProvider>(context, listen: false).enableSavingsVault) ...[
                      // Account Bucket (Daily Operating vs. Savings Vault)
                      Text(
                        'Account Bucket',
                        style: textTheme.labelLarge
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: AccountType.daily,
                            label: Text(settings.account1Name),
                            icon: const Icon(Icons.credit_card_outlined),
                          ),
                          ButtonSegment(
                            value: AccountType.savings,
                            label: Text(settings.account2Name),
                            icon: const Icon(Icons.account_balance_outlined),
                          ),
                        ],
                        selected: {_account},
                        onSelectionChanged: (selected) {
                          AppHaptics.selectionClick();
                          setState(() => _account = selected.first);
                        },
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Date & Time Pickers
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(AppLayout.radiusL),
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Date',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(AppLayout.radiusL),
                                ),
                                prefixIcon: const Icon(Icons.calendar_today_outlined),
                                enabled: false,
                              ),
                              child: Text(
                                DateFormat.yMMMd().format(_selectedDate),
                                style: TextStyle(
                                  fontSize: 15,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: InkWell(
                            onTap: _pickTime,
                            borderRadius: BorderRadius.circular(AppLayout.radiusL),
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Time',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(AppLayout.radiusL),
                                ),
                                prefixIcon: const Icon(Icons.access_time_rounded),
                                enabled: false,
                              ),
                              child: Text(
                                DateFormat.jm().format(_selectedDate),
                                style: TextStyle(
                                  fontSize: 15,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Repeat picker
                    if (settings.enableRecurringRules) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Repeat',
                        style: textTheme.labelLarge
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<RecurringFrequency?>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: null, label: Text('Once')),
                          ButtonSegment(
                              value: RecurringFrequency.daily, label: Text('Daily')),
                          ButtonSegment(
                              value: RecurringFrequency.weekly, label: Text('Weekly')),
                          ButtonSegment(
                              value: RecurringFrequency.monthly,
                              label: Text('Monthly')),
                        ],
                        selected: {_repeatFrequency},
                        onSelectionChanged: (selection) {
                          AppHaptics.selectionClick();
                          setState(() => _repeatFrequency = selection.first);
                        },
                      ),
                      if (_repeatFrequency != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'This will be added automatically every '
                          '${_repeatFrequency!.unitName} '
                          'starting from the date above.',
                          style: textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ],

                    if (settings.showSplitBills && (_isExpense || _linkedSplitBill != null)) ...[
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final title = _descriptionController.text.trim();
                          final amount = double.tryParse(_amountController.text.trim());
                          await AppRouter.push(context, SplitBillEditorScreen(
                                existingBill: _linkedSplitBill,
                                prelinkedTransactionId: widget.transaction?.id,
                                initialTitle: title.isNotEmpty ? title : null,
                                initialAmount: amount,
                                initialDate: _selectedDate,
                              ));
                          if (mounted) {
                            await _checkExistingSplitBill();
                          }
                        },
                        icon: Icon(_linkedSplitBill != null ? Icons.pie_chart_rounded : Icons.pie_chart_outline_rounded),
                        label: Text(_linkedSplitBill != null ? 'View / Edit Split Bill (${_linkedSplitBill!.participants.length} people)' : 'Split This Bill with Friends'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppLayout.radiusM),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: AppLayout.spaceL),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _isLoading
            ? Material(
                color: colorScheme.surfaceContainerLow,
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
                      child: Padding(
                        padding: const EdgeInsets.all(AppLayout.spaceM),
                        child: Row(
                          children: [
                            IconButton.filledTonal(
                              tooltip: 'Categories',
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              icon: Icon(Icons.category_outlined, color: colorScheme.onSecondaryContainer, size: 20),
                              onPressed: null,
                            ),
                            const SizedBox(width: AppLayout.spaceS),
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: FilledButton.icon(
                                  onPressed: null,
                                  icon: ExpressiveShapeMorphIndicator(
                                    size: 18,
                                    color: colorScheme.onSurface.withValues(alpha: 0.38),
                                    semanticLabel: 'Saving transaction',
                                  ),
                                  label: Text(
                                    widget.transaction == null ? 'Saving...' : 'Updating...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
              )
            : EditorBottomActionBar(
                icon: Icons.save_outlined,
                label: widget.transaction == null ? 'Save Transaction' : 'Update Transaction',
                onPressed: _saveTransaction,
                leadingAction: IconButton.filledTonal(
                  tooltip: 'Categories',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Icon(Icons.category_outlined, color: colorScheme.onSecondaryContainer, size: 20),
                  onPressed: () {
                    AppRouter.push(context, const CategoryManagementScreen());
                  },
                ),
              ),
      ),
    );
  }
}
