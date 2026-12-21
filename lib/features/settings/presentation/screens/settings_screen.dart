import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_chip.dart';
import '../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../core/ui/module_lock_gate.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../widgets/settings_widgets.dart';
import '../../../finances/presentation/screens/category_management_screen.dart';
import '../../../finances/presentation/screens/sms_rules_screen.dart';
import '../../../finances/presentation/widgets/recurring_rules_sheet.dart';
import '../../../finances/providers/financial_manager_provider.dart';
import '../../../notes/presentation/screens/manage_tags_screen.dart';
import '../../../sync/presentation/screens/p2p_sync_screen.dart';
import '../../data/settings_search_index.dart';
import '../../providers/settings_provider.dart';
import 'onboarding_screen.dart';
import '../../../../screens/changelog_screen.dart';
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
  late String _searchQuery;
  String _selectedSearchCategory = 'All';
  String _appVersion = '';

  static const List<({String id, String label})> _searchCategories = [
    (id: 'All', label: 'All'),
    (id: 'Appearance', label: 'Appearance'),
    (id: 'Features', label: 'Notes'),
    (id: 'Finances', label: 'Finances & Health'),
    (id: 'Security', label: 'Security'),
    (id: 'Data', label: 'Sync & Backups'),
    (id: 'About', label: 'About'),
  ];

  @override
  void initState() {
    super.initState();
    _searchQuery = widget.initialQuery ?? '';
    _searchController = TextEditingController(text: _searchQuery);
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semanticColors = theme.extension<AppSemanticColors>();
    final isDark = theme.brightness == Brightness.dark;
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
          final searchResults = isSearching
              ? _buildSearchResults(context, settings)
              : <Widget>[];

          final aiLabel = settings.isGenAiSupported ? 'Gemini Nano' : 'Smart AI';

          final hubs = <({
            String title,
            String subtitle,
            IconData icon,
            Color accentColor,
            VoidCallback onTap,
          })>[
            (
              title: l10n?.appearance ?? 'Appearance & Language',
              subtitle: () {
                final themeLabel = settings.themeMode == ThemeMode.system
                    ? 'Auto theme'
                    : '${SettingsDialogs.getThemeLabel(settings.themeMode)} theme';
                final colorLabel = settings.useDynamicColor ? 'Wallpaper colors' : 'Standard colors';
                final langLabel = settings.selectedLanguageCode == 'system'
                    ? 'System language'
                    : SettingsDialogs.getLanguageDisplayName(settings.selectedLanguageCode);
                return '$themeLabel • $colorLabel • $langLabel';
              }(),
              icon: Icons.palette_outlined,
              accentColor: colorScheme.primary,
              onTap: () => AppRouter.push(context, const AppearanceSettingsScreen()),
            ),
            (
              title: l10n?.notesAndEditorWorkspace ?? 'Notes & Writing',
              subtitle: '${settings.minimalEditorMode ? 'Minimal toolbar' : 'Full toolbar'} • '
                  '${settings.showTagFilterBar ? 'Tag bar on' : 'Clean list'} • '
                  '${settings.trashAutoPurgeDays <= 0 ? 'Keep trash' : '${settings.trashAutoPurgeDays}d trash'}',
              icon: Icons.edit_note_rounded,
              accentColor: colorScheme.tertiary,
              onTap: () => AppRouter.push(context, const NotesSettingsScreen()),
            ),
            (
              title: l10n?.financesAndHealthModules ?? 'Finances & Health',
              subtitle: 'Finances ${settings.showFinancialManager ? 'on (${settings.currencySymbol})' : 'off'} • '
                  'Cycle Tracker ${settings.isPeriodTrackerEnabled ? 'on' : 'off'}',
              icon: Icons.apps_rounded,
              accentColor: financeAccent,
              onTap: () => AppRouter.push(context, const FinancesSettingsScreen()),
            ),
            (
              title: l10n?.privacyAndSecurity ?? l10n?.security ?? 'Privacy & Security',
              subtitle: 'App Lock ${settings.appLockEnabled ? 'on (${SettingsDialogs.getTimeoutLabel(context, settings.appLockTimeout)})' : 'off'} • '
                  '${settings.useBiometrics ? 'Biometrics' : 'Device PIN'}',
              icon: Icons.security_outlined,
              accentColor: colorScheme.primary,
              onTap: () => AppRouter.push(context, const SecuritySettingsScreen()),
            ),
            (
              title: l10n?.syncAndBackups ?? l10n?.backupRestore ?? 'Sync, Backups & Recovery',
              subtitle: 'Wi-Fi sync • ${settings.autoBackupEnabled ? 'Auto-backup (${SettingsDialogs.getFrequencyLabel(settings.autoBackupFrequency)})' : 'Manual backups'} • Restore points',
              icon: Icons.cloud_sync_outlined,
              accentColor: colorScheme.secondary,
              onTap: () => AppRouter.push(context, const SyncBackupSettingsScreen()),
            ),
            (
              title: l10n?.aboutAndDeviceAi ?? l10n?.about ?? 'About & Help',
              subtitle: _appVersion.isNotEmpty
                  ? 'Everything App $_appVersion • What\'s new • Widgets & tips'
                  : 'What\'s new • Widgets, tips & setup guide',
              icon: Icons.info_outline_rounded,
              accentColor: colorScheme.onSurfaceVariant,
              onTap: () => AppRouter.push(context, const AboutSettingsScreen()),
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

                // Search Bar inside Header
                SliverToBoxAdapter(
                  child: Container(
                    margin: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: AppLayout.spaceS,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppLayout.spaceL,
                      vertical: 2.0,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppLayout.radiusMAX),
                      border: Border.all(
                        color: isSearching
                            ? colorScheme.primary.withValues(alpha: 0.5)
                            : colorScheme.outlineVariant.withValues(alpha: isDark ? 0.3 : 0.4),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: isSearching ? colorScheme.primary : colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppLayout.spaceS),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val;
                              });
                            },
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: l10n?.searchSettingsHint ??
                                  '${l10n?.settingsTitle ?? 'Settings'} / ${l10n?.search ?? 'Search'}...',
                              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                              ),
                              filled: false,
                              fillColor: Colors.transparent,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              constraints: const BoxConstraints(minHeight: 48),
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          Tooltip(
                            message: 'Clear search',
                            child: Semantics(
                              button: true,
                              label: 'Clear search',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  AppHaptics.selectionClick();
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                    _selectedSearchCategory = 'All';
                                  });
                                },
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  child: const Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: Icon(Icons.close_rounded, size: 18),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                if (isSearching)
                  SliverToBoxAdapter(
                    child: Container(
                      height: 48,
                      margin: const EdgeInsets.symmetric(vertical: AppLayout.spaceS),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                        itemCount: _searchCategories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: AppLayout.spaceS),
                        itemBuilder: (context, index) {
                          final cat = _searchCategories[index];
                          final isSelected = _selectedSearchCategory == cat.id;
                          return AppChip(
                            label: cat.label,
                            isSelected: isSelected,
                            onTap: () {
                              AppHaptics.selectionClick();
                              setState(() {
                                _selectedSearchCategory = cat.id;
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ),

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
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 48),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.search_off_rounded,
                                          size: 56,
                                          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                                        ),
                                        const SizedBox(height: AppLayout.spaceL),
                                        Text(
                                          l10n?.noSettingsFound(_searchQuery) ??
                                              'No settings matching "$_searchQuery"',
                                          style: theme.textTheme.titleMedium?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: AppLayout.spaceS),
                                        Text(
                                          l10n?.quickSuggestions ?? 'Try searching for:',
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                                          ),
                                        ),
                                        const SizedBox(height: AppLayout.spaceM),
                                        Wrap(
                                          spacing: AppLayout.spaceS,
                                          runSpacing: AppLayout.spaceS,
                                          alignment: WrapAlignment.center,
                                          children: ['SMS', 'Theme', 'OLED', 'Lock', 'Backup', 'Currency', 'Cycle'].map((term) {
                                            return AppChip(
                                              icon: Icons.search_rounded,
                                              label: term,
                                              onTap: () {
                                                AppHaptics.selectionClick();
                                                _searchController.text = term;
                                                setState(() {
                                                  _searchQuery = term;
                                                  _selectedSearchCategory = 'All';
                                                });
                                              },
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ])
                          : AnimationConfiguration.toStaggeredList(
                              duration: AppLayout.animShort,
                              childAnimationBuilder: (widget) => SlideAnimation(
                                verticalOffset: AppLayout.shouldReduceMotion(context) ? 0.0 : 16.0,
                                curve: AppLayout.curveStrongEaseOut,
                                child: FadeInAnimation(
                                  curve: AppLayout.curveStrongEaseOut,
                                  child: widget,
                                ),
                              ),
                              children: [
                                // 0. Top Hero Dashboard Status Card
                                SettingsHeroCard(
                                  isAppLockEnabled: settings.appLockEnabled,
                                  isFinancialManagerEnabled: settings.showFinancialManager,
                                  isPeriodTrackerEnabled: settings.isPeriodTrackerEnabled,
                                  isAiEnabled: settings.isAiActive,
                                  aiLabel: aiLabel,
                                  autoBackupEnabled: settings.autoBackupEnabled,
                                  lastAutoBackupTimeFormatted: settings.lastAutoBackupTime != null
                                      ? SettingsDialogs.formatLastBackupTime(context, settings.lastAutoBackupTime!)
                                      : null,
                                  currentThemeMode: settings.themeMode,
                                  onThemeModeChanged: settings.setThemeMode,
                                  onAppLockTap: () {
                                    AppHaptics.selectionClick();
                                    AppRouter.push(context, const SecuritySettingsScreen());
                                  },
                                  onFinancesTap: () {
                                    AppHaptics.selectionClick();
                                    AppRouter.push(
                                      context,
                                      const FinancesSettingsScreen(highlightSettingId: 'financial_manager'),
                                    );
                                  },
                                  onHealthTap: () {
                                    AppHaptics.selectionClick();
                                    AppRouter.push(
                                      context,
                                      const FinancesSettingsScreen(highlightSettingId: 'period_tracker'),
                                    );
                                  },
                                  onAiTap: () {
                                    AppHaptics.selectionClick();
                                    AppRouter.push(
                                      context,
                                      const NotesSettingsScreen(highlightSettingId: 'gemini_nano_ai'),
                                    );
                                  },
                                  onBackupTap: () {
                                    AppHaptics.selectionClick();
                                    AppRouter.push(context, const SyncBackupSettingsScreen());
                                  },
                                ),

                                // Section Header Label
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: AppLayout.spaceS,
                                    bottom: AppLayout.spaceS,
                                  ),
                                  child: Text(
                                    l10n?.preferencesAndWorkspaces ?? 'Preferences & Workspaces',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.primary,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ),

                                // 6 Connected Domain Hub Cards
                                for (int i = 0; i < hubs.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 2.0),
                                  _buildDomainHubCard(
                                    context: context,
                                    title: hubs[i].title,
                                    subtitle: hubs[i].subtitle,
                                    icon: hubs[i].icon,
                                    accentColor: hubs[i].accentColor,
                                    groupPosition: i == 0
                                        ? AppCardGroupPosition.first
                                        : i == hubs.length - 1
                                            ? AppCardGroupPosition.last
                                            : AppCardGroupPosition.middle,
                                    onTap: hubs[i].onTap,
                                  ),
                                ],
                              ],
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

  Widget _buildDomainHubCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required AppCardGroupPosition groupPosition,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      child: AppCard(
        backgroundColor: isDark
            ? colorScheme.surfaceContainerHigh
            : colorScheme.surfaceContainer,
        border: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.24 : 0.30),
          width: 1.0,
        ),
        groupPosition: groupPosition,
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.spaceL,
          vertical: AppLayout.spaceM + 2,
        ),
        onTap: () {
          AppHaptics.selectionClick();
          onTap();
        },
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: isDark ? 0.20 : 0.12),
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
              ),
              child: Icon(
                icon,
                color: accentColor,
                size: 22,
              ),
            ),
            const SizedBox(width: AppLayout.spaceL),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.25,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppLayout.spaceS),
            Icon(
              Icons.chevron_right_rounded,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSearchResults(BuildContext context, SettingsProvider settings) {
    final results = SettingsSearchIndex.search(
      _searchQuery,
      section: _selectedSearchCategory,
    );

    if (results.isEmpty) return [];

    final colorScheme = Theme.of(context).colorScheme;
    final semanticColors = Theme.of(context).extension<AppSemanticColors>();
    final sectionMeta = <String, ({String label, IconData icon, Color color})>{
      'Appearance': (
        label: 'Appearance & Language',
        icon: Icons.palette_outlined,
        color: colorScheme.primary,
      ),
      'Features': (
        label: 'Notes & Writing',
        icon: Icons.edit_note_rounded,
        color: colorScheme.tertiary,
      ),
      'Finances': (
        label: 'Finances & Health',
        icon: Icons.account_balance_wallet_outlined,
        color: semanticColors?.success ?? colorScheme.secondary,
      ),
      'Security': (
        label: 'Privacy & Security',
        icon: Icons.security_outlined,
        color: colorScheme.primary,
      ),
      'Data': (
        label: 'Sync, Backups & Recovery',
        icon: Icons.cloud_sync_outlined,
        color: colorScheme.secondary,
      ),
      'About': (
        label: 'About & Help',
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
        title: '${meta.label} (${entry.value.length})',
        icon: meta.icon,
        accentColor: meta.color,
        children: entry.value.map((item) {
          return SettingsTile(
            icon: item.icon,
            title: item.title,
            subtitle: item.subtitle,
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
