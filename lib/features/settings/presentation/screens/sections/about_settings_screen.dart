import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import '../../../../../core/services/app_haptics.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/ui/app_bottom_sheet.dart';
import '../../../../../core/ui/app_card.dart';
import '../../../../../core/ui/app_snack_bar.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../screens/changelog_screen.dart';
import '../../../../../services/notification_service.dart';
import '../../../../../utils/app_constants.dart';
import '../../../../../utils/widget_helper.dart';
import '../../../../../core/routes/app_router.dart';
import '../../../../../widgets/home/home_tip_card.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../onboarding_screen.dart';
import '../settings_dialogs.dart';

class AboutSettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const AboutSettingsScreen({super.key, this.highlightSettingId});

  @override
  State<AboutSettingsScreen> createState() => _AboutSettingsScreenState();
}

class _AboutSettingsScreenState extends State<AboutSettingsScreen> {
  String? _activeHighlightId;
  Timer? _highlightTimer;
  bool _showAdvanced = false;
  late final Future<PackageInfo> _packageInfoFuture;

  @override
  void initState() {
    super.initState();
    _packageInfoFuture = SettingsDialogs.getPackageInfo();
    _activeHighlightId = widget.highlightSettingId;
    if (_activeHighlightId == 'test_notifications') {
      _showAdvanced = true;
    }
    if (_activeHighlightId != null) {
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

  Future<void> _requestPinWidget(BuildContext context, String widgetType) async {
    AppHaptics.mediumImpact();
    final l10n = AppLocalizations.of(context);
    final pinned = await WidgetHelper.requestPinWidget(widgetType);
    if (!context.mounted) return;
    AppSnackBar.showInfo(
      context,
      message: pinned
          ? (l10n?.pinWidgetSent ?? 'Pin request sent to your launcher')
          : (l10n?.pinWidgetUnsupported ??
              'Launcher pinning not supported. Add from your home screen widget menu.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    bool showFinances = true;
    try {
      showFinances = context.watch<SettingsProvider>().showFinancialManager;
    } catch (_) {}

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          ExpressiveSliverAppBar(
            titleText: l10n?.aboutAndDeviceAi ?? l10n?.about ?? 'About & Help',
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
                if (!kIsWeb && Platform.isAndroid)
                  SettingsSection(
                    title: 'Home Screen Widgets',
                    icon: Icons.widgets_outlined,
                    accentColor: colorScheme.secondary,
                    children: [
                      SettingsTile(
                        icon: Icons.checklist_rtl_rounded,
                        iconColor: colorScheme.primary,
                        title: 'Tasks & Notes Widget',
                        subtitle: 'Interactive checklist with 1-tap completion and list switcher',
                        isHighlighted: _activeHighlightId == 'home_screen_widgets',
                        trailing: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(64, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: () => _requestPinWidget(context, 'todo'),
                          child: Text(l10n?.pinAction ?? 'Pin'),
                        ),
                        onTap: () => _requestPinWidget(context, 'todo'),
                      ),
                      if (showFinances)
                        SettingsTile(
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: colorScheme.secondary,
                          title: 'Finances Widget',
                          subtitle: 'Daily and monthly balances with spending pace sparkline',
                          isHighlighted: _activeHighlightId == 'home_screen_widgets',
                          trailing: FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(64, 48),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            onPressed: () => _requestPinWidget(context, 'finance'),
                            child: Text(l10n?.pinAction ?? 'Pin'),
                          ),
                          onTap: () => _requestPinWidget(context, 'finance'),
                        ),
                    ],
                  ),
                SettingsSection(
                  title: 'Guides & Updates',
                  icon: Icons.explore_outlined,
                  accentColor: colorScheme.primary,
                  children: [
                    SettingsTile(
                      icon: Icons.lightbulb_outline_rounded,
                      iconColor: colorScheme.tertiary,
                      title: 'Tips & Gestural Shortcuts',
                      subtitle: 'Discover pro gestures, shortcuts, and time-savers',
                      isHighlighted: _activeHighlightId == 'tips_and_gestures',
                      showArrow: true,
                      onTap: () => _showTipsSheet(context),
                    ),
                    SettingsTile(
                      icon: Icons.rocket_launch_outlined,
                      iconColor: colorScheme.secondary,
                      title: 'Replay Setup & Intro',
                      subtitle: 'Revisit theme, modules, and welcome tour',
                      isHighlighted: _activeHighlightId == 'onboarding_replay',
                      showArrow: true,
                      onTap: () {
                        AppRouter.push(context, const OnboardingScreen(isReplay: true));
                      },
                    ),
                    SettingsTile(
                      icon: Icons.history_rounded,
                      iconColor: colorScheme.primary,
                      title: 'What\'s New / Changelog',
                      subtitle: 'View recent features and improvements',
                      isHighlighted: _activeHighlightId == 'changelog',
                      showArrow: true,
                      onTap: () => AppRouter.push(context, const ChangelogScreen()),
                    ),
                  ],
                ),
                SettingsSection(
                  title: 'Feedback & App Info',
                  icon: Icons.info_outline_rounded,
                  accentColor: colorScheme.onSurfaceVariant,
                  children: [
                    SettingsTile(
                      icon: Icons.star_outline_rounded,
                      iconColor: colorScheme.tertiary,
                      title: 'Rate & Feedback',
                      subtitle: defaultTargetPlatform == TargetPlatform.iOS
                          ? 'Love the app? Rate us on the App Store'
                          : 'Love the app? Rate us on the Play Store',
                      isHighlighted: _activeHighlightId == 'rate_feedback',
                      trailing: Icon(
                        Icons.open_in_new_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onTap: () {
                        if (defaultTargetPlatform == TargetPlatform.iOS) {
                          InAppReview.instance.requestReview();
                        } else {
                          SettingsDialogs.launchExternalUrl(
                            'https://play.google.com/store/apps/details?id=com.saadhjawwadh.notebook',
                          );
                        }
                      },
                    ),
                    FutureBuilder<PackageInfo>(
                      future: _packageInfoFuture,
                      builder: (context, snapshot) {
                        final version = snapshot.hasData
                            ? 'v${snapshot.data!.version}+${snapshot.data!.buildNumber}'
                            : 'Everything App';
                        return SettingsTile(
                          icon: Icons.info_outline_rounded,
                          iconColor: colorScheme.tertiary,
                          title: 'Version',
                          subtitle: version,
                          showArrow: true,
                          onTap: () => SettingsDialogs.launchExternalUrl(AppConstants.releaseUrl),
                        );
                      },
                    ),
                  ],
                ),
                // Collapsed Advanced / Troubleshooting disclosure
                AppCard(
                  backgroundColor: colorScheme.surfaceContainer,
                  borderRadius: settingsCardOuterRadius,
                  border: BorderSide(
                    color: colorScheme.outlineVariant.withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.28 : 0.34,
                    ),
                    width: 1.0,
                  ),
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: _showAdvanced,
                      onExpansionChanged: (expanded) {
                        AppHaptics.selectionClick();
                        setState(() => _showAdvanced = expanded);
                      },
                      leading: Icon(Icons.build_outlined, size: 20, color: colorScheme.onSurfaceVariant),
                      title: Text(
                        'Advanced & Troubleshooting',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      children: [
                        SettingsTile(
                          icon: Icons.notifications_active_outlined,
                          iconColor: colorScheme.primary,
                          title: 'Test Notifications',
                          subtitle: 'Send a sample alert to check notification permissions',
                          isHighlighted: _activeHighlightId == 'test_notifications',
                          showArrow: true,
                          onTap: () async {
                            AppHaptics.selectionClick();
                            await NotificationService.showTestNotification();
                            if (context.mounted) {
                              AppSnackBar.showInfo(
                                context,
                                message: 'Sample notification sent. Check your notification shade.',
                                duration: const Duration(seconds: 2),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  void _showTipsSheet(BuildContext context) {
    AppHaptics.selectionClick();
    final tips = HomeTipCard.getCatalog(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    AppBottomSheet.show(
      context: context,
      title: 'Tips & Gestural Shortcuts',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          itemCount: tips.length,
          separatorBuilder: (_, __) => Divider(
            height: 1,
            color: colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
          itemBuilder: (ctx, index) {
            final tip = tips[index];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppLayout.spaceM),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(AppLayout.radiusM),
                    ),
                    child: Icon(tip.icon, size: 20, color: colorScheme.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tip.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tip.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                        if (tip.actionLabel != null && tip.onAction != null) ...[
                          const SizedBox(height: 4),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(48, 48),
                              alignment: AlignmentDirectional.centerStart,
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              tip.onAction!();
                            },
                            child: Text(tip.actionLabel!),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
