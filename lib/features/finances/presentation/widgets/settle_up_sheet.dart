import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../data/category_constants.dart';
import '../../../../data/transaction_model.dart';
import '../../data/models/split_bill_model.dart';
import '../../data/transaction_repository.dart';
import '../../providers/financial_manager_provider.dart';
import '../../providers/split_bill_provider.dart';
import '../../services/split_share_service.dart';
import '../../../settings/providers/settings_provider.dart';
import '../screens/financial_manager_screen.dart';

class SettleUpSheet extends StatefulWidget {
  final String contactName;
  final double netAmount;
  final SplitBillModel? specificBill;
  final SplitParticipantModel? specificParticipant;

  const SettleUpSheet({
    super.key,
    required this.contactName,
    required this.netAmount,
    this.specificBill,
    this.specificParticipant,
  });

  static Future<void> show(
    BuildContext context, {
    required String contactName,
    required double netAmount,
    SplitBillModel? specificBill,
    SplitParticipantModel? specificParticipant,
  }) async {
    await AppBottomSheet.show<void>(
      context: context,
      title: 'Settle Up with $contactName',
      child: SettleUpSheet(
        contactName: contactName,
        netAmount: netAmount,
        specificBill: specificBill,
        specificParticipant: specificParticipant,
      ),
    );
  }

  @override
  State<SettleUpSheet> createState() => _SettleUpSheetState();
}

class _SettleUpSheetState extends State<SettleUpSheet> {
  bool _recordInLedger = true;
  bool _isProcessing = false;
  bool _isSettledSuccess = false;
  late TextEditingController _amountController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.netAmount.abs().toStringAsFixed(2).replaceAll('.00', ''),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    final successColor = semantic?.success ?? colorScheme.primary;
    final debtColor = colorScheme.error;
    final currency = context.select<SettingsProvider, String>((s) => s.currencySymbol);

    final isContactOwingUser = widget.netAmount >= 0;
    final absAmount = widget.netAmount.abs();
    final cardAccentColor = isContactOwingUser ? successColor : debtColor;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceM, vertical: AppLayout.spaceS),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppLayout.spaceL),
            backgroundColor: cardAccentColor.withValues(alpha: 0.12),
            border: BorderSide(
              color: cardAccentColor.withValues(alpha: 0.35),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: cardAccentColor.withValues(alpha: 0.2),
                  child: Icon(
                    isContactOwingUser ? Icons.call_received_rounded : Icons.call_made_rounded,
                    size: 28,
                    color: cardAccentColor,
                  ),
                ),
                const SizedBox(height: AppLayout.spaceM),
                Text(
                  isContactOwingUser
                      ? '${widget.contactName} pays you'
                      : 'You pay ${widget.contactName}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppLayout.spaceXS),
                Text(
                  AppFormatters.formatSmartAmount(context, absAmount, currency: currency),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: cardAccentColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: AppLayout.spaceS),
                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    labelText: 'Settlement Amount ($currency)',
                    isDense: true,
                    suffixIcon: TextButton(
                      onPressed: () {
                        _amountController.text =
                            absAmount.toStringAsFixed(2).replaceAll('.00', '');
                      },
                      child: const Text('Full'),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                    ),
                  ),
                ),
                if (widget.specificBill != null) ...[
                  const SizedBox(height: AppLayout.spaceXS),
                  Text(
                    'For: ${widget.specificBill!.title}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppLayout.spaceM),
          if (widget.specificBill != null &&
              !widget.specificBill!.isPayerUser &&
              widget.specificParticipant != null &&
              widget.specificParticipant!.contactName.trim().toLowerCase() != 'you') ...[
            Container(
              padding: const EdgeInsets.all(AppLayout.spaceS),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppLayout.radiusS),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Settlement between ${widget.contactName} and ${widget.specificBill!.payerName}. Recorded in Split tab only (no personal ledger entry).',
                      style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            CheckboxListTile(
              value: _recordInLedger,
              onChanged: (val) => setState(() => _recordInLedger = val ?? false),
              title: Text(
                isContactOwingUser
                    ? 'Record as Income in Daily Operating Account'
                    : 'Record as Expense in Daily Operating Account',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
              subtitle: Text(
                isContactOwingUser
                    ? 'Adds a +$currency ${absAmount.toStringAsFixed(2).replaceAll('.00', '')} deposit entry to your ledger'
                    : 'Adds a -$currency ${absAmount.toStringAsFixed(2).replaceAll('.00', '')} payment entry to your ledger',
                style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
          ],
          const SizedBox(height: AppLayout.spaceM),
          if (widget.netAmount > 0) ...[
            OutlinedButton.icon(
              onPressed: _isProcessing
                  ? null
                  : () async {
                      final settings = Provider.of<SettingsProvider>(context, listen: false);
                      final splitProvider = Provider.of<SplitBillProvider>(context, listen: false);
                      final String reminder;
                      if (widget.specificBill != null) {
                        reminder = SplitShareService.formatPersonReminder(
                          contactName: widget.contactName,
                          billTitle: widget.specificBill!.title,
                          shareAmount: widget.netAmount,
                          currencySymbol: settings.currencySymbol,
                          defaultPaymentInfo: settings.defaultPaymentInfo,
                        );
                      } else {
                        final openBills = splitProvider.bills.where((b) {
                          if (b.isFullySettled) return false;
                          if (b.isPayerUser) {
                            return b.participants.any((p) =>
                                p.contactName.trim().toLowerCase() == widget.contactName.trim().toLowerCase() && !p.hasPaid);
                          } else {
                            return b.payerName.trim().toLowerCase() == widget.contactName.trim().toLowerCase() && !b.isUserSharePaid;
                          }
                        }).toList();
                        reminder = SplitShareService.formatPersonPendingStatement(
                          contactName: widget.contactName,
                          openBills: openBills,
                          totalAmount: widget.netAmount,
                          currencySymbol: settings.currencySymbol,
                          defaultPaymentInfo: settings.defaultPaymentInfo,
                        );
                      }
                      await SplitShareService.shareText(reminder, subject: 'Split Bill Reminder');
                    },
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Send WhatsApp Reminder'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppLayout.radiusM)),
              ),
            ),
            const SizedBox(height: AppLayout.spaceS),
          ],
          FilledButton.icon(
            onPressed: (_isProcessing || _isSettledSuccess) ? null : _confirmSettleUp,
            icon: AnimatedSwitcher(
              duration: AppLayout.shouldReduceMotion(context)
                  ? Duration.zero
                  : AppLayout.animFast,
              transitionBuilder: (child, animation) =>
                  AppLayout.scaleFadeTransitionBuilder(
                child,
                animation,
                reduceMotion: AppLayout.shouldReduceMotion(context),
              ),
              child: _isSettledSuccess
                  ? Icon(
                      Icons.check_circle_rounded,
                      key: const ValueKey('settled_icon'),
                      color: colorScheme.onPrimary,
                    )
                  : _isProcessing
                      ? ExpressiveShapeMorphIndicator(
                          key: const ValueKey('processing_icon'),
                          size: 18,
                          color: colorScheme.onPrimary,
                          semanticLabel: 'Settling',
                        )
                      : const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('default_icon'),
                        ),
            ),
            label: AnimatedSwitcher(
              duration: AppLayout.shouldReduceMotion(context)
                  ? Duration.zero
                  : AppLayout.animFast,
              transitionBuilder: (child, animation) =>
                  AppLayout.scaleFadeTransitionBuilder(
                child,
                animation,
                reduceMotion: AppLayout.shouldReduceMotion(context),
              ),
              child: Text(
                _isSettledSuccess
                    ? 'All Settled Up!'
                    : (_isProcessing ? 'Settling...' : 'Confirm Settle Up'),
                key: ValueKey(_isSettledSuccess ? 'settled' : (_isProcessing ? 'processing' : 'default')),
              ),
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: _isSettledSuccess ? successColor : null,
              foregroundColor: _isSettledSuccess ? colorScheme.onPrimary : null,
              disabledBackgroundColor: _isSettledSuccess
                  ? successColor
                  : (_isProcessing
                      ? colorScheme.primary.withValues(alpha: 0.85)
                      : null),
              disabledForegroundColor:
                  (_isSettledSuccess || _isProcessing) ? colorScheme.onPrimary : null,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppLayout.radiusM)),
            ),
          ),
          const SizedBox(height: AppLayout.spaceS),
        ],
      ),
    );
  }

  Future<void> _confirmSettleUp() async {
    final splitProvider = Provider.of<SplitBillProvider>(context, listen: false);
    final fmProvider = Provider.of<FinancialManagerProvider>(context, listen: false);
    setState(() => _isProcessing = true);
    AppHaptics.mediumImpact();

    try {
      final isContactOwingUser = widget.netAmount >= 0;
      final fullAbsAmount = widget.netAmount.abs();
      final parsedInput = double.tryParse(_amountController.text.trim());
      if (parsedInput == null || parsedInput <= 0 || parsedInput > fullAbsAmount + 0.01) {
        setState(() => _isProcessing = false);
        if (mounted) {
          AppSnackBar.showWarning(
            context,
            message: 'Enter a valid amount up to the balance due.',
          );
        }
        return;
      }
      final absAmount = parsedInput.clamp(0.0, fullAbsAmount).toDouble();
      final isPartial = (fullAbsAmount - absAmount) > 0.01;

      // 1. Optionally record in Daily Financial Ledger first (only if involving user) to obtain createdTxId
      final isFriendSettlingWithFriend = widget.specificBill != null &&
          !widget.specificBill!.isPayerUser &&
          widget.specificParticipant != null &&
          widget.specificParticipant!.contactName.trim().toLowerCase() != 'you';

      int? createdTxId;
      if (!isFriendSettlingWithFriend && _recordInLedger && absAmount > 0 && mounted) {
        final txRepo = TransactionRepository.instance;
        final description = widget.specificBill != null
            ? (isContactOwingUser
                ? '${widget.contactName} • ${widget.specificBill!.title} (Split settlement)'
                : 'Paid ${widget.contactName} • ${widget.specificBill!.title} (Split settlement)')
            : (isContactOwingUser
                ? '${widget.contactName} - Split settlement'
                : 'Paid ${widget.contactName} - Split settlement');
        
        final newTx = TransactionModel(
          amount: absAmount,
          description: description,
          date: DateTime.now(),
          isExpense: !isContactOwingUser, // false if income, true if expense
          category: isContactOwingUser ? CategoryConstants.deposit : CategoryConstants.other,
          account: AccountType.daily,
        );

        final createdTx = await txRepo.createTransaction(newTx);
        createdTxId = createdTx.id;
        FinancialManagerScreen.refreshNotifier.value++;

        // Notify Financial Manager Provider if present
        try {
          await fmProvider.loadTransactions();
        } catch (_) {}
      }

      // 2. Settle in Split Module linking the createdTxId
      if (isPartial) {
        await splitProvider.recordPartialSettlement(
          widget.contactName,
          absAmount,
          specificBill: widget.specificBill,
          specificParticipant: widget.specificParticipant,
          settlementTransactionId: createdTxId,
        );
      } else if (widget.specificParticipant != null) {
        await splitProvider.toggleParticipantPaid(
          widget.specificParticipant!.id,
          true,
          settlementTransactionId: createdTxId,
        );
      } else if (widget.specificBill != null && !widget.specificBill!.isPayerUser) {
        await splitProvider.toggleUserShareForBill(
          widget.specificBill!.id,
          true,
          settlementTransactionId: createdTxId,
        );
      } else {
        await splitProvider.settleAllForContact(
          widget.contactName,
          settlementTransactionId: createdTxId,
        );
      }

      if (mounted) {
        final settings = Provider.of<SettingsProvider?>(context, listen: false);
        final showDelight = settings?.showMilestoneDelight ?? true;

        if (showDelight) {
          setState(() {
            _isProcessing = false;
            _isSettledSuccess = true;
          });
          AppHaptics.heavyImpact();
          await Future.delayed(AppLayout.animTrustBeat);
        }

        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          final snackBar = AppSnackBar.build(
            context,
            message: 'Settled with ${widget.contactName} successfully.',
            icon: Icons.check_circle_outline_rounded,
            type: SnackBarType.success,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () async {
                if (widget.specificParticipant != null) {
                  final removedTx = await splitProvider.toggleParticipantPaid(widget.specificParticipant!.id, false);
                  if (removedTx == null && createdTxId != null) {
                    await TransactionRepository.instance.deleteTransaction(createdTxId);
                  }
                } else if (widget.specificBill != null && !widget.specificBill!.isPayerUser) {
                  final removedTx = await splitProvider.toggleUserShareForBill(widget.specificBill!.id, false);
                  if (removedTx == null && createdTxId != null) {
                    await TransactionRepository.instance.deleteTransaction(createdTxId);
                  }
                } else {
                  final removedTxIds = await splitProvider.unsettleAllForContact(widget.contactName);
                  if (removedTxIds.isEmpty && createdTxId != null) {
                    await TransactionRepository.instance.deleteTransaction(createdTxId);
                  }
                }
                FinancialManagerScreen.refreshNotifier.value++;
                try {
                  await fmProvider.loadTransactions();
                } catch (_) {}
              },
            ),
          );
          Navigator.of(context).pop();
          messenger.clearSnackBars();
          messenger.showSnackBar(snackBar);
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          message: 'Failed to settle: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}
