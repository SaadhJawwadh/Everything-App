import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../health/presentation/widgets/period_alert_preferences_sheet.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/ui/app_bottom_sheet.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../core/ui/module_lock_gate.dart';
import '../../../../../core/routes/app_router.dart';
import '../../../../../services/sms_service.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../finances/presentation/screens/category_management_screen.dart';
import '../../../../finances/presentation/screens/sms_rules_screen.dart';
import '../../../../finances/presentation/widgets/recurring_rules_sheet.dart';
import '../../../../finances/providers/financial_manager_provider.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../settings_dialogs.dart';

class FinancesSettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const FinancesSettingsScreen({super.key, this.highlightSettingId});

  @override
  State<FinancesSettingsScreen> createState() => _FinancesSettingsScreenState();
}

class _FinancesSettingsScreenState extends State<FinancesSettingsScreen> {
  String? _activeHighlightId;
  Timer? _highlightTimer;
  final GlobalKey _healthSectionKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _activeHighlightId = widget.highlightSettingId;
    if (_activeHighlightId != null) {
      if (_activeHighlightId == 'period_tracker' ||
          _activeHighlightId == 'discreet_health_mode' ||
          _activeHighlightId == 'period_alert_schedule') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _healthSectionKey.currentContext;
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: AppLayout.shouldReduceMotion(ctx) ? Duration.zero : AppLayout.animShort,
              curve: AppLayout.curveStrongEaseOut,
              alignment: 0.15,
            );
          }
        });
      }
      _highlightTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) {
          setState(() => _activeHighlightId = null);
        }
      });
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semanticColors = theme.extension<AppSemanticColors>();
    final financeAccent = semanticColors?.success ?? colorScheme.secondary;
    final healthAccent = semanticColors?.phaseMenstrual ?? colorScheme.tertiary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final l10n = AppLocalizations.of(context);
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.financesAndHealthModules ?? 'Finances & Health',
                showBackButton: true,
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  AppLayout.spaceL,
                  horizontalPad,
                  AppLayout.bottomScrollClearance(context, hasFab: false),
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    SettingsSection(
                      title: l10n?.modularEcosystem ?? 'Modules',
                      icon: Icons.apps_rounded,
                      accentColor: colorScheme.secondary,
                      children: [
                        SettingsSwitchTile(
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: financeAccent,
                          iconBackgroundColor: financeAccent.withValues(alpha: 0.15),
                          title: l10n?.financialManager ?? 'Financial Manager',
                          subtitle: l10n?.financialManagerSubtitle ??
                              'Track spending, bank SMS entries, and monthly budgets',
                          isHighlighted: _activeHighlightId == 'financial_manager',
                          value: settings.showFinancialManager,
                          onChanged: settings.setShowFinancialManager,
                        ),
                        SettingsSwitchTile(
                          icon: Icons.calendar_month_outlined,
                          iconColor: healthAccent,
                          iconBackgroundColor: healthAccent.withValues(alpha: 0.15),
                          title: l10n?.periodTracker ?? 'Cycle & Health Tracker',
                          subtitle: l10n?.periodTrackerSubtitle ??
                              'Private cycle logging, predictions, and discreet reminders',
                          isHighlighted: _activeHighlightId == 'period_tracker',
                          value: settings.isPeriodTrackerEnabled,
                          onChanged: settings.setIsPeriodTrackerEnabled,
                        ),
                      ],
                    ),

                    if (settings.showFinancialManager) ...[
                      SettingsSection(
                        title: l10n?.ledgerAndBankAutomation ?? 'Ledger & Bank Automation',
                        icon: Icons.account_balance_wallet_outlined,
                        accentColor: financeAccent,
                        children: [
                          SettingsTile(
                            icon: Icons.currency_exchange_outlined,
                            iconColor: financeAccent,
                            title: l10n?.currency ?? 'Currency',
                            subtitle: l10n?.currencySubtitle ?? 'Default symbol for all balances',
                            valueBadge: settings.currencySymbol,
                            isHighlighted: _activeHighlightId == 'currency',
                            showArrow: true,
                            onTap: () => SettingsDialogs.showCurrencyPicker(context, settings),
                          ),
                          if (SmsService.isSupported) ...[
                            SettingsSwitchTile(
                              icon: Icons.sms_outlined,
                              iconColor: colorScheme.secondary,
                              title: l10n?.smsBankImport ?? 'SMS Bank Import',
                              subtitle: l10n?.smsBankImportSubtitle ??
                                  'Automatically detect transactions from bank text alerts',
                              isHighlighted: _activeHighlightId == 'sms_import_toggle' ||
                                  _activeHighlightId == 'sms_auto_sync',
                              value: settings.enableSmsImport,
                              onChanged: settings.setEnableSmsImport,
                            ),
                            if (settings.enableSmsImport)
                              SettingsTile(
                                icon: Icons.mark_chat_unread_outlined,
                                iconColor: colorScheme.secondary,
                                title: l10n?.smsAutomationRules ?? 'SMS Rules & Senders',
                                subtitle: l10n?.smsAutomationRulesSubtitle ??
                                    'Sync schedule, custom rules, and blocked senders',
                                isHighlighted: _activeHighlightId == 'sms_rules' ||
                                    _activeHighlightId == 'sms_contacts',
                                showArrow: true,
                                onTap: () => AppRouter.push(
                                  context,
                                  ModuleLockGate(
                                    moduleKey: 'finances',
                                    moduleTitle: l10n?.navFinances ?? 'Finances',
                                    isLockedSettingEnabled: settings.lockFinances,
                                    isActive: true,
                                    child: const SmsRulesScreen(),
                                  ),
                                ),
                              ),
                          ] else if (defaultTargetPlatform == TargetPlatform.iOS)
                            SettingsTile(
                              icon: Icons.bolt_rounded,
                              iconColor: colorScheme.secondary,
                              title: 'Apple Pay & Shortcuts Auto-Log',
                              subtitle: 'Log Wallet & bank alerts automatically via iOS Shortcuts',
                              showArrow: true,
                              onTap: () => _showIosShortcutsGuide(context),
                            ),
                          SettingsSwitchTile(
                            icon: Icons.donut_large_outlined,
                            iconColor: colorScheme.tertiary,
                            title: l10n?.budgetsAndGoals ?? 'Budgets & Financial Goals',
                            subtitle: l10n?.budgetsAndGoalsSubtitle ??
                                'Monthly spending limits, chart summaries, and targets',
                            isHighlighted: _activeHighlightId == 'budgets_and_goals_toggle',
                            value: settings.enableBudgetsAndAnalytics,
                            onChanged: settings.setEnableBudgetsAndAnalytics,
                          ),
                          SettingsTile(
                            icon: Icons.category_outlined,
                            iconColor: colorScheme.tertiary,
                            title: l10n?.categoriesAndBudgets ?? 'Categories & Budgets',
                            subtitle: l10n?.categoriesAndBudgetsSubtitle ??
                                'Customize icons, colors, keywords, and monthly limits',
                            isHighlighted: _activeHighlightId == 'categories' ||
                                _activeHighlightId == 'category_budgets',
                            showArrow: true,
                            onTap: () => AppRouter.push(
                              context,
                              ModuleLockGate(
                                moduleKey: 'finances',
                                moduleTitle: l10n?.navFinances ?? 'Finances',
                                isLockedSettingEnabled: settings.lockFinances,
                                isActive: true,
                                child: const CategoryManagementScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SettingsSection(
                        title: l10n?.accountsVaultsAndSplits ?? 'Accounts, Vaults & Alerts',
                        icon: Icons.savings_outlined,
                        accentColor: colorScheme.tertiary,
                        children: [
                          SettingsSwitchTile(
                            icon: Icons.event_repeat_outlined,
                            iconColor: financeAccent,
                            title: l10n?.recurringRulesTitle ?? 'Recurring Subscriptions',
                            subtitle: l10n?.recurringRulesSubtitle ??
                                'Track repeating bills, salaries, and scheduled entries',
                            isHighlighted: _activeHighlightId == 'recurring_rules_toggle',
                            value: settings.enableRecurringRules,
                            onChanged: settings.setEnableRecurringRules,
                          ),
                          if (settings.enableRecurringRules)
                            SettingsTile(
                              icon: Icons.edit_calendar_outlined,
                              iconColor: financeAccent,
                              title: l10n?.manageSubscriptions ?? 'Manage Subscriptions',
                              subtitle: l10n?.manageSubscriptionsSubtitle ??
                                  'Edit repeating bills and automated rules',
                              isHighlighted: _activeHighlightId == 'recurring_rules',
                              showArrow: true,
                              onTap: () async {
                                final ok = await ModuleLockGate.ensureUnlocked(
                                  context,
                                  settings,
                                  moduleKey: 'finances',
                                  moduleTitle: l10n?.navFinances ?? 'Finances',
                                );
                                if (!ok || !context.mounted) return;
                                await RecurringRulesSheet.show(
                                  context: context,
                                  currency: settings.currencySymbol,
                                  onRulesUpdated: () {
                                    if (context.mounted) {
                                      context.read<FinancialManagerProvider>().loadTransactions();
                                    }
                                  },
                                );
                              },
                            ),
                          SettingsSwitchTile(
                            icon: Icons.notifications_active_outlined,
                            iconColor: colorScheme.primary,
                            title: 'Budget Threshold Alerts',
                            subtitle: 'Notify at 80% and 100% of a monthly category budget',
                            isHighlighted: _activeHighlightId == 'budget_alerts',
                            value: settings.budgetAlertsEnabled,
                            onChanged: settings.setBudgetAlertsEnabled,
                          ),
                          SettingsSwitchTile(
                            icon: Icons.alarm_outlined,
                            iconColor: colorScheme.secondary,
                            title: 'Upcoming Bill Reminders',
                            subtitle: 'Remind 48 hours before a recurring bill is due',
                            isHighlighted: _activeHighlightId == 'bill_reminders',
                            value: settings.billRemindersEnabled,
                            onChanged: settings.setBillRemindersEnabled,
                          ),
                          SettingsSwitchTile(
                            icon: Icons.summarize_outlined,
                            iconColor: colorScheme.tertiary,
                            title: 'Weekly Spend Digest',
                            subtitle: 'Optional Sunday recap of your weekly cash flow',
                            isHighlighted: _activeHighlightId == 'weekly_digest',
                            value: settings.weeklyDigestEnabled,
                            onChanged: settings.setWeeklyDigestEnabled,
                          ),
                          SettingsSwitchTile(
                            icon: Icons.account_balance_wallet_outlined,
                            iconColor: colorScheme.secondary,
                            iconBackgroundColor: colorScheme.secondaryContainer.withValues(alpha: 0.5),
                            title: l10n?.savingsVaultDualAccounts ?? 'Savings Vault & Dual Accounts',
                            subtitle: l10n?.savingsVaultDualAccountsSubtitle ??
                                'Separate everyday spending from long-term savings',
                            isHighlighted: _activeHighlightId == 'savings_vault',
                            value: settings.enableSavingsVault,
                            onChanged: settings.setEnableSavingsVault,
                          ),
                          if (settings.enableSavingsVault)
                            SettingsTile(
                              icon: Icons.drive_file_rename_outline_rounded,
                              iconColor: colorScheme.primary,
                              title: l10n?.accountNamesAndRouting ?? 'Account Names & Routing',
                              subtitle: '${settings.account1Name} & ${settings.account2Name}',
                              isHighlighted: _activeHighlightId == 'account_names_routing',
                              showArrow: true,
                              onTap: () => SettingsDialogs.showAccountNamingAndRoutingSheet(context, settings),
                            ),
                          SettingsSwitchTile(
                            icon: Icons.call_split_rounded,
                            iconColor: colorScheme.tertiary,
                            iconBackgroundColor: colorScheme.tertiaryContainer.withValues(alpha: 0.5),
                            title: l10n?.splitBillsAndSharedDebts ?? 'Split Bills & Shared Debts',
                            subtitle: l10n?.splitBillsAndSharedDebtsSubtitle ??
                                'Split group expenses, scan receipts, and track balances',
                            isHighlighted: _activeHighlightId == 'split_bills',
                            value: settings.showSplitBills,
                            onChanged: settings.setShowSplitBills,
                          ),
                          if (settings.showSplitBills)
                            SettingsTile(
                              icon: Icons.account_balance_outlined,
                              iconColor: colorScheme.secondary,
                              title: l10n?.defaultPaymentDetails ?? 'Default Payment Details',
                              subtitle: settings.defaultPaymentInfo.isNotEmpty
                                  ? settings.defaultPaymentInfo
                                  : 'Include bank or UPI info in WhatsApp reminders',
                              isHighlighted: _activeHighlightId == 'default_payment_info',
                              showArrow: true,
                              onTap: () => SettingsDialogs.showDefaultPaymentInfoDialog(context, settings),
                            ),
                          SettingsSwitchTile(
                            icon: Icons.celebration_outlined,
                            iconColor: colorScheme.tertiary,
                            title: 'Milestone Celebrations',
                            subtitle: 'Calm highlights when reaching savings goals or settling debts',
                            isHighlighted: _activeHighlightId == 'milestone_delight',
                            value: settings.showMilestoneDelight,
                            onChanged: settings.setShowMilestoneDelight,
                          ),
                        ],
                      ),
                    ],

                    if (settings.isPeriodTrackerEnabled)
                      KeyedSubtree(
                        key: _healthSectionKey,
                        child: SettingsSection(
                          title: l10n?.healthAndPeriodTracker ?? 'Cycle & Health Tracker',
                          icon: Icons.water_drop_outlined,
                          accentColor: healthAccent,
                          children: [
                            SettingsSwitchTile(
                              icon: Icons.visibility_off_outlined,
                              iconColor: healthAccent,
                              title: l10n?.discreetPrivacyMode ?? 'Discreet Privacy Mode',
                              subtitle: l10n?.discreetPrivacyModeSubtitle ??
                                  'Hide cycle day numbers and phases until you tap to reveal',
                              isHighlighted: _activeHighlightId == 'discreet_health_mode',
                              value: settings.isDiscreetHealthMode,
                              onChanged: settings.setIsDiscreetHealthMode,
                            ),
                            SettingsTile(
                              icon: Icons.notifications_none_outlined,
                              iconColor: healthAccent,
                              title: l10n?.discreetNotificationText ?? 'Discreet Notification Text',
                              subtitle: l10n?.discreetNotificationTextSubtitle ??
                                  'Neutral message shown on your lock screen',
                              valueBadge: settings.discreetNotificationText,
                              isHighlighted: _activeHighlightId == 'discreet_health_mode',
                              showArrow: true,
                              onTap: () => SettingsDialogs.showNotificationTextDialog(context, settings),
                            ),
                            SettingsTile(
                              icon: Icons.schedule_rounded,
                              iconColor: healthAccent,
                              title: 'Alert Time & Schedule',
                              subtitle: 'Choose reminder timing and daily notification hour',
                              valueBadge: settings.periodNotifyTime,
                              isHighlighted: _activeHighlightId == 'period_alert_schedule',
                              showArrow: true,
                              onTap: () => PeriodAlertPreferencesSheet.show(context),
                            ),
                          ],
                        ),
                      ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static void _showIosShortcutsGuide(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    AppBottomSheet.show(
      context: context,
      title: 'Apple Pay & Shortcuts Auto-Log',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Because iOS restricts third-party apps from reading Messages directly, Everything App integrates with Apple Shortcuts for automatic expense capture:',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: AppLayout.spaceM),
              const Text('1. Open the Apple Shortcuts app → Automation → +'),
              const SizedBox(height: 6),
              const Text('2. Choose Transaction (Apple Pay) or Message (Bank Alert).'),
              const SizedBox(height: 6),
              const Text('3. Add "Log Apple Pay Transaction" or "Parse Bank Alert" from Everything App and enable Run Immediately.'),
              const SizedBox(height: AppLayout.spaceL),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  SettingsDialogs.launchExternalUrl('shortcuts://create-automation');
                },
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open Apple Shortcuts'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
