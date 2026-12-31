import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../../../core/routes/app_router.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_chip.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../core/ui/edge_fade_mask.dart';
import '../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../core/ui/module_lock_gate.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../screens/app_lock_screen.dart';
import '../../../../screens/changelog_screen.dart';
import '../../../../widgets/settings_widgets.dart';
import '../../../finances/presentation/screens/category_management_screen.dart';
import '../../../finances/presentation/screens/sms_rules_screen.dart';
import '../../../finances/presentation/widgets/recurring_rules_sheet.dart';
import '../../../finances/providers/financial_manager_provider.dart';
import '../../../notes/presentation/screens/manage_tags_screen.dart';
import '../../../sync/presentation/screens/p2p_sync_screen.dart';
import '../../../voice/presentation/screens/voice_settings_screen.dart';
import '../../../voice/providers/voice_dictation_provider.dart';
import '../../data/settings_search_index.dart';
import '../../providers/settings_provider.dart';
import 'onboarding_screen.dart';
import 'sections/about_settings_screen.dart';
import 'sections/appearance_settings_screen.dart';
import 'sections/finances_settings_screen.dart';
import 'sections/notes_settings_screen.dart';
import 'sections/security_settings_screen.dart';
import 'sections/sync_backup_settings_screen.dart';
import 'settings_dialogs.dart';

class SettingsScreen extends StatefulWidget {
  final String? initialQuery;

  const SettingsScreen({
    super.key,
    this.initialQuery,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  late String _searchQuery;
  String _selectedSearchCategory = 'All';
  String _appVersion = '';
  bool _isSearchFocused = false;

  static const List<({String id, String label, IconData icon})> _searchCategories = [
    (id: 'All', label: 'All', icon: Icons.apps_rounded),
    (id: 'Appearance', label: 'Appearance', icon: Icons.palette_outlined),
    (id: 'Features', label: 'Notes', icon: Icons.edit_note_rounded),
    (id: 'Finances', label: 'Finances & Health', icon: Icons.account_balance_wallet_outlined),
    (id: 'Security', label: 'Security', icon: Icons.security_outlined),
    (id: 'Data', label: 'Sync & Backups', icon: Icons.cloud_sync_outlined),
    (id: 'About', label: 'About', icon: Icons.info_outline_rounded),
  ];

  static const List<String> _quickSuggestions = [
    'SMS',
    'Theme',
    'OLED',
    'Lock',
    'Backup',
    'Currency',
    'Cycle',
  ];

  @override
  void initState() {
    super.initState();
    _searchQuery = widget.initialQuery ?? '';
    _searchController = TextEditingController(text: _searchQuery);
    _searchFocusNode = FocusNode()..addListener(_handleSearchFocusChange);
    unawaited(
      SettingsDialogs.getPackageInfo().then((info) {
        if (mounted) {
          setState(() {
            _appVersion = 'v${info.version}';
          });
        }
      }),
    );
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    final focused = _searchFocusNode.hasFocus;
    if (focused != _isSearchFocused) {
      setState(() => _isSearchFocused = focused);
    }
  }

  @override
  void dispose() {
    _searchFocusNode
      ..removeListener(_handleSearchFocusChange)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    AppHaptics.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedSearchCategory = 'All';
    });
  }

  void _applySuggestion(String term) {
    AppHaptics.selectionClick();
    _searchController.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    setState(() {
      _searchQuery = term;
      _selectedSearchCategory = 'All';
    });
  }

  Future<void> _handleHeroAppLockTap(
    BuildContext context,
    SettingsProvider settings,
  ) async {
    if (!settings.appLockEnabled) {
      AppHaptics.mediumImpact();
      AppLockScreen.unlockSession();
      await settings.setAppLockEnabled(true);
      if (context.mounted) {
        AppSnackBar.showInfo(
          context,
          message: 'App Lock enabled',
        );
      }
      return;
    }
    await AppRouter.push(
      context,
      const SecuritySettingsScreen(highlightSettingId: 'app_lock'),
    );
  }

  Set<String> _excludedSearchIds(SettingsProvider settings) {
    return settings.isDeviceAiSupported ? const {} : const {'gemini_nano_ai'};
  }

  String _appearanceSubtitle(SettingsProvider settings) {
    final baseTheme = settings.themeMode == ThemeMode.system
        ? 'System theme'
        : '${SettingsDialogs.getThemeLabel(settings.themeMode)} theme';
    final oledNote = settings.oledDarkMode ? ' (OLED)' : '';
    final palette = settings.useDynamicColor ? 'wallpaper colors' : 'classic palette';
    if (settings.selectedLanguageCode != 'system') {
      final lang = SettingsDialogs.getLanguageDisplayName(settings.selectedLanguageCode);
      return '$baseTheme$oledNote, $palette, $lang';
    }
    return '$baseTheme$oledNote with $palette';
  }

  String _appearanceStatusPill(SettingsProvider settings, AppLocalizations? l10n) {
    switch (settings.themeMode) {
      case ThemeMode.light:
        return l10n?.themeLight ?? 'Light';
      case ThemeMode.dark:
        return settings.oledDarkMode ? 'OLED' : (l10n?.themeDark ?? 'Dark');
      case ThemeMode.system:
        final raw = l10n?.themeSystem ?? 'Auto';
        return raw.toLowerCase() == 'system default' ? 'Auto' : raw;
    }
  }

  String _notesSubtitle(SettingsProvider settings) {
    final toolbar = settings.minimalEditorMode ? 'Minimal toolbar' : 'Full toolbar';
    final tagBar = settings.showTagFilterBar ? 'tag bar visible' : 'clean note list';
    if (settings.isAiActive) {
      final aiName = settings.isGenAiSupported ? 'Gemini Nano' : 'On-Device AI';
      return '$toolbar, $tagBar, $aiName active';
    }
    return '$toolbar and $tagBar';
  }

  String _financesHealthSubtitle(SettingsProvider settings) {
    if (settings.showFinancialManager && settings.isPeriodTrackerEnabled) {
      return 'Finances (${settings.currencySymbol}) and Cycle Tracker active';
    }
    if (settings.showFinancialManager) {
      return 'Finances active (${settings.currencySymbol}), Cycle Tracker off';
    }
    if (settings.isPeriodTrackerEnabled) {
      return 'Cycle Tracker active, Finances off';
    }
    return 'Enable Finances ledger or private Cycle Tracker';
  }

  String _securitySubtitle(BuildContext context, SettingsProvider settings) {
    if (settings.appLockEnabled) {
      final timeout = SettingsDialogs.getTimeoutLabel(context, settings.appLockTimeout);
      final method = settings.useBiometrics ? 'biometrics' : 'device PIN';
      final when = timeout.toLowerCase() == 'immediately'
          ? 'Locks immediately'
          : 'Locks after $timeout';
      return '$when with $method';
    }
    if (settings.hasAnyModuleLockEnabled) {
      return 'Module privacy locks active for private tabs';
    }
    return 'App Lock, biometrics, and screen protection';
  }

  String _syncBackupSubtitle(BuildContext context, SettingsProvider settings) {
    if (settings.autoBackupEnabled) {
      final freq = SettingsDialogs.getFrequencyLabel(settings.autoBackupFrequency).toLowerCase();
      if (settings.lastAutoBackupTime != null) {
        final formatted = SettingsDialogs.formatLastBackupTime(
          context,
          settings.lastAutoBackupTime!,
        );
        return 'Wi-Fi sync and $freq auto-backups ($formatted)';
      }
      return 'Wi-Fi sync and $freq encrypted auto-backups';
    }
    return 'Local Wi-Fi sync, encrypted backups, and restore points';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semanticColors = theme.extension<AppSemanticColors>();
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final isSearching = _searchQuery.trim().isNotEmpty;
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    final financeAccent = semanticColors?.success ?? colorScheme.secondary;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer<SettingsProvider>(
        builder: (context, settings, child) {
          final excludedIds = _excludedSearchIds(settings);
          final sectionCounts = isSearching
              ? SettingsSearchIndex.sectionCounts(_searchQuery, excludeIds: excludedIds)
              : const <String, int>{};
          final totalMatches = sectionCounts['All'] ?? 0;
          final filteredMatches = isSearching
              ? SettingsSearchIndex.search(
                  _searchQuery,
                  section: _selectedSearchCategory,
                  excludeIds: excludedIds,
                )
              : const <SettingsIndexItem>[];
          final searchResults = isSearching
              ? _buildSearchResults(context, settings, filteredMatches)
              : const <Widget>[];

          final aiLabel = settings.isGenAiSupported ? 'Gemini Nano' : 'On-Device AI';
          final activeModuleCount =
              (settings.showFinancialManager ? 1 : 0) +
              (settings.isPeriodTrackerEnabled ? 1 : 0) +
              (settings.isVoiceInputActive ? 1 : 0);
          VoiceDictationProvider? voiceProvider;
          try {
            voiceProvider = context.watch<VoiceDictationProvider>();
          } on ProviderNotFoundException {
            voiceProvider = null;
          }
          final voiceStatusLabel = (voiceProvider?.isDownloading ?? false)
              ? 'Downloading'
              : (settings.isVoiceInputActive
                  ? '${voiceProvider?.installedLanguages(settings).length ?? settings.selectedVoiceLanguages.length} lang'
                  : 'Off');
          final isSecurityProtected =
              settings.appLockEnabled || settings.hasAnyModuleLockEnabled;

          final dashboardGroups = <Widget>[
            // 0. Calm Control Center Hero Card (Local Vault + App Lock & Backup pills)
            SettingsHeroCard(
              isAppLockEnabled: settings.appLockEnabled,
              isFinancialManagerEnabled: settings.showFinancialManager,
              isPeriodTrackerEnabled: settings.isPeriodTrackerEnabled,
              isAiEnabled: settings.isAiActive,
              aiLabel: aiLabel,
              autoBackupEnabled: settings.autoBackupEnabled,
              lastAutoBackupTimeFormatted: settings.lastAutoBackupTime != null
                  ? SettingsDialogs.formatLastBackupTime(
                      context,
                      settings.lastAutoBackupTime!,
                    )
                  : null,
              onAppLockTap: () => _handleHeroAppLockTap(context, settings),
              onFinancesTap: () => AppRouter.push(
                context,
                const FinancesSettingsScreen(highlightSettingId: 'financial_manager'),
              ),
              onHealthTap: () => AppRouter.push(
                context,
                const FinancesSettingsScreen(highlightSettingId: 'period_tracker'),
              ),
              onAiTap: () => AppRouter.push(
                context,
                const NotesSettingsScreen(highlightSettingId: 'gemini_nano_ai'),
              ),
              onBackupTap: () => AppRouter.push(
                context,
                const SyncBackupSettingsScreen(),
              ),
            ),

            // 1. Workspace & Appearance Group (2 connected hubs)
            SettingsHubGroup(
              title: l10n?.preferencesAndWorkspaces ?? 'Workspace & Appearance',
              icon: Icons.tune_rounded,
              accentColor: colorScheme.primary,
              items: [
                SettingsHubItem(
                  title: l10n?.appearance ?? 'Appearance & Language',
                  subtitle: _appearanceSubtitle(settings),
                  icon: Icons.palette_outlined,
                  accentColor: colorScheme.primary,
                  statusLabel: _appearanceStatusPill(settings, l10n),
                  onTap: () => AppRouter.push(context, const AppearanceSettingsScreen()),
                ),
                SettingsHubItem(
                  title: l10n?.notesAndEditorWorkspace ?? 'Notes & Writing',
                  subtitle: _notesSubtitle(settings),
                  icon: Icons.edit_note_rounded,
                  accentColor: colorScheme.tertiary,
                  statusLabel: settings.isAiActive
                      ? aiLabel
                      : (settings.trashAutoPurgeDays <= 0
                          ? 'Keep trash'
                          : '${settings.trashAutoPurgeDays}d trash'),
                  statusIsActive: settings.isAiActive,
                  onTap: () => AppRouter.push(context, const NotesSettingsScreen()),
                ),
              ],
            ),

            // 2. Modules & Automation Group (1 hub)
            SettingsHubGroup(
              title: l10n?.modularEcosystem ?? 'Modules & Automation',
              icon: Icons.apps_rounded,
              accentColor: financeAccent,
              items: [
                SettingsHubItem(
                  title: l10n?.financesAndHealthModules ?? 'Finances & Health',
                  subtitle: _financesHealthSubtitle(settings),
                  icon: Icons.account_balance_wallet_outlined,
                  accentColor: financeAccent,
                  statusLabel: activeModuleCount > 0 ? '$activeModuleCount on' : 'Off',
                  statusIsActive: activeModuleCount > 0,
                  onTap: () => AppRouter.push(context, const FinancesSettingsScreen()),
                ),
                SettingsHubItem(
                  title: l10n?.voiceOfflineTitle ?? 'Offline Voice Input',
                  subtitle: settings.isVoiceInputActive
                      ? 'On-device dictation & quick-add enabled (TinyASR)'
                      : 'Optional download · pick languages first',
                  icon: Icons.mic_none_rounded,
                  accentColor: colorScheme.tertiary,
                  statusLabel: voiceStatusLabel,
                  statusIsActive: settings.isVoiceInputActive,
                  onTap: () => AppRouter.push(context, const VoiceSettingsScreen()),
                ),
              ],
            ),

            // 3. Security & Data Group (2 connected hubs)
            SettingsHubGroup(
              title: l10n?.security ?? 'Security & Data',
              icon: Icons.shield_outlined,
              accentColor: colorScheme.secondary,
              items: [
                SettingsHubItem(
                  title: l10n?.privacyAndSecurity ?? l10n?.security ?? 'Privacy & Security',
                  subtitle: _securitySubtitle(context, settings),
                  icon: settings.appLockEnabled
                      ? Icons.verified_user_outlined
                      : Icons.security_outlined,
                  accentColor: colorScheme.primary,
                  statusLabel: isSecurityProtected ? 'Protected' : 'Off',
                  statusIsActive: isSecurityProtected,
                  onTap: () => AppRouter.push(context, const SecuritySettingsScreen()),
                ),
                SettingsHubItem(
                  title: l10n?.syncAndBackups ?? l10n?.backupRestore ?? 'Sync & Backups',
                  subtitle: _syncBackupSubtitle(context, settings),
                  icon: Icons.cloud_sync_outlined,
                  accentColor: colorScheme.secondary,
                  statusLabel: settings.autoBackupEnabled ? 'Auto' : 'Manual',
                  statusIsActive: settings.autoBackupEnabled,
                  onTap: () => AppRouter.push(context, const SyncBackupSettingsScreen()),
                ),
              ],
            ),

            // 4. App & Info Group (1 hub)
            SettingsHubGroup(
              title: l10n?.about ?? 'App & Info',
              icon: Icons.info_outline_rounded,
              accentColor: colorScheme.onSurfaceVariant,
              items: [
                SettingsHubItem(
                  title: settings.isDeviceAiSupported
                      ? (l10n?.aboutAndDeviceAi ?? 'About & Device AI')
                      : (l10n?.about ?? 'About & Help'),
                  subtitle: 'Release notes, home screen widgets, shortcuts, and setup guide',
                  icon: Icons.info_outline_rounded,
                  accentColor: colorScheme.onSurfaceVariant,
                  statusLabel: _appVersion.isNotEmpty ? _appVersion : null,
                  onTap: () => AppRouter.push(context, const AboutSettingsScreen()),
                ),
              ],
            ),
          ];

          return AnimationLimiter(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(),
              slivers: [
                ExpressiveSliverAppBar(
                  titleText: l10n?.settingsTitle ?? 'Settings',
                  showBackButton: true,
                ),

                // Seamless Stadium Universal Search Bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      AppLayout.spaceS,
                      horizontalPad,
                      AppLayout.spaceXS,
                    ),
                    child: SettingsSearchBar(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      isFocused: _isSearchFocused,
                      isSearching: isSearching,
                      matchCount: filteredMatches.length,
                      hintText: l10n?.searchSettingsHint ??
                          '${l10n?.settingsTitle ?? 'Settings'} / ${l10n?.search ?? 'Search'}...',
                      onChanged: (val) {
                        setState(() {
                          _searchQuery = val;
                          if (val.trim().isEmpty) {
                            _selectedSearchCategory = 'All';
                          }
                        });
                      },
                      onClear: _clearSearch,
                    ),
                  ),
                ),

                // Smoothly Animated Category Filter Pills in Search Mode
                SliverToBoxAdapter(
                  child: AnimatedSize(
                    duration: reduceMotion ? Duration.zero : AppLayout.animFast,
                    curve: AppLayout.curveStrongEaseOut,
                    alignment: Alignment.topCenter,
                    child: isSearching
                        ? Padding(
                            padding: const EdgeInsets.only(
                              top: AppLayout.spaceS,
                              bottom: AppLayout.spaceXS,
                            ),
                            child: SizedBox(
                              height: 48,
                              child: EdgeFadeMask(
                                fadeColor: colorScheme.surface,
                                fadeExtent: 24.0,
                                child: ListView.separated(
                                  key: const ValueKey('settings_search_category_list'),
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                                  itemCount: _searchCategories.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: AppLayout.spaceS),
                                  itemBuilder: (context, index) {
                                    final cat = _searchCategories[index];
                                    final isSelected = _selectedSearchCategory == cat.id;
                                    final count = sectionCounts[cat.id] ?? 0;
                                    final label = count > 0
                                        ? '${cat.label} · $count'
                                        : cat.label;
                                    return AppChip(
                                      isCompact: true,
                                      icon: cat.icon,
                                      label: label,
                                      isSelected: isSelected,
                                      backgroundColor: colorScheme.surfaceContainerHigh,
                                      selectedBackgroundColor: colorScheme.primaryContainer,
                                      textColor: isSelected
                                          ? colorScheme.onPrimaryContainer
                                          : colorScheme.onSurfaceVariant,
                                      border: BorderSide(
                                        color: isSelected
                                            ? colorScheme.primary
                                            : colorScheme.outlineVariant.withValues(
                                                alpha: isDark ? 0.35 : 0.45,
                                              ),
                                        width: isSelected ? 1.2 : 1.0,
                                      ),
                                      onTap: () {
                                        setState(() {
                                          _selectedSearchCategory = cat.id;
                                        });
                                      },
                                    );
                                  },
                                ),
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity, height: 0),
                  ),
                ),

                // Main Content: Live Search Results OR Grouped Domain Hub Dashboard
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    AppLayout.spaceM,
                    horizontalPad,
                    AppLayout.bottomScrollClearance(context, hasFab: false),
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate(
                      isSearching
                          ? (searchResults.isNotEmpty
                              ? searchResults
                              : [
                                  SettingsEmptySearchCard(
                                    query: _searchQuery,
                                    selectedCategory: _selectedSearchCategory,
                                    totalMatchesInAll: totalMatches,
                                    suggestions: _quickSuggestions,
                                    onShowAllCategories: () =>
                                        setState(() => _selectedSearchCategory = 'All'),
                                    onSuggestionTap: _applySuggestion,
                                  ),
                                ])
                          : reduceMotion
                              ? dashboardGroups
                              : AnimationConfiguration.toStaggeredList(
                                  duration: AppLayout.animShort,
                                  childAnimationBuilder: (widget) => SlideAnimation(
                                    verticalOffset: 14.0,
                                    curve: AppLayout.curveStrongEaseOut,
                                    child: FadeInAnimation(
                                      curve: AppLayout.curveStrongEaseOut,
                                      child: widget,
                                    ),
                                  ),
                                  children: dashboardGroups,
                                ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  ({bool value, ValueChanged<bool> onChanged})? _resolveInlineToggle(
    SettingsIndexItem item,
    SettingsProvider settings,
  ) =>
      switch (item.id) {
        'oled_dark_mode' => (value: settings.oledDarkMode, onChanged: settings.setOledDarkMode),
        'dynamic_color' => (value: settings.useDynamicColor, onChanged: settings.setUseDynamicColor),
        'haptics' => (value: settings.enableHaptics, onChanged: settings.setEnableHaptics),
        'minimal_editor' => (value: settings.minimalEditorMode, onChanged: settings.setMinimalEditorMode),
        'tag_filter_bar' => (value: settings.showTagFilterBar, onChanged: settings.setShowTagFilterBar),
        'clarity_mosaic' => (value: settings.showClarityMosaic, onChanged: settings.setShowClarityMosaic),
        'collapse_completed_checklists' => (
            value: settings.moveCompletedChecklistsToBottom,
            onChanged: settings.setMoveCompletedChecklistsToBottom,
          ),
        'gemini_nano_ai' when settings.isDeviceAiSupported => (
            value: settings.useOnDeviceAi,
            onChanged: settings.setUseOnDeviceAi,
          ),
        'financial_manager' => (
            value: settings.showFinancialManager,
            onChanged: settings.setShowFinancialManager,
          ),
        'sms_import_toggle' => (value: settings.enableSmsImport, onChanged: settings.setEnableSmsImport),
        'budgets_and_goals_toggle' => (
            value: settings.enableBudgetsAndAnalytics,
            onChanged: settings.setEnableBudgetsAndAnalytics,
          ),
        'budget_alerts' => (value: settings.budgetAlertsEnabled, onChanged: settings.setBudgetAlertsEnabled),
        'recurring_rules_toggle' => (
            value: settings.enableRecurringRules,
            onChanged: settings.setEnableRecurringRules,
          ),
        'bill_reminders' => (value: settings.billRemindersEnabled, onChanged: settings.setBillRemindersEnabled),
        'weekly_digest' => (value: settings.weeklyDigestEnabled, onChanged: settings.setWeeklyDigestEnabled),
        'savings_vault' => (value: settings.enableSavingsVault, onChanged: settings.setEnableSavingsVault),
        'split_bills' => (value: settings.showSplitBills, onChanged: settings.setShowSplitBills),
        'milestone_delight' => (
            value: settings.showMilestoneDelight,
            onChanged: settings.setShowMilestoneDelight,
          ),
        'period_tracker' => (
            value: settings.isPeriodTrackerEnabled,
            onChanged: settings.setIsPeriodTrackerEnabled,
          ),
        'discreet_health_mode' => (
            value: settings.isDiscreetHealthMode,
            onChanged: settings.setIsDiscreetHealthMode,
          ),
        'private_lock_screen_notifications' => (
            value: settings.privateLockScreenNotifications,
            onChanged: settings.setPrivateLockScreenNotifications,
          ),
        'screenshot_shield' => (
            value: settings.screenshotShieldEnabled,
            onChanged: settings.setScreenshotShieldEnabled,
          ),
        'hide_widget_data' => (
            value: settings.hideWidgetDataWhenLocked,
            onChanged: settings.setHideWidgetDataWhenLocked,
          ),
        'auto_backup' => (value: settings.autoBackupEnabled, onChanged: settings.setAutoBackupEnabled),
        _ => null,
      };

  List<Widget> _buildSearchResults(
    BuildContext context,
    SettingsProvider settings,
    List<SettingsIndexItem> results,
  ) {
    if (results.isEmpty) return [];

    final colorScheme = Theme.of(context).colorScheme;
    final semanticColors = Theme.of(context).extension<AppSemanticColors>();
    final l10n = AppLocalizations.of(context);
    final sectionMeta = <String, ({String label, IconData icon, Color color})>{
      'Appearance': (
        label: l10n?.appearance ?? 'Appearance & Language',
        icon: Icons.palette_outlined,
        color: colorScheme.primary,
      ),
      'Features': (
        label: l10n?.notesAndEditorWorkspace ?? 'Notes & Writing',
        icon: Icons.edit_note_rounded,
        color: colorScheme.tertiary,
      ),
      'Finances': (
        label: l10n?.financesAndHealthModules ?? 'Finances & Health',
        icon: Icons.account_balance_wallet_outlined,
        color: semanticColors?.success ?? colorScheme.secondary,
      ),
      'Security': (
        label: l10n?.privacyAndSecurity ?? 'Privacy & Security',
        icon: Icons.security_outlined,
        color: colorScheme.primary,
      ),
      'Data': (
        label: l10n?.syncAndBackups ?? 'Sync & Backups',
        icon: Icons.cloud_sync_outlined,
        color: colorScheme.secondary,
      ),
      'About': (
        label: l10n?.about ?? 'About & Help',
        icon: Icons.info_outline_rounded,
        color: colorScheme.onSurfaceVariant,
      ),
    };

    final groupedItems = <String, List<SettingsIndexItem>>{};
    for (final item in results) {
      groupedItems.putIfAbsent(item.section, () => []).add(item);
    }

    return groupedItems.entries.map((entry) {
      final meta = sectionMeta[entry.key] ??
          (
            label: entry.key,
            icon: Icons.settings_outlined,
            color: colorScheme.primary,
          );
      return SettingsSection(
        title: meta.label,
        icon: meta.icon,
        accentColor: meta.color,
        trailingLabel: '${entry.value.length}',
        children: entry.value.map((item) {
          final toggle = _resolveInlineToggle(item, settings);
          if (toggle != null) {
            return SettingsSwitchTile(
              icon: item.icon,
              iconColor: meta.color,
              title: item.title,
              subtitle: item.subtitle,
              highlightQuery: _searchQuery,
              value: toggle.value,
              onChanged: toggle.onChanged,
            );
          }
          return SettingsTile(
            icon: item.icon,
            iconColor: meta.color,
            title: item.title,
            subtitle: item.subtitle,
            highlightQuery: _searchQuery,
            showArrow: true,
            onTap: () => _navigateToSetting(context, item, settings),
          );
        }).toList(),
      );
    }).toList();
  }

  Future<void> _navigateToSetting(
    BuildContext context,
    SettingsIndexItem item,
    SettingsProvider settings,
  ) async {
    AppHaptics.selectionClick();
    switch (item.section.toLowerCase()) {
      case 'appearance':
        if (item.id == 'language') {
          SettingsDialogs.showLanguagePicker(context, settings);
        } else {
          await AppRouter.push(
            context,
            AppearanceSettingsScreen(highlightSettingId: item.id),
          );
        }
        break;
      case 'features':
        if (item.id == 'manage_tags') {
          await AppRouter.push(context, const ManageTagsScreen());
        } else if (item.id == 'offline_voice_input' ||
            item.id == 'voice_language_packs' ||
            item.id == 'system_voice_keyboard' ||
            item.id == 'floating_voice_bubble') {
          await AppRouter.push(
            context,
            VoiceSettingsScreen(highlightSettingId: item.id),
          );
        } else {
          await AppRouter.push(
            context,
            NotesSettingsScreen(highlightSettingId: item.id),
          );
        }
        break;
      case 'finances':
        if (item.id == 'currency') {
          SettingsDialogs.showCurrencyPicker(context, settings);
          break;
        }
        if (item.id == 'period_tracker' ||
            item.id == 'discreet_health_mode' ||
            item.id == 'period_alert_schedule') {
          await AppRouter.push(
            context,
            FinancesSettingsScreen(highlightSettingId: item.id),
          );
          break;
        }
        if (!settings.showFinancialManager) {
          await AppRouter.push(
            context,
            FinancesSettingsScreen(highlightSettingId: item.id),
          );
          break;
        }
        if (item.id == 'sms_rules' || item.id == 'sms_contacts') {
          await AppRouter.push(
            context,
            ModuleLockGate(
              moduleKey: 'finances',
              moduleTitle: 'Finances',
              isLockedSettingEnabled: settings.lockFinances,
              isActive: true,
              child: const SmsRulesScreen(),
            ),
          );
        } else if (item.id == 'categories' || item.id == 'category_budgets') {
          await AppRouter.push(
            context,
            ModuleLockGate(
              moduleKey: 'finances',
              moduleTitle: 'Finances',
              isLockedSettingEnabled: settings.lockFinances,
              isActive: true,
              child: const CategoryManagementScreen(),
            ),
          );
        } else if (item.id == 'recurring_rules') {
          final ok = await ModuleLockGate.ensureUnlocked(
            context,
            settings,
            moduleKey: 'finances',
            moduleTitle: 'Finances',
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
        } else {
          await AppRouter.push(
            context,
            FinancesSettingsScreen(highlightSettingId: item.id),
          );
        }
        break;
      case 'security':
        await AppRouter.push(
          context,
          SecuritySettingsScreen(highlightSettingId: item.id),
        );
        break;
      case 'data':
        if (item.id == 'p2p_sync') {
          await AppRouter.push(context, const P2pSyncScreen());
        } else {
          await AppRouter.push(
            context,
            SyncBackupSettingsScreen(highlightSettingId: item.id),
          );
        }
        break;
      case 'about':
        if (item.id == 'onboarding_replay') {
          await AppRouter.push(context, const OnboardingScreen(isReplay: true));
        } else if (item.id == 'changelog') {
          await AppRouter.push(context, const ChangelogScreen());
        } else {
          await AppRouter.push(
            context,
            AboutSettingsScreen(highlightSettingId: item.id),
          );
        }
        break;
      default:
        break;
    }
  }
}
