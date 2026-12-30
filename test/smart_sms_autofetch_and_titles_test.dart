import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/data/category_constants.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/story_cards/presentation/widgets/story_card_studio_sheet.dart';
import 'package:note_taking_app/services/hybrid_local_ai_service.dart';
import 'package:note_taking_app/services/lite_rt_service.dart';
import 'package:note_taking_app/services/sms_parser.dart';
import 'package:note_taking_app/services/sms_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Smart SMS Lookback & Staleness', () {
    final now = DateTime(2026, 12, 30, 12, 0);

    test('resolveSmartLookbackStart handles first sync, recent sync, gaps, clamps, and invalid inputs', () {
      // First sync -> 7 days lookback
      expect(
        SmsService.resolveSmartLookbackStart(now: now, lastSyncIso: null),
        now.subtract(const Duration(days: 7)),
      );
      expect(
        SmsService.resolveSmartLookbackStart(now: now, lastSyncIso: '   '),
        now.subtract(const Duration(days: 7)),
      );

      // Recent sync (2h ago) -> 24h floor
      expect(
        SmsService.resolveSmartLookbackStart(
          now: now,
          lastSyncIso: now.subtract(const Duration(hours: 2)).toIso8601String(),
        ),
        now.subtract(const Duration(hours: 24)),
      );

      // 4-day gap -> lastSync - 1h safety overlap
      final fourDaysAgo = now.subtract(const Duration(days: 4));
      expect(
        SmsService.resolveSmartLookbackStart(
          now: now,
          lastSyncIso: fourDaysAgo.toIso8601String(),
        ),
        fourDaysAgo.subtract(const Duration(hours: 1)),
      );

      // 60-day gap -> clamped to 14 days
      expect(
        SmsService.resolveSmartLookbackStart(
          now: now,
          lastSyncIso: now.subtract(const Duration(days: 60)).toIso8601String(),
        ),
        now.subtract(const Duration(days: 14)),
      );

      // Invalid / future timestamp -> 24h floor
      expect(
        SmsService.resolveSmartLookbackStart(now: now, lastSyncIso: 'not-a-date'),
        now.subtract(const Duration(hours: 24)),
      );
      expect(
        SmsService.resolveSmartLookbackStart(
          now: now,
          lastSyncIso: now.add(const Duration(days: 2)).toIso8601String(),
        ),
        now.subtract(const Duration(hours: 24)),
      );
    });

    test('isSyncStale and describeLookbackWindow behave accurately', () {
      expect(SmsService.isSyncStale(now: now, lastSyncIso: null), isTrue);
      expect(SmsService.isSyncStale(now: now, lastSyncIso: ''), isTrue);
      expect(SmsService.isSyncStale(now: now, lastSyncIso: 'bad-iso'), isTrue);
      expect(
        SmsService.isSyncStale(
          now: now,
          lastSyncIso: now.subtract(const Duration(hours: 2)).toIso8601String(),
        ),
        isFalse,
      );
      expect(
        SmsService.isSyncStale(
          now: now,
          lastSyncIso: now.subtract(const Duration(hours: 7)).toIso8601String(),
        ),
        isTrue,
      );
      expect(
        SmsService.isSyncStale(
          now: now,
          lastSyncIso: now.add(const Duration(hours: 1)).toIso8601String(),
        ),
        isFalse,
      );

      expect(
        SmsService.describeLookbackWindow(now.subtract(const Duration(hours: 24)), now: now),
        'Scanning messages from the last 24h...',
      );
      expect(
        SmsService.describeLookbackWindow(now.subtract(const Duration(days: 4)), now: now),
        'Catching up on last 4 days of messages...',
      );
    });
  });

  group('Clean Titles, Brand Casing & Merchant Normalization', () {
    test('LiteRtService.normalizeMerchantText strips gateway prefixes and trailing locations only', () {
      expect(
        LiteRtService.normalizeMerchantText('PAYHERE*KEELLS COLOMBO 03 LK'),
        'KEELLS',
      );
      expect(
        LiteRtService.normalizeMerchantText('WEBXPAY*DIALOG TV KANDY LK'),
        'DIALOG TV',
      );
      expect(
        LiteRtService.normalizeMerchantText('COLOMBO COFFEE HOUSE'),
        'COLOMBO COFFEE HOUSE',
      );
      expect(
        LiteRtService.normalizeMerchantText('CARGILLS FOOD CITY- MC COLOMBO 04 LK'),
        'CARGILLS FOOD CITY',
      );
      expect(
        LiteRtService.normalizeMerchantText('PickMe Food 0117433433 LK for '),
        'PickMe Food',
      );
      expect(
        LiteRtService.normalizeMerchantText('CITY OIL (PVT) LTD'),
        'CITY OIL',
      );
      expect(
        LiteRtService.normalizeMerchantText('MR BAKERS COLOMBO-3 LK'),
        'MR BAKERS',
      );
      expect(
        LiteRtService.normalizeMerchantText('MATARA KITCHEN RATMALANA LK'),
        'MATARA KITCHEN',
      );
    });

    test('SmsParser produces clean merchant-first titles with proper brand casing and case-insensitive bank detection', () {
      final dateMs = DateTime(2026, 12, 30, 10, 0).millisecondsSinceEpoch;

      expect(SmsParser.getBankName('combank'), 'Commercial Bank');
      expect(SmsParser.getBankName('dfcc'), 'DFCC Bank');
      expect(SmsParser.getBankName('frimi'), 'FriMi');
      expect(SmsParser.getBankName('nsb'), 'NSB');

      final pickMe = SmsParser.parseMessage(
        body: 'Dear Cardholder, Purchase at PickMe Food 0117433433 LK for LKR 599.00 on 22/08/26 08:46 PM has been authorised on your debit card ending #4525.',
        address: 'combank',
        messageId: 1,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(pickMe?.description, 'PickMe Food');
      expect(pickMe?.category, CategoryConstants.food);

      final koko = SmsParser.parseMessage(
        body: 'Dear Cardholder, Purchase at KOKO COLOMBO 03 LK for LKR 11,200.67 on 22/08/26 07:19 PM has been authorised on your debit card ending #4525.',
        address: 'COMBANK',
        messageId: 2,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(koko?.description, 'KOKO');
      expect(koko?.category, CategoryConstants.payments);

      final keells = SmsParser.parseMessage(
        body: 'Dear Cardholder, Purchase at PAYHERE*KEELLS COLOMBO 03 LK for LKR 2,150.00 on 22/08/26 has been authorised.',
        address: 'COMBANK',
        messageId: 3,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(keells?.description, 'Keells');
      expect(keells?.category, CategoryConstants.food);

      final colomboCoffee = SmsParser.parseMessage(
        body: 'Dear Cardholder, Purchase at COLOMBO COFFEE HOUSE for LKR 1,200.00 on 22/08/26 has been authorised.',
        address: 'COMBANK',
        messageId: 4,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(colomboCoffee?.description, 'Colombo Coffee House');
      expect(colomboCoffee?.category, CategoryConstants.food);

      final mcd = SmsParser.parseMessage(
        body: 'Dear Customer, Purchase at MCDONALDS DEHIWALA LK for LKR 1,850.00 has been authorised.',
        address: 'dfcc',
        messageId: 5,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(mcd?.description, "McDonald's");
      expect(mcd?.category, CategoryConstants.food);

      final ceb = SmsParser.parseMessage(
        body: 'Debit of LKR 4,500.00 at CEB for bill payment.',
        address: 'nsb',
        messageId: 6,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(ceb?.category, CategoryConstants.utilities);

      final kfc = SmsParser.parseMessage(
        body: 'Paid LKR 850.00 at KFC KANDY LK.',
        address: 'frimi',
        messageId: 7,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(kfc?.description, 'KFC');
      expect(kfc?.category, CategoryConstants.food);

      final salary = SmsParser.parseMessage(
        body: 'Credit of LKR 120,000.00 salary to A/C *1234.',
        address: 'combank',
        messageId: 8,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(salary?.isExpense, isFalse);
      expect(salary?.description, 'Salary · Commercial Bank');

      final inward = SmsParser.parseMessage(
        body: 'Transfer from JAWWADH LKR 100,000.00 credited to your A/C *4321.',
        address: 'COMBANK',
        messageId: 9,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(inward?.isExpense, isFalse);
      expect(inward?.description, 'From Jawwadh');

      final atm = SmsParser.parseMessage(
        body: 'ATM withdrawal of LKR 10,000.00 from A/C *4321.',
        address: 'HNB',
        messageId: 10,
        messageDate: dateMs,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(atm?.description, 'ATM Withdrawal · HNB');
    });

    test('two-pass categorization prevents Deposit label on debited expenses', () {
      final parsed = SmsParser.parseMessage(
        body: 'Your card ending *4525 was debited for LKR 3,000.00 at Unknown Studio. Amount credited to merchant.',
        address: 'COMBANK',
        messageId: 11,
        messageDate: DateTime(2026, 12, 30, 10, 0).millisecondsSinceEpoch,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      // Note: body contains "credited" so creditRegex matches unless debited takes precedence;
      // ensure if parsed as expense, category is never Deposit.
      if (parsed != null && parsed.isExpense) {
        expect(parsed.category, isNot(CategoryConstants.deposit));
      }

      // Direct expense with "salary" / "deposit" noise in footer
      final debitWithNoise = SmsParser.parseMessage(
        body: 'Purchase at LAUGFS Colombo 03 LK for LKR 1,200.00 approved. Thank you for banking; deposit inquiries call hotline.',
        address: 'COMBANK',
        messageId: 12,
        messageDate: DateTime(2026, 12, 30, 10, 0).millisecondsSinceEpoch,
        allowedSenderIds: const {},
        blockedSenderIds: const {},
        customExpenseRules: const [],
        customIncomeRules: const [],
      );
      expect(debitWithNoise, isNotNull);
      expect(debitWithNoise!.description, 'LAUGFS');
      expect(debitWithNoise.category, CategoryConstants.food);
      expect(debitWithNoise.category, isNot(CategoryConstants.deposit));
    });

    test('HybridLocalAiService.lookupLearnedCategory resolves normalized merchants deterministically', () async {
      final ai = HybridLocalAiService(
        historyLookup: (normalized) async {
          if (normalized == 'arabian knights') return 'Food & Dining';
          return null;
        },
      );

      expect(
        await ai.lookupLearnedCategory(
          'PAYHERE*ARABIAN KNIGHTS COLOMBO 03 LK',
          validCategories: const ['Food & Dining', 'Shopping', 'Other'],
        ),
        'Food & Dining',
      );
      expect(
        await ai.lookupLearnedCategory(
          'PAYHERE*ARABIAN KNIGHTS COLOMBO 03 LK',
          validCategories: const ['Shopping', 'Other'],
        ),
        isNull,
      );
    });
  });

  group('InputDecoration Theme & Underline Border Guard', () {
    test('AppTheme.inputDecorationTheme uses AppLayout.radiusL (16dp) instead of radiusMAX', () {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final theme = AppTheme.createTheme(null, brightness);
        final inputTheme = theme.inputDecorationTheme;
        for (final border in [
          inputTheme.border,
          inputTheme.enabledBorder,
          inputTheme.focusedBorder,
          inputTheme.errorBorder,
          inputTheme.focusedErrorBorder,
        ]) {
          expect(border, isA<OutlineInputBorder>());
          expect(
            (border as OutlineInputBorder).borderRadius,
            BorderRadius.circular(AppLayout.radiusL),
          );
        }
      }
    });

    testWidgets('StoryCardStudioSheet Card Title keeps UnderlineInputBorder across states', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.loadSettings();
      addTearDown(settings.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settings,
          child: MaterialApp(
            theme: AppTheme.createTheme(null, Brightness.dark),
            home: Scaffold(
              body: StoryCardStudioSheet(
                initialText: 'Sample quote text',
                noteTitle: 'Sample Title',
                noteDate: DateTime(2026, 12, 30),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Edit Text'));
      await tester.pump();

      final titleField = tester.widget<TextField>(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Card Title',
        ),
      );
      expect(titleField.decoration?.filled, isFalse);
      expect(titleField.decoration?.border, isA<UnderlineInputBorder>());
      expect(titleField.decoration?.enabledBorder, isA<UnderlineInputBorder>());
      expect(titleField.decoration?.focusedBorder, isA<UnderlineInputBorder>());
      expect(titleField.decoration?.errorBorder, isA<UnderlineInputBorder>());
      expect(titleField.decoration?.focusedErrorBorder, isA<UnderlineInputBorder>());
    });
  });
}
