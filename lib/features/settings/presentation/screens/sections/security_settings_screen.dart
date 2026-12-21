import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:local_auth/local_auth.dart';
import '../../../../../core/theme/app_layout.dart';
import '../../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../../screens/app_lock_screen.dart';
import '../../../../../widgets/settings_widgets.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../../providers/settings_provider.dart';
import '../settings_dialogs.dart';

class SecuritySettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const SecuritySettingsScreen({super.key, this.highlightSettingId});

  static Future<bool> _confirmDisableLockAuth(String reason) async {
    final auth = LocalAuthentication();
    try {
      final canCheck = await auth.canCheckBiometrics ||
          await auth.isDeviceSupported();
      if (!canCheck) return true;
      final didAuth = await AppLockScreen.withLockIgnored(
        () => auth.authenticate(
          localizedReason: reason,
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        ),
      );
      if (didAuth) {
        await AppLockScreen.resetNativeLockFlag();
      }
      return didAuth;
    } on PlatformException catch (e) {
      // Only allow bypass if the device has no enrolled credentials.
      if (e.code == 'NotAvailable' ||
          e.code == 'PasscodeNotSet' ||
          e.code == 'NotEnrolled') {
        return true;
      }
      debugPrint('Auth error disabling lock: $e');
      return false;
    } catch (e) {
      debugPrint('Auth error disabling lock: $e');
      return false;
    }
  }

  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen> {
  String? _activeHighlightId;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _activeHighlightId = widget.highlightSettingId;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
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
                titleText: l10n?.privacyAndSecurity ?? l10n?.security ?? 'Privacy & Security',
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
                      title: 'App Lock & Biometrics',
                      icon: Icons.security_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsSwitchTile(
                          icon: Icons.lock_outline,
                          iconColor: colorScheme.primary,
                          title: 'App Lock',
                          subtitle: l10n?.appLockSubtitle ??
                              'Require unlock to open the app. Home screen widgets still stay visible.',
                          isHighlighted: _activeHighlightId == 'app_lock',
                          value: settings.appLockEnabled,
                          onChanged: (enabled) async {
                            if (!enabled) {
                              final ok = await SecuritySettingsScreen._confirmDisableLockAuth(
                                l10n?.appLockAuthReason ??
                                    'Authenticate to disable App Lock',
                              );
                              if (!ok) return;
                            } else {
                              // Mark current session authenticated so enabling App Lock
                              // never immediately locks the user out of Settings.
                              AppLockScreen.unlockSession();
                            }
                            await settings.setAppLockEnabled(enabled);
                          },
                        ),
                        if (settings.appLockEnabled || settings.hasAnyModuleLockEnabled) ...[
                          SettingsSwitchTile(
                            icon: Icons.fingerprint_outlined,
                            iconColor: colorScheme.secondary,
                            title: 'Use Biometrics',
                            subtitle: 'Unlock with fingerprint or face recognition instead of PIN only',
                            isHighlighted: _activeHighlightId == 'use_biometrics',
                            value: settings.useBiometrics,
                            onChanged: settings.setUseBiometrics,
                          ),
                          SettingsTile(
                            icon: Icons.timer_outlined,
                            iconColor: colorScheme.tertiary,
                            title: 'Auto-Lock Timeout',
                            subtitle: 'Wait time in the background before locking again',
                            valueBadge: SettingsDialogs.getTimeoutLabel(context, settings.appLockTimeout),
                            isHighlighted: _activeHighlightId == 'app_lock',
                            showArrow: true,
                            onTap: () => SettingsDialogs.showTimeoutPicker(context, settings),
                          ),
                        ],
                      ],
                    ),
                    SettingsSection(
                      title: l10n?.perModulePrivacyLocks ?? 'Module Locks & Screen Protection',
                      icon: Icons.shield_outlined,
                      accentColor: colorScheme.secondary,
                      children: [
                        if (settings.showFinancialManager)
                          SettingsSwitchTile(
                            icon: Icons.account_balance_wallet_outlined,
                            iconColor: colorScheme.primary,
                            title: l10n?.lockFinances ?? 'Lock Finances Tab',
                            subtitle: settings.appLockEnabled
                                ? 'Already protected while App Lock is active'
                                : (l10n?.lockFinancesSubtitle ??
                                    'Require unlock before opening Finances'),
                            isHighlighted: _activeHighlightId == 'module_locks',
                            value: settings.lockFinances,
                            onChanged: (enabled) async {
                              if (!enabled && !settings.appLockEnabled) {
                                final ok = await SecuritySettingsScreen._confirmDisableLockAuth(
                                  l10n?.appLockAuthReason ??
                                      'Authenticate to unlock Finances protection',
                                );
                                if (!ok) return;
                              }
                              await settings.setLockFinances(enabled);
                            },
                          ),
                        if (settings.isPeriodTrackerEnabled)
                          SettingsSwitchTile(
                            icon: Icons.favorite_border_rounded,
                            iconColor: colorScheme.tertiary,
                            title: l10n?.lockHealth ?? 'Lock Cycle Tab',
                            subtitle: settings.appLockEnabled
                                ? 'Already protected while App Lock is active'
                                : (l10n?.lockHealthSubtitle ??
                                    'Require unlock before opening Cycle Tracker'),
                            isHighlighted: _activeHighlightId == 'module_locks',
                            value: settings.lockHealth,
                            onChanged: (enabled) async {
                              if (!enabled && !settings.appLockEnabled) {
                                final ok = await SecuritySettingsScreen._confirmDisableLockAuth(
                                  l10n?.appLockAuthReason ??
                                      'Authenticate to unlock Cycle protection',
                                );
                                if (!ok) return;
                              }
                              await settings.setLockHealth(enabled);
                            },
                          ),
                        SettingsSwitchTile(
                          icon: Icons.notifications_off_outlined,
                          iconColor: colorScheme.tertiary,
                          title: 'Private Lock-Screen Notifications',
                          subtitle: 'Hide note titles and amounts on lock-screen alerts',
                          isHighlighted: _activeHighlightId == 'private_lock_screen_notifications',
                          value: settings.privateLockScreenNotifications,
                          onChanged: settings.setPrivateLockScreenNotifications,
                        ),
                        if (!kIsWeb && Platform.isAndroid)
                          SettingsSwitchTile(
                            icon: Icons.no_photography_outlined,
                            iconColor: colorScheme.error,
                            title: l10n?.screenshotShield ?? 'Screenshot Shield',
                            subtitle: l10n?.screenshotShieldSubtitle ??
                                'Block screenshots and screen recording on Android',
                            isHighlighted: _activeHighlightId == 'screenshot_shield',
                            value: settings.screenshotShieldEnabled,
                            onChanged: settings.setScreenshotShieldEnabled,
                          ),
                        if (!kIsWeb &&
                            (Platform.isAndroid ||
                                defaultTargetPlatform == TargetPlatform.android) &&
                            (settings.appLockEnabled || settings.lockFinances))
                          SettingsSwitchTile(
                            icon: Icons.widgets_outlined,
                            iconColor: colorScheme.primary,
                            title: l10n?.hideWidgetDataWhenLocked ??
                                'Hide Widget Content When Locked',
                            subtitle: l10n?.hideWidgetDataWhenLockedSubtitle ??
                                'Mask balances and hide tasks on home screen widgets while locked',
                            isHighlighted: _activeHighlightId == 'hide_widget_data',
                            value: settings.hideWidgetDataWhenLocked,
                            onChanged: settings.setHideWidgetDataWhenLocked,
                          ),
                        if (settings.appLockEnabled || settings.hasAnyModuleLockEnabled)
                          SettingsTile(
                            icon: Icons.lock_reset_rounded,
                            iconColor: colorScheme.primary,
                            title: l10n?.lockAppNow ?? 'Lock App Now',
                            subtitle: 'Immediately lock the current unlocked session',
                            isHighlighted: _activeHighlightId == 'lock_app_now',
                            showArrow: true,
                            onTap: () {
                              Navigator.of(context).popUntil((route) => route.isFirst);
                              AppLockScreen.lockNow();
                            },
                          ),
                      ],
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
}
