import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/app_haptics.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../core/ui/expressive_floating_toolbar.dart';
import '../../../settings/providers/settings_provider.dart';
import '../../providers/split_bill_provider.dart';
import '../../services/split_share_service.dart';

/// Contextual floating action toolbar rendered during Split Bills multi-selection mode.
class SplitBillsFloatingToolbar extends StatelessWidget {
  final VoidCallback? onActionCompleted;

  const SplitBillsFloatingToolbar({super.key, this.onActionCompleted});

  Future<void> _bulkShareReminders(
    BuildContext context,
    SplitBillProvider splitProvider,
  ) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final currency = settings.currencySymbol;
    final selectedIds = splitProvider.selectedBillIds;
    final selectedBills = splitProvider.bills
        .where((b) => selectedIds.contains(b.id))
        .toList();
    if (selectedBills.isEmpty) return;

    AppHaptics.selectionClick();
    for (final bill in selectedBills) {
      if (!bill.isFullySettled && context.mounted) {
        await SplitShareService.shareToWhatsAppOrSystem(
          bill,
          defaultPaymentInfo: settings.defaultPaymentInfo,
          currencySymbol: currency,
        );
      }
    }
    splitProvider.clearSelection();
    onActionCompleted?.call();
  }

  Future<void> _bulkDeleteBills(
    BuildContext context,
    SplitBillProvider splitProvider,
  ) async {
    final count = splitProvider.selectedCount;
    if (count == 0) return;

    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete $count Split Bill${count == 1 ? "" : "s"}?',
      message: 'Are you sure you want to delete the selected split bills?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final idsToDelete = List<String>.from(splitProvider.selectedBillIds);
    final undoSnackBar = AppSnackBar.build(
      context,
      message: 'Deleted $count split bill${count == 1 ? "" : "s"}',
      type: SnackBarType.info,
      icon: Icons.delete_outline_rounded,
      action: SnackBarAction(
        label: 'UNDO',
        onPressed: () async {
          for (final id in idsToDelete) {
            await splitProvider.restoreBill(id);
          }
          onActionCompleted?.call();
        },
      ),
    );

    AppHaptics.mediumImpact();
    for (final id in idsToDelete) {
      await splitProvider.deleteBill(id);
    }
    splitProvider.clearSelection();
    onActionCompleted?.call();

    messenger.clearSnackBars();
    messenger.showSnackBar(undoSnackBar);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final splitProvider = context.watch<SplitBillProvider>();

    if (!splitProvider.isSelectionMode) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Center(
        child: ExpressiveFloatingToolbar(
          key: const ValueKey('split_bills_selection_toolbar'),
          isVibrant: true,
          mainAxisSize: MainAxisSize.min,
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
          children: [
            ExpressiveFloatingToolbar.labeledActionButton(
              icon: Icons.share_rounded,
              label: 'Remind',
              color: colorScheme.primary,
              onPressed: () => _bulkShareReminders(context, splitProvider),
            ),
            ExpressiveFloatingToolbar.spacer(),
            ExpressiveFloatingToolbar.labeledActionButton(
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              color: colorScheme.error,
              onPressed: () => _bulkDeleteBills(context, splitProvider),
            ),
          ],
        ),
      ),
    );
  }
}
