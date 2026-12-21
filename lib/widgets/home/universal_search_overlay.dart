import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_layout.dart';
import '../../screens/app_lock_screen.dart';
import '../../features/finances/data/transaction_repository.dart';
import '../../features/health/data/period_repository.dart';
import '../../data/transaction_model.dart';
import '../../data/period_log_model.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/notes/providers/note_provider.dart';
import '../../features/finances/presentation/screens/category_management_screen.dart';
import '../../features/finances/presentation/screens/financial_manager_screen.dart';
import '../../features/finances/presentation/screens/sms_contacts_screen.dart';
import '../../features/finances/presentation/screens/sms_rules_screen.dart';
import '../../features/finances/providers/financial_manager_provider.dart';
import '../../features/health/presentation/screens/period_tracker_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/notes/presentation/screens/manage_tags_screen.dart';
import '../../features/notes/presentation/screens/filtered_notes_screen.dart';
import '../../features/sync/presentation/screens/p2p_sync_screen.dart';
import '../../features/finances/presentation/widgets/recurring_rules_sheet.dart';
import '../../services/backup_service.dart';
import '../../services/sms_service.dart';
import '../../core/routes/app_router.dart';
import '../../core/ui/app_card.dart';
import '../../core/ui/app_snack_bar.dart';
import '../../core/ui/edge_fade_mask.dart';
import '../../core/ui/expressive_shape_morph_indicator.dart';
import '../../core/ui/module_lock_gate.dart';
import '../../features/settings/data/settings_search_index.dart';
import '../../utils/app_globals.dart';
import '../skeleton_card.dart';
import 'a2ui_smart_action_card.dart';
import 'keyboard_shortcuts_dialog.dart';
import 'universal_search_result_tiles.dart';

class SettingsSearchResult {
  final String title;
  final String subtitle;
  final String section;
  final IconData icon;
  final List<String> keywords;
  final VoidCallback onTap;
  final Widget? trailingWidget;

  const SettingsSearchResult({
    required this.title,
    required this.subtitle,
    this.section = 'Settings',
    required this.icon,
    required this.keywords,
    required this.onTap,
    this.trailingWidget,
  });
}

class HighlightedText extends StatelessWidget {
  final String text;
  final String query;
  final TextStyle style;
  final TextStyle highlightStyle;
  final int? maxLines;
  final TextOverflow? overflow;

  const HighlightedText({
    super.key,
    required this.text,
    required this.query,
    required this.style,
    required this.highlightStyle,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    if (query.trim().isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      );
    }

    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      );
    }

    final tLower = text.toLowerCase();
    final firstIndex = tLower.indexOf(q);

    if (firstIndex == -1) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      );
    }

    final spans = <TextSpan>[];
    int start = 0;
    int matchIndex = firstIndex;
    while (matchIndex != -1) {
      if (matchIndex > start) {
        spans.add(TextSpan(text: text.substring(start, matchIndex), style: style));
      }
      final end = (matchIndex + q.length).clamp(matchIndex, text.length);
      spans.add(TextSpan(text: text.substring(matchIndex, end), style: highlightStyle));
      start = end;
      matchIndex = tLower.indexOf(q, start);
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start), style: style));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

class UniversalSearchOverlay extends StatefulWidget {
  final String query;

  const UniversalSearchOverlay({super.key, required this.query});

  @override
  State<UniversalSearchOverlay> createState() => _UniversalSearchOverlayState();
}

class _UniversalSearchOverlayState extends State<UniversalSearchOverlay> {
  Future<List<dynamic>>? _searchFuture;
  String _selectedScope =
      'All'; // 'All' | 'Settings' | 'Notes' | 'Finances' | 'Health'
  bool _isTestingSync = false;

  @override
  void initState() {
    super.initState();
    AppLockScreen.moduleSessionEpoch.addListener(_onModuleSessionChanged);
    _updateSearchFuture();
  }

  @override
  void dispose() {
    AppLockScreen.moduleSessionEpoch.removeListener(_onModuleSessionChanged);
    super.dispose();
  }

  void _onModuleSessionChanged() {
    if (!mounted) return;
    setState(() {
      _updateSearchFuture();
    });
  }

  @override
  void didUpdateWidget(covariant UniversalSearchOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _selectedScope = 'All';
      _updateSearchFuture();
    }
  }

  void _updateSearchFuture() {
    final q = widget.query.trim();
    if (q.length < 2) {
      _searchFuture = null;
      return;
    }
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final canSearchFinances = settings.showFinancialManager &&
        !ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances');
    final canSearchHealth = settings.isPeriodTrackerEnabled &&
        !ModuleLockGate.isModuleCurrentlyLocked(settings, 'health');

    _searchFuture = Future.wait([
      canSearchFinances
          ? TransactionRepository.instance.searchTransactions(q)
          : Future.value(<TransactionModel>[]),
      canSearchHealth
          ? PeriodRepository.instance.searchPeriodLogs(q)
          : Future.value(<PeriodLog>[]),
    ]);
  }

  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  bool _fuzzyMatch(String text, String search) {
    if (search.isEmpty) return false;
    final t = text.toLowerCase();
    final q = search.toLowerCase();

    // Fast path 1: Instant substring check
    if (t.contains(q)) return true;

    // Fast path 2: Fuzzy match only for queries >= 4 chars to prevent CPU matrix churn
    if (q.length < 4) return false;

    final words = t.split(_whitespaceRegex);
    for (final word in words) {
      if ((word.length - q.length).abs() > 2) continue;
      if (_fastLevenshtein(word, q) <= 1) return true;
    }
    return false;
  }

  int _fastLevenshtein(String a, String b) {
    if (a == b) return 0;
    final lenA = a.length;
    final lenB = b.length;

    List<int> v0 = List<int>.generate(lenB + 1, (i) => i);
    List<int> v1 = List<int>.filled(lenB + 1, 0);

    for (int i = 0; i < lenA; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < lenB; j++) {
        final cost = (a.codeUnitAt(i) == b.codeUnitAt(j)) ? 0 : 1;
        final del = v0[j + 1] + 1;
        final ins = v1[j] + 1;
        final sub = v0[j] + cost;
        int min = del < ins ? del : ins;
        v1[j + 1] = min < sub ? min : sub;
      }
      for (int k = 0; k <= lenB; k++) {
        v0[k] = v1[k];
      }
    }
    return v1[lenB];
  }

  List<SettingsSearchResult> _searchSettings(BuildContext context, String q) {
    final search = q.trim().toLowerCase();
    if (search.isEmpty) return [];

    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final isFinancesLocked =
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances');
    final isHealthLocked =
        ModuleLockGate.isModuleCurrentlyLocked(settings, 'health');

    void openFinancesFeature(VoidCallback action) {
      if (!settings.showFinancialManager) {
        AppRouter.push(
          context,
          const SettingsScreen(initialQuery: 'Financial Manager'),
        );
        return;
      }
      if (isFinancesLocked) {
        appTabNavigationRequest.value = 'finances';
        return;
      }
      action();
    }

    final matchedIndexItems = SettingsSearchIndex.items.where((item) {
      if (item.id == 'gemini_nano_ai' && !settings.isDeviceAiSupported) {
        return false;
      }
      if ((item.id == 'period_tracker' || item.id == 'discreet_health_mode') &&
          !settings.isPeriodTrackerEnabled) {
        return false;
      }
      if (item.matches(search)) return true;
      return _fuzzyMatch(item.title, search) ||
          _fuzzyMatch(item.subtitle, search) ||
          _fuzzyMatch(item.section, search) ||
          item.keywords.any((k) => _fuzzyMatch(k, search));
    }).toList();

    VoidCallback resolveOnTap(SettingsIndexItem item) {
      switch (item.id) {
        case 'categories':
          return () => openFinancesFeature(
                () => AppRouter.push(context, const CategoryManagementScreen()),
              );
        case 'sms_contacts':
          return () => openFinancesFeature(
                () => AppRouter.push(context, const SmsContactsScreen()),
              );
        case 'sms_rules':
          return () => openFinancesFeature(
                () => AppRouter.push(context, const SmsRulesScreen()),
              );
        case 'recurring_rules':
          return () => openFinancesFeature(() {
                final currency = context.read<SettingsProvider>().currencySymbol;
                RecurringRulesSheet.show(
                  context: context,
                  currency: currency,
                  onRulesUpdated: () {
                    if (!mounted) return;
                    setState(() {
                      _updateSearchFuture();
                    });
                    context.read<FinancialManagerProvider?>()?.loadTransactions();
                    FinancialManagerScreen.refreshNotifier.value++;
                  },
                );
              });
        case 'csv_import_export':
          return () => openFinancesFeature(
                () => BackupService.importTransactionsFromCsv(context),
              );
        case 'p2p_sync':
          return () => AppRouter.push(context, const P2pSyncScreen());
        case 'period_tracker':
          return () {
            if (isHealthLocked) {
              appTabNavigationRequest.value = 'health';
              return;
            }
            AppRouter.push(context, const PeriodTrackerScreen());
          };
        case 'manage_tags':
          return () {
            AppRouter.push(context, const ManageTagsScreen()).then((_) {
              if (context.mounted) {
                context.read<NoteProvider>().refreshNotes();
              }
            });
          };
        default:
          return () => AppRouter.push(
                context,
                SettingsScreen(initialQuery: item.title),
              );
      }
    }

    Widget? resolveTrailing(SettingsIndexItem item) {
      if (item.id == 'app_lock') {
        return Switch(
          value: settings.appLockEnabled,
          onChanged: (val) async {
            if (!val) {
              final auth = LocalAuthentication();
              try {
                final canCheck = await auth.canCheckBiometrics ||
                    await auth.isDeviceSupported();
                if (canCheck) {
                  final didAuth = await AppLockScreen.withLockIgnored(
                    () => auth.authenticate(
                      localizedReason: 'Authenticate to disable App Lock',
                      options: const AuthenticationOptions(
                        stickyAuth: true,
                        biometricOnly: false,
                      ),
                    ),
                  );
                  if (!didAuth) return;
                  await AppLockScreen.resetNativeLockFlag();
                }
              } on PlatformException catch (e) {
                if (e.code != 'NotAvailable' &&
                    e.code != 'PasscodeNotSet' &&
                    e.code != 'NotEnrolled') {
                  return;
                }
              } catch (_) {
                return;
              }
            } else {
              AppLockScreen.unlockSession();
            }
            await settings.setAppLockEnabled(val);
            if (mounted) setState(() {});
          },
        );
      }
      if (item.id == 'sms_auto_sync' && settings.showFinancialManager) {
        return _isTestingSync
            ? const ExpressiveShapeMorphIndicator(
                size: 18,
                semanticLabel: 'Testing SMS sync',
              )
            : OutlinedButton(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () => openFinancesFeature(() async {
                  setState(() => _isTestingSync = true);
                  final messenger = ScaffoldMessenger.of(context);
                  await SmsService.performDailyTransactionSync();
                  if (!mounted || !context.mounted) return;
                  setState(() => _isTestingSync = false);
                  AppSnackBar.showWithMessenger(
                    messenger,
                    context: context,
                    message: 'SMS Auto-Sync check complete',
                    type: SnackBarType.success,
                  );
                }),
                child: const Text('Test'),
              );
      }
      return null;
    }

    final results = matchedIndexItems.map((item) {
      return SettingsSearchResult(
        title: item.title,
        subtitle: item.subtitle,
        section: item.section,
        icon: item.icon,
        keywords: item.keywords,
        onTap: resolveOnTap(item),
        trailingWidget: resolveTrailing(item),
      );
    }).toList();

    // Extra dynamic entries not present in static SettingsSearchIndex
    final extraEntries = <SettingsSearchResult>[
      SettingsSearchResult(
        title: 'Archive',
        subtitle: 'View archived notes',
        section: 'Features',
        icon: Icons.archive_outlined,
        keywords: const ['archive', 'archived', 'hidden notes'],
        onTap: () {
          AppRouter.push(
            context,
            const FilteredNotesScreen(filterType: FilterType.archived),
          ).then((_) {
            if (context.mounted) {
              context.read<NoteProvider>().refreshNotes();
            }
          });
        },
      ),
      SettingsSearchResult(
        title: 'Trash',
        subtitle: 'View deleted notes',
        section: 'Features',
        icon: Icons.delete_outline,
        keywords: const ['trash', 'deleted', 'restore deleted', 'bin', 'purge'],
        onTap: () {
          AppRouter.push(
            context,
            const FilteredNotesScreen(filterType: FilterType.trash),
          ).then((_) {
            if (context.mounted) {
              context.read<NoteProvider>().refreshNotes();
            }
          });
        },
      ),
      SettingsSearchResult(
        title: 'Keyboard Shortcuts',
        subtitle:
            'View hardware keyboard shortcuts for Chromebooks, tablets, and desktops (Ctrl + /)',
        section: 'Shortcuts',
        icon: Icons.keyboard_alt_outlined,
        keywords: const [
          'keyboard',
          'shortcuts',
          'hotkeys',
          'chromebook',
          'laptop',
          'tablet',
          'ctrl',
          'cmd',
        ],
        onTap: () => KeyboardShortcutsDialog.show(context),
      ),
    ];

    for (final extra in extraEntries) {
      if (_fuzzyMatch(extra.title, search) ||
          _fuzzyMatch(extra.subtitle, search) ||
          _fuzzyMatch(extra.section, search) ||
          extra.keywords.any((k) => _fuzzyMatch(k, search))) {
        results.add(extra);
      }
    }

    return results;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.query.trim().isEmpty) return const SizedBox.shrink();
    final settings = context.watch<SettingsProvider>();
    final canShowFinances = settings.showFinancialManager &&
        !ModuleLockGate.isModuleCurrentlyLocked(settings, 'finances');
    final canShowHealth = settings.isPeriodTrackerEnabled &&
        !ModuleLockGate.isModuleCurrentlyLocked(settings, 'health');
    final settingsResults = _searchSettings(context, widget.query);
    final noteProvider = context.watch<NoteProvider>();

    return FutureBuilder<List<dynamic>>(
      future: _searchFuture,
      builder: (context, snapshot) {
        final transactions = canShowFinances
            ? (snapshot.data?[0] as List<TransactionModel>? ?? [])
                .where((t) =>
                    _fuzzyMatch(t.description, widget.query) ||
                    _fuzzyMatch(t.category, widget.query))
                .toList()
            : <TransactionModel>[];
        final periodLogs = canShowHealth
            ? (snapshot.data?[1] as List<PeriodLog>? ?? [])
                .where((p) =>
                    _fuzzyMatch(p.intensity, widget.query) ||
                    _fuzzyMatch(p.notes, widget.query))
                .toList()
            : <PeriodLog>[];
        final noteCount = noteProvider.filteredNotes.length;
        final isWaitingAsync = _searchFuture != null &&
            snapshot.connectionState == ConnectionState.waiting &&
            (canShowFinances || canShowHealth);

        if (isWaitingAsync && settingsResults.isEmpty && noteCount == 0) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    A2uiSmartActionCard(
                      query: widget.query,
                      onActionExecuted: () {
                        noteProvider.setSearchQuery('');
                      },
                    ),
                    const SkeletonCard.searchRow(),
                    const SkeletonCard.searchRow(),
                  ],
                ),
              ),
            ),
          );
        }

        if (settingsResults.isEmpty &&
            transactions.isEmpty &&
            periodLogs.isEmpty &&
            noteCount == 0) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    A2uiSmartActionCard(
                      query: widget.query,
                      onActionExecuted: () {
                        noteProvider.setSearchQuery('');
                      },
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24.0, vertical: 40.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 64,
                              color: Theme.of(context).colorScheme.outlineVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No results found',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Try searching with a different keyword',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            OutlinedButton.icon(
                              onPressed: () {
                                noteProvider.setSearchQuery('');
                              },
                              icon: const Icon(Icons.clear),
                              label: const Text('Clear Search'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: AppLayout.bottomScrollClearance(context)),
                  ],
                ),
              ),
            ),
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  A2uiSmartActionCard(
                    query: widget.query,
                    onActionExecuted: () {
                      noteProvider.setSearchQuery('');
                    },
                  ),
                  // ── Category Filter Chips Bar (Scope Selection) ─────────────
                  EdgeFadeMask(
                    axis: EdgeFadeAxis.horizontalRight,
                    fadeColor: Theme.of(context).colorScheme.surface,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildScopeChip(
                              'All',
                              settingsResults.length +
                                  noteCount +
                                  transactions.length +
                                  periodLogs.length),
                          if (noteCount > 0) _buildScopeChip('Notes', noteCount),
                          if (settingsResults.isNotEmpty)
                            _buildScopeChip('Settings', settingsResults.length),
                          if (transactions.isNotEmpty)
                            _buildScopeChip('Finances', transactions.length),
                          if (periodLogs.isNotEmpty)
                            _buildScopeChip('Health', periodLogs.length),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Results Sections ────────────────────────────────────────
                  if ((_selectedScope == 'All' || _selectedScope == 'Notes') &&
                      noteCount > 0) ...[
                    const SearchSectionHeader(
                        title: 'Notes', icon: Icons.notes_rounded),
                    const SizedBox(height: 8),
                    ...List.generate(
                      noteProvider.filteredNotes.length,
                      (i) => SearchNoteCard(
                        note: noteProvider.filteredNotes[i],
                        query: widget.query,
                        groupPosition:
                            _groupPosition(i, noteProvider.filteredNotes.length),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if ((_selectedScope == 'All' || _selectedScope == 'Settings') &&
                      settingsResults.isNotEmpty) ...[
                    const SearchSectionHeader(
                        title: 'Settings & Tools',
                        icon: Icons.settings_outlined),
                    const SizedBox(height: 8),
                    ...List.generate(
                      settingsResults.length,
                      (i) => SearchSettingsCard(
                        result: settingsResults[i],
                        query: widget.query,
                        groupPosition: _groupPosition(i, settingsResults.length),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if ((_selectedScope == 'All' || _selectedScope == 'Finances') &&
                      transactions.isNotEmpty) ...[
                    const SearchSectionHeader(
                        title: 'Financial Transactions',
                        icon: Icons.account_balance_wallet_outlined),
                    const SizedBox(height: 8),
                    ...List.generate(
                      transactions.length,
                      (i) => SearchTransactionCard(
                        transaction: transactions[i],
                        query: widget.query,
                        groupPosition: _groupPosition(i, transactions.length),
                        onReturned: () {
                          if (!mounted) return;
                          setState(() {
                            _updateSearchFuture();
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if ((_selectedScope == 'All' || _selectedScope == 'Health') &&
                      periodLogs.isNotEmpty) ...[
                    const SearchSectionHeader(
                        title: 'Health Logs',
                        icon: Icons.health_and_safety_outlined),
                    const SizedBox(height: 8),
                    ...List.generate(
                      periodLogs.length,
                      (i) => SearchPeriodLogCard(
                        log: periodLogs[i],
                        query: widget.query,
                        groupPosition: _groupPosition(i, periodLogs.length),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (isWaitingAsync) ...[
                    const SkeletonCard.searchRow(),
                    const SizedBox(height: 12),
                  ],
                  SizedBox(height: AppLayout.bottomScrollClearance(context)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  AppCardGroupPosition _groupPosition(int index, int length) {
    if (length <= 1) return AppCardGroupPosition.single;
    if (index == 0) return AppCardGroupPosition.first;
    if (index == length - 1) return AppCardGroupPosition.last;
    return AppCardGroupPosition.middle;
  }

  Widget _buildScopeChip(String label, int count) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: SearchScopeChip(
        label: label,
        count: count,
        isSelected: _selectedScope == label,
        onTap: () => setState(() => _selectedScope = label),
      ),
    );
  }
}
