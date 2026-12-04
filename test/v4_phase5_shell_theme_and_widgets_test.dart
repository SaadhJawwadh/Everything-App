import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/core/theme/app_layout.dart';
import 'package:note_taking_app/core/theme/app_theme.dart';
import 'package:note_taking_app/data/note_model.dart';
import 'package:note_taking_app/data/period_log_model.dart';
import 'package:note_taking_app/data/recurring_rule_model.dart';
import 'package:note_taking_app/data/transaction_model.dart';
import 'package:note_taking_app/features/finances/data/models/savings_goal_model.dart';
import 'package:note_taking_app/features/finances/data/models/split_bill_model.dart';
import 'package:note_taking_app/features/settings/data/settings_search_index.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/services/offline_ai_fallback_service.dart';
import 'package:note_taking_app/widgets/home/global_command_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 5 - OLED Theme, Expressive Spring, Command Palette & A2UI Actions', () {
    test('AppTheme supports OLED Pitch-Black dark surface & NavigationRailThemeData', () {
      final standardDark = AppTheme.createTheme(null, Brightness.dark, oledDarkMode: false);
      final oledDark = AppTheme.createTheme(null, Brightness.dark, oledDarkMode: true);

      expect(standardDark.colorScheme.surface, isNot(Colors.black));
      expect(oledDark.colorScheme.surface, Colors.black);
      expect(oledDark.scaffoldBackgroundColor, Colors.black);
      expect(oledDark.navigationRailTheme.backgroundColor, isNotNull);
      expect(oledDark.navigationRailTheme.indicatorShape, isA<StadiumBorder>());
    });

    test('SettingsProvider persists oledDarkMode and preserves it across backup round-trip', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = SettingsProvider();
      await provider.loadSettings();
      expect(provider.oledDarkMode, isFalse);

      await provider.setOledDarkMode(true);
      expect(provider.oledDarkMode, isTrue);

      final backupMap = provider.toBackupMap();
      expect(backupMap['oledDarkMode'], isTrue);

      await provider.setOledDarkMode(false);
      await provider.restoreFromBackupMap({'oledDarkMode': true});
      expect(provider.oledDarkMode, isTrue);
    });

    test('ExpressiveSpringCurve settles cleanly at endpoints without NaN/Inf', () {
      const curve = ExpressiveSpringCurve(spring: AppLayout.springSpatial);
      expect(curve.transform(0.0), 0.0);
      expect(curve.transform(1.0), 1.0);
      for (final t in [0.1, 0.25, 0.5, 0.75, 0.92]) {
        final v = curve.transform(t);
        expect(v.isFinite, isTrue);
        expect(v, greaterThan(0.0));
      }
    });

    test('GlobalCommandPalette unifies settings, notes, folders, finances, health & respects module locks', () {
      final now = DateTime(2026, 6, 15);
      final notes = [
        Note(
          id: 'n1',
          title: 'Emergency Plan',
          content: '[]',
          dateCreated: now,
          dateModified: now,
          category: 'Work',
          previewText: 'Keep cash ready',
        ),
      ];
      final transactions = [
        TransactionModel(
          id: 1,
          amount: 2500,
          description: 'Coffee Roasters',
          date: now,
          isExpense: true,
          category: 'Food & Dining',
        ),
      ];
      final goals = [
        SavingsGoalModel(
          id: 'g1',
          title: 'Emergency Fund',
          targetAmount: 100000,
          currentAmount: 25000,
          createdAt: now,
        ),
      ];
      final splits = [
        SplitBillModel(
          id: 's1',
          title: 'Team Lunch',
          totalAmount: 4500,
          payerName: 'You',
          isPayerUser: true,
          splitMode: SplitMode.equal,
          date: now,
          participants: const [],
        ),
      ];
      final rules = [
        RecurringRule(
          id: '1',
          description: 'Rent',
          amount: 35000,
          category: 'Utilities',
          isExpense: true,
          frequency: RecurringFrequency.monthly,
          nextDue: now,
        ),
      ];
      final periods = [
        PeriodLog(id: 'p1', startDate: now, intensity: 'Medium'),
      ];

      final unlockedEntries = GlobalCommandPalette.buildEntries(
        query: 'emergency',
        settingsResults: SettingsSearchIndex.items.where((i) => i.matches('oled')).toList(),
        notes: notes,
        folders: const ['Work'],
        transactions: transactions,
        splitBills: splits,
        savingsGoals: goals,
        recurringRules: rules,
        periodLogs: periods,
        financesLocked: false,
        healthLocked: false,
        showFinances: true,
        showHealth: true,
        currencySymbol: 'Rs.',
        isDiscreetHealth: false,
        onOpenSetting: (_) {},
        onOpenNote: (_) {},
        onOpenFolder: (_) {},
        onOpenTransaction: (_) {},
        onOpenSplitBill: (_) {},
        onOpenSavingsGoals: () {},
        onOpenRecurringRules: () {},
        onOpenPeriodLog: (_) {},
        onUnlockFinances: () {},
        onUnlockHealth: () {},
      );

      expect(unlockedEntries.any((e) => e.category == CommandPaletteCategory.note), isTrue);
      expect(unlockedEntries.any((e) => e.category == CommandPaletteCategory.savingsGoal), isTrue);
      expect(unlockedEntries.any((e) => e.category == CommandPaletteCategory.settings), isTrue);

      // When finances and health are locked, records are hidden and unlock prompts appear instead
      final lockedEntries = GlobalCommandPalette.buildEntries(
        query: 'finances',
        settingsResults: const [],
        notes: notes,
        folders: const [],
        transactions: transactions,
        splitBills: splits,
        savingsGoals: goals,
        recurringRules: rules,
        periodLogs: periods,
        financesLocked: true,
        healthLocked: true,
        showFinances: true,
        showHealth: true,
        currencySymbol: 'Rs.',
        isDiscreetHealth: false,
        onOpenSetting: (_) {},
        onOpenNote: (_) {},
        onOpenFolder: (_) {},
        onOpenTransaction: (_) {},
        onOpenSplitBill: (_) {},
        onOpenSavingsGoals: () {},
        onOpenRecurringRules: () {},
        onOpenPeriodLog: (_) {},
        onUnlockFinances: () {},
        onUnlockHealth: () {},
      );

      expect(lockedEntries.any((e) => e.category == CommandPaletteCategory.transaction), isFalse);
      expect(lockedEntries.any((e) => e.category == CommandPaletteCategory.savingsGoal), isFalse);
      expect(lockedEntries.any((e) => e.category == CommandPaletteCategory.unlockModule), isTrue);
    });

    test('OfflineAiFallbackService parses savings_goal, health_log, and named split contacts', () {
      final goalAction = OfflineAiFallbackService.parseNaturalLanguageAction(
        'transfer 5000 to emergency fund',
        const ['Other', 'Food & Dining'],
      );
      expect(goalAction?['type'], 'savings_goal');
      expect(goalAction?['amount'], 5000.0);
      expect(goalAction?['goalQuery'], 'Emergency Fund');

      final moodAction = OfflineAiFallbackService.parseNaturalLanguageAction(
        'log mood calm',
        const ['Other'],
      );
      expect(moodAction?['type'], 'health_log');
      expect(moodAction?['mood'], 'Calm');

      final symptomAction = OfflineAiFallbackService.parseNaturalLanguageAction(
        'log cramps',
        const ['Other'],
      );
      expect(symptomAction?['type'], 'health_log');
      expect(symptomAction?['symptom'], 'Cramps');

      final periodAction = OfflineAiFallbackService.parseNaturalLanguageAction(
        'period started',
        const ['Other'],
      );
      expect(periodAction?['type'], 'health_log');
      expect(periodAction?['togglePeriod'], isTrue);

      final splitContactsAction = OfflineAiFallbackService.parseNaturalLanguageAction(
        'split 3000 dinner with Alice and Bob',
        const ['Other', 'Food & Dining'],
      );
      expect(splitContactsAction?['type'], 'split_bill');
      expect(splitContactsAction?['amount'], 3000.0);
      expect(splitContactsAction?['participantCount'], 3);
      expect(splitContactsAction?['contactHints'], ['Alice', 'Bob']);
    });
  });
}
