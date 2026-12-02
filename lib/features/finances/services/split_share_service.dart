import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/services/app_share_helper.dart';
import '../data/models/split_bill_model.dart';
import 'debt_simplifier_service.dart';

import '../../../screens/app_lock_screen.dart';

class SplitShareService {
  static String formatBillSummary(
    SplitBillModel bill, {
    String currencySymbol = 'Rs.',
    String? defaultPaymentInfo,
  }) {
    final dateFormat = DateFormat('MMM d, yyyy');
    final formattedDate = dateFormat.format(bill.date);
    final groupHeader = bill.groupTag != null && bill.groupTag!.isNotEmpty ? ' (${bill.groupTag})' : '';

    final buffer = StringBuffer();
    buffer.writeln('🧾 ${bill.title}$groupHeader');
    buffer.writeln('🗓️ $formattedDate • Total: $currencySymbol ${bill.totalAmount.toStringAsFixed(2).replaceAll('.00', '')}');
    buffer.writeln('');

    if (bill.isPayerUser) {
      buffer.writeln('• ${bill.payerName} (Paid for bill): $currencySymbol ${bill.userShare.toStringAsFixed(2).replaceAll('.00', '')} ✅');
      for (final p in bill.participants) {
        if (p.contactName.trim().toLowerCase() != 'you') {
          final statusIcon = p.hasPaid ? '✅ Paid' : '⏳ Pending';
          buffer.writeln('• ${p.contactName}: $currencySymbol ${p.shareAmount.toStringAsFixed(2).replaceAll('.00', '')} $statusIcon');
        }
      }
    } else {
      buffer.writeln('• ${bill.payerName} (Paid for bill) ✅');
      for (final p in bill.participants) {
        if (p.contactName.trim().toLowerCase() == bill.payerName.trim().toLowerCase()) {
          continue;
        }
        final statusIcon = p.hasPaid ? '✅ Paid' : '⏳ Pending';
        buffer.writeln('• ${p.contactName}: $currencySymbol ${p.shareAmount.toStringAsFixed(2).replaceAll('.00', '')} $statusIcon');
      }
    }

    if (bill.isPayerUser && defaultPaymentInfo != null && defaultPaymentInfo.trim().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('💳 Payment Details:');
      buffer.writeln(defaultPaymentInfo.trim());
    }

    return buffer.toString().trim();
  }

  static String formatPersonReminder({
    required String contactName,
    required String billTitle,
    required double shareAmount,
    String currencySymbol = 'Rs.',
    String? defaultPaymentInfo,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('👋 Hey $contactName,');
    buffer.writeln('Your share for "$billTitle" is $currencySymbol ${shareAmount.toStringAsFixed(2).replaceAll('.00', '')}.');
    
    if (defaultPaymentInfo != null && defaultPaymentInfo.trim().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('💳 Send to:');
      buffer.writeln(defaultPaymentInfo.trim());
    }
    return buffer.toString().trim();
  }

  static String formatPersonPendingStatement({
    required String contactName,
    required List<SplitBillModel> openBills,
    required double totalAmount,
    String currencySymbol = 'Rs.',
    String? defaultPaymentInfo,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('👋 Hey $contactName,');
    final formattedTotal = totalAmount.abs().toStringAsFixed(2).replaceAll('.00', '');
    final directionSign = totalAmount >= 0 ? '+' : '-';
    buffer.writeln('Here is a summary of our shared balance:');
    buffer.writeln('💰 Total Balance: $directionSign$currencySymbol $formattedTotal (${totalAmount >= 0 ? "Please send" : "I will pay"})');

    if (openBills.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📋 Pending Bills:');
      final dateFormat = DateFormat('MMM d, yyyy');
      for (final bill in openBills) {
        final dateStr = dateFormat.format(bill.date);
        if (bill.isPayerUser) {
          final p = bill.participants.where((part) =>
              part.contactName.trim().toLowerCase() == contactName.trim().toLowerCase() && !part.hasPaid).firstOrNull;
          if (p != null) {
            final shareStr = p.shareAmount.toStringAsFixed(2).replaceAll('.00', '');
            buffer.writeln('• ${bill.title} ($dateStr): +$currencySymbol $shareStr (Owes you)');
          }
        } else {
          final shareStr = bill.userShare.toStringAsFixed(2).replaceAll('.00', '');
          buffer.writeln('• ${bill.title} ($dateStr): -$currencySymbol $shareStr (You owe $contactName)');
        }
      }
    }

    if (totalAmount > 0 && defaultPaymentInfo != null && defaultPaymentInfo.trim().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('💳 Send to:');
      buffer.writeln(defaultPaymentInfo.trim());
    }

    return buffer.toString().trim();
  }

  static Future<void> shareToWhatsAppOrSystem(
    SplitBillModel bill, {
    String currencySymbol = 'Rs.',
    String? defaultPaymentInfo,
    BuildContext? context,
  }) async {
    final text = formatBillSummary(
      bill,
      currencySymbol: currencySymbol,
      defaultPaymentInfo: defaultPaymentInfo,
    );
    await AppLockScreen.withLockIgnored(
      () => Share.share(
        text,
        subject: 'Split Bill: ${bill.title}',
        sharePositionOrigin: AppShareHelper.shareOriginFromContext(context),
      ),
    );
  }

  static Future<void> shareText(String text, {String? subject, BuildContext? context}) async {
    await AppLockScreen.withLockIgnored(
      () => Share.share(
        text,
        subject: subject,
        sharePositionOrigin: AppShareHelper.shareOriginFromContext(context),
      ),
    );
  }

  static Future<void> copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }

  static String formatGroupSettlementMessage(
    String groupTag,
    List<SimplifiedTransfer> transfers, {
    String currencySymbol = 'Rs.',
  }) {
    final buffer = StringBuffer();
    buffer.writeln('🤝 Simplified Settlement Plan — $groupTag');
    buffer.writeln('');
    if (transfers.isEmpty) {
      buffer.writeln('All balances are settled! ✅');
    } else {
      for (final t in transfers) {
        final formatted = t.amount.toStringAsFixed(2).replaceAll('.00', '');
        buffer.writeln('• ${t.from} → ${t.to}: $currencySymbol $formatted');
      }
    }
    return buffer.toString().trim();
  }
}
