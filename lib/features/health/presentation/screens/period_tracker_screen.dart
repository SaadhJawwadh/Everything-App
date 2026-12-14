import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../../../core/services/app_haptics.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../widgets/skeleton_card.dart';
import 'package:note_taking_app/features/settings/presentation/screens/settings_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import '../../providers/period_tracker_provider.dart';
import '../widgets/cycle_phase_hero_card.dart';
import '../widgets/cycle_insights_card.dart';
import '../widgets/period_log_dashboard_card.dart';
import '../widgets/period_calendar_card.dart';
import '../widgets/daily_health_log_sheet.dart';
import '../widgets/period_log_editor_sheet.dart';
import '../../../../l10n/app_localizations.dart';
import '../widgets/cycle_history_and_correlations_card.dart';
import '../widgets/period_alert_preferences_sheet.dart';

class PeriodTrackerScreen extends StatefulWidget {
  static final ValueNotifier<DateTime?> openLogEditorNotifier = ValueNotifier<DateTime?>(null);
  static final ValueNotifier<int> openWellnessLogNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> selectTodayNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<DateTime?> focusDayNotifier = ValueNotifier<DateTime?>(null);

  const PeriodTrackerScreen({super.key});

  @override
  State<PeriodTrackerScreen> createState() => _PeriodTrackerScreenState();
}

class _PeriodTrackerScreenState extends State<PeriodTrackerScreen> {
  DateTime _focusedDay = DateTime.utc(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  DateTime? _selectedDay;
  bool _isPeeking = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    PeriodTrackerScreen.openLogEditorNotifier.addListener(_handleLogEditorNotifier);
    PeriodTrackerScreen.openWellnessLogNotifier.addListener(_handleWellnessLogNotifier);
    PeriodTrackerScreen.selectTodayNotifier.addListener(_handleSelectTodayNotifier);
    PeriodTrackerScreen.focusDayNotifier.addListener(_handleFocusDayNotifier);
  }

  void _handleWellnessLogNotifier() {
    if (!mounted) return;
    final day = _selectedDay ?? _focusedDay;
    final provider = context.read<PeriodTrackerProvider>();
    final existing = provider.getDailyLogForDay(day);
    DailyHealthLogSheet.show(
      context: context,
      day: day,
      existingLog: existing,
      provider: provider,
    );
  }

  void _handleFocusDayNotifier() {
    if (!mounted) return;
    final day = PeriodTrackerScreen.focusDayNotifier.value;
    if (day != null) {
      final target = DateTime.utc(day.year, day.month, day.day);
      setState(() {
        _focusedDay = target;
        _selectedDay = target;
      });
      PeriodTrackerScreen.focusDayNotifier.value = null;
    }
  }

  void _handleSelectTodayNotifier() {
    if (!mounted) return;
    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    setState(() {
      _focusedDay = todayUtc;
      _selectedDay = todayUtc;
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: AppLayout.animDefault,
        curve: AppLayout.curveStrongEaseInOut,
      );
    }
  }

  void _handleLogEditorNotifier() {
    final date = PeriodTrackerScreen.openLogEditorNotifier.value;
    if (date != null && mounted) {
      PeriodTrackerScreen.openLogEditorNotifier.value = null; // consume
      final provider = context.read<PeriodTrackerProvider>();
      PeriodLogEditorSheet.show(
        context: context,
        defaultStartDate: date,
        provider: provider,
      );
    }
  }

  @override
  void dispose() {
    PeriodTrackerScreen.openLogEditorNotifier.removeListener(_handleLogEditorNotifier);
    PeriodTrackerScreen.openWellnessLogNotifier.removeListener(_handleWellnessLogNotifier);
    PeriodTrackerScreen.selectTodayNotifier.removeListener(_handleSelectTodayNotifier);
    PeriodTrackerScreen.focusDayNotifier.removeListener(_handleFocusDayNotifier);
    _scrollController.dispose();
    super.dispose();
  }

  Color _resolvePhaseColor(BuildContext context, String phase) {
    final semantic = Theme.of(context).extension<AppSemanticColors>();
    switch (phase) {
      case 'Menstrual Phase':
        return semantic?.phaseMenstrual ?? const Color(0xFFD32F2F);
      case 'Follicular Phase':
        return semantic?.phaseFollicular ?? const Color(0xFF1976D2);
      case 'Ovulatory Phase':
        return semantic?.phaseOvulatory ?? const Color(0xFFF57C00);
      case 'Luteal Phase':
        return semantic?.phaseLuteal ?? const Color(0xFF7B1FA2);
      default:
        return Theme.of(context).colorScheme.outline;
    }
  }

  void _showPhaseGuideDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    final l10n = AppLocalizations.of(context);

    final phases = [
      (
        l10n?.menstrualPhase ?? 'Menstrual Phase',
        l10n?.menstrualPhaseDays ?? 'Days 1–5',
        l10n?.menstrualPhaseDesc ?? 'Uterine lining sheds. Energy is lower; prioritize rest, hydration, and gentle movement.',
        semantic?.phaseMenstrual ?? const Color(0xFFD32F2F),
        Icons.water_drop_rounded,
      ),
      (
        l10n?.follicularPhase ?? 'Follicular Phase',
        l10n?.follicularPhaseDays ?? 'Days 6–13',
        l10n?.follicularPhaseDesc ?? 'Estrogen rises as follicles mature. Energy, mood, and creative focus naturally peak.',
        semantic?.phaseFollicular ?? const Color(0xFF1976D2),
        Icons.wb_sunny_rounded,
      ),
      (
        l10n?.ovulatoryPhase ?? 'Ovulatory Phase',
        l10n?.ovulatoryPhaseDays ?? 'Days 14–16',
        l10n?.ovulatoryPhaseDesc ?? 'Luteinizing hormone surge triggers egg release. Peak confidence, social energy, and fertility.',
        semantic?.phaseOvulatory ?? const Color(0xFFF57C00),
        Icons.local_fire_department_rounded,
      ),
      (
        l10n?.lutealPhase ?? 'Luteal Phase',
        l10n?.lutealPhaseDays ?? 'Days 17–28',
        l10n?.lutealPhaseDesc ?? 'Progesterone rises. Energy turns inward; PMS symptoms may occur. Prioritize winding down.',
        semantic?.phaseLuteal ?? const Color(0xFF7B1FA2),
        Icons.nightlight_round,
      ),
    ];

    AppBottomSheet.show(
      context: context,
      title: l10n?.cyclePhaseGuide ?? 'Cycle Phase Guide',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: phases.map((p) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.$4.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppLayout.radiusM),
                border: Border.all(color: p.$4.withValues(alpha: 0.25), width: 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: p.$4.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(p.$5, color: p.$4, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.$1,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: p.$4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              p.$2,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          p.$3,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
      actions: [
        FilledButton.tonal(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PeriodTrackerProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return Scaffold(
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  SkeletonCard(height: 64),
                  SizedBox(height: 12),
                  SkeletonCard(height: 180),
                  SizedBox(height: 12),
                  SkeletonCard(height: 120),
                  SizedBox(height: 12),
                  SkeletonCard(height: 320),
                ],
              ),
            ),
          );
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;
        final phaseColor = _resolvePhaseColor(context, provider.currentPhase);
        final settings = context.watch<SettingsProvider>();
        final l10n = AppLocalizations.of(context);
        final isDiscreet = settings.isDiscreetHealthMode;
        final reduceMotion = AppLayout.shouldReduceMotion(context);
        final isDualPane = MediaQuery.sizeOf(context).width >= AppLayout.breakpointMedium;
        final mediaPadding = MediaQuery.paddingOf(context);
        final cycleLengths = provider.cycleHistory
            .map((e) => e.cycleLengthDays)
            .whereType<int>()
            .toList()
            .reversed
            .toList();

        final daysUntilNext = provider.daysUntilNext;
        final predictionStatus = provider.isPeriodActive
            ? 'Period Ongoing'
            : (daysUntilNext == null
                ? 'Not enough data'
                : (daysUntilNext == 0
                    ? 'Period expected today'
                    : (daysUntilNext > 0
                        ? 'Period in $daysUntilNext ${daysUntilNext == 1 ? 'day' : 'days'}'
                        : 'Period overdue by ${daysUntilNext.abs()} ${daysUntilNext.abs() == 1 ? 'day' : 'days'}')));

        final calendarCard = PeriodCalendarCard(
          focusedDay: _focusedDay,
          selectedDay: _selectedDay,
          provider: provider,
          isDiscreetMode: isDiscreet,
          onDaySelected: (selected, focused) {
            AppHaptics.selectionClick();
            setState(() {
              _selectedDay = selected;
              _focusedDay = focused;
            });
          },
          onPageChanged: (focused) {
            setState(() {
              _focusedDay = focused;
            });
          },
        );

        final dashboardCard = PeriodLogDashboardCard(
          selectedDay: _selectedDay ?? _focusedDay,
          provider: provider,
          isDiscreetMode: isDiscreet,
        );

        final insightsCard = CycleInsightsCard(
          stats: provider.cycleStats,
          isDiscreetMode: isDiscreet,
          recentCycleLengths: cycleLengths,
        );

        final historyCard = CycleHistoryAndCorrelationsCard(
          provider: provider,
          isDiscreetMode: isDiscreet,
        );

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: RefreshIndicator(
            onRefresh: () => provider.loadData(),
            child: AnimationLimiter(
              child: CustomScrollView(
                controller: _scrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(600.0),
                slivers: [
                  // ── Seamless Borderless Top Bar ────────────────────────────
                  SliverAppBar(
                    pinned: true,
                    floating: false,
                    snap: false,
                    primary: false,
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    toolbarHeight: mediaPadding.top +
                        MediaQuery.textScalerOf(context).scale(72.0).clamp(72.0, 92.0),
                    titleSpacing: 0,
                    automaticallyImplyLeading: false,
                    flexibleSpace: Material(
                      color: colorScheme.surfaceContainerLow,
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(
                          top: mediaPadding.top + 6,
                          start: 16 + mediaPadding.left,
                          end: 16 + mediaPadding.right,
                          bottom: 6,
                        ),
                        child: SizedBox(
                          height: MediaQuery.textScalerOf(context).scale(60.0).clamp(60.0, 80.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isDiscreet ? 'Wellness Tracker' : 'Period Tracker',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Semantics(
                                      button: true,
                                      label: 'View cycle phase guide and details',
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                                        onTap: () {
                                          _showPhaseGuideDialog(context);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                                          decoration: BoxDecoration(
                                            color: phaseColor.withValues(alpha: isDark ? 0.22 : 0.16),
                                            borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                                            border: Border.all(
                                              color: phaseColor.withValues(alpha: 0.35),
                                              width: 1.0,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.spa_rounded,
                                                size: 13,
                                                color: phaseColor,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  isDiscreet
                                                      ? 'Wellness Insights'
                                                      : (provider.currentCycleDay != null
                                                          ? 'Day ${provider.currentCycleDay} • ${provider.currentPhase}'
                                                          : provider.currentPhase),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: theme.textTheme.bodySmall?.copyWith(
                                                    color: phaseColor,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    fontFeatures: const [FontFeature.tabularFigures()],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              Icon(
                                                Icons.keyboard_arrow_down_rounded,
                                                size: 13,
                                                color: phaseColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.today_outlined),
                                tooltip: l10n?.todayLabel ?? 'Today',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                onPressed: () async {
                                  final now = DateTime.now();
                                  final todayUtc = DateTime.utc(now.year, now.month, now.day);
                                  setState(() {
                                    _focusedDay = todayUtc;
                                    _selectedDay = todayUtc;
                                  });
                                  if (_scrollController.hasClients) {
                                    await _scrollController.animateTo(
                                      0,
                                      duration: AppLayout.animDefault,
                                      curve: AppLayout.curveStrongEaseInOut,
                                    );
                                  }
                                },
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded),
                                tooltip: 'Health Tools',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                elevation: 3,
                                shadowColor: colorScheme.shadow.withValues(alpha: 0.15),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(AppLayout.radiusXL),
                                  side: BorderSide(
                                    color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                                    width: 1,
                                  ),
                                ),
                                color: colorScheme.surfaceContainerHigh,
                                onSelected: (value) {
                                  if (value == 'toggle_discreet') {
                                    AppHaptics.lightImpact();
                                    context.read<SettingsProvider>().setIsDiscreetHealthMode(!isDiscreet);
                                  } else if (value == 'log_period') {
                                    PeriodLogEditorSheet.show(
                                      context: context,
                                      defaultStartDate: _selectedDay ?? DateTime.now(),
                                      provider: provider,
                                    );
                                  } else if (value == 'phase_guide') {
                                    _showPhaseGuideDialog(context);
                                  } else if (value == 'alert_prefs') {
                                    PeriodAlertPreferencesSheet.show(context);
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  PopupMenuItem(
                                    value: 'toggle_discreet',
                                    height: 48,
                                    child: Row(
                                      children: [
                                        Icon(
                                          isDiscreet ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                                          size: 20,
                                          color: colorScheme.primary,
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          isDiscreet ? 'Disable Discreet Mode' : 'Discreet Privacy Mode',
                                          style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                                color: colorScheme.onSurface,
                                                fontWeight: FontWeight.w500,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'log_period',
                                    height: 48,
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_calendar_rounded, size: 20, color: colorScheme.primary),
                                        const SizedBox(width: 12),
                                        Text('Log Cycle & Symptoms', style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'phase_guide',
                                    height: 48,
                                    child: Row(
                                      children: [
                                        Icon(Icons.menu_book_rounded, size: 20, color: colorScheme.onSurfaceVariant),
                                        const SizedBox(width: 12),
                                        Text('Cycle Phase Guide', style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface, fontWeight: FontWeight.w500)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'alert_prefs',
                                    height: 48,
                                    child: Row(
                                      children: [
                                        Icon(Icons.notifications_active_outlined, size: 20, color: colorScheme.primary),
                                        const SizedBox(width: 12),
                                        Text(
                                          l10n?.reminderSettings ?? 'Alert Preferences',
                                          style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                                color: colorScheme.onSurface,
                                                fontWeight: FontWeight.w500,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              IconButton(
                                icon: const Icon(Icons.settings_outlined),
                                tooltip: l10n?.settingsTitle ?? 'Settings',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                onPressed: () {
                                  AppRouter.push(context, const SettingsScreen())
                                      .then((_) => provider.loadData());
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // ── Hero Moon Phase Card ──────────────────────────────────
                  SliverToBoxAdapter(
                    child: AnimationConfiguration.staggeredList(
                      position: 0,
                      duration: AppLayout.animShort,
                      child: SlideAnimation(
                        verticalOffset: reduceMotion ? 0.0 : 16.0,
                        curve: AppLayout.curveStrongEaseOut,
                        child: FadeInAnimation(
                          curve: AppLayout.curveStrongEaseOut,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: CyclePhaseHeroCard(
                              phase: provider.currentPhase,
                              description: provider.phaseDescription,
                              cycleDay: provider.currentCycleDay,
                              avgCycleLength: provider.avgCycleLength,
                              phaseColor: phaseColor,
                              predictionStatus: predictionStatus,
                              isDiscreetMode: isDiscreet,
                              isRevealed: _isPeeking,
                              onToggleReveal: () => setState(() => _isPeeking = !_isPeeking),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  if (isDualPane)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          12,
                          16,
                          AppLayout.bottomScrollClearance(context),
                        ),
                        child: FocusTraversalGroup(
                          policy: OrderedTraversalPolicy(),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: FocusTraversalGroup(
                                  policy: OrderedTraversalPolicy(),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      calendarCard,
                                      const SizedBox(height: 12),
                                      insightsCard,
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: 5,
                                child: FocusTraversalGroup(
                                  policy: OrderedTraversalPolicy(),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      dashboardCard,
                                      const SizedBox(height: 12),
                                      historyCard,
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    // ── Period & Ovulation Calendar Card ──────────────────
                    SliverToBoxAdapter(
                      child: AnimationConfiguration.staggeredList(
                        position: 1,
                        duration: AppLayout.animShort,
                        child: SlideAnimation(
                          verticalOffset: reduceMotion ? 0.0 : 16.0,
                          curve: AppLayout.curveStrongEaseOut,
                          child: FadeInAnimation(
                            curve: AppLayout.curveStrongEaseOut,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: calendarCard,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ── Selected-Day Logging Dashboard Card ───────────────
                    SliverToBoxAdapter(
                      child: AnimationConfiguration.staggeredList(
                        position: 2,
                        duration: AppLayout.animShort,
                        child: SlideAnimation(
                          verticalOffset: reduceMotion ? 0.0 : 16.0,
                          curve: AppLayout.curveStrongEaseOut,
                          child: FadeInAnimation(
                            curve: AppLayout.curveStrongEaseOut,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: dashboardCard,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ── Cycle Statistical Insights Card ───────────────────
                    SliverToBoxAdapter(
                      child: AnimationConfiguration.staggeredList(
                        position: 3,
                        duration: AppLayout.animShort,
                        child: SlideAnimation(
                          verticalOffset: reduceMotion ? 0.0 : 16.0,
                          curve: AppLayout.curveStrongEaseOut,
                          child: FadeInAnimation(
                            curve: AppLayout.curveStrongEaseOut,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: insightsCard,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // ── Cycle History & Phase-Symptom Correlations ─────────
                    SliverToBoxAdapter(
                      child: AnimationConfiguration.staggeredList(
                        position: 4,
                        duration: AppLayout.animShort,
                        child: SlideAnimation(
                          verticalOffset: reduceMotion ? 0.0 : 16.0,
                          curve: AppLayout.curveStrongEaseOut,
                          child: FadeInAnimation(
                            curve: AppLayout.curveStrongEaseOut,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                AppLayout.bottomScrollClearance(context),
                              ),
                              child: historyCard,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
