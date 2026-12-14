import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/edge_fade_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../widgets/bouncing_widget.dart';
import '../../providers/settings_provider.dart';
import '../widgets/onboarding_slides.dart';

/// Full-Screen Interactive Onboarding Wizard
class OnboardingScreen extends StatefulWidget {
  final bool isReplay;

  const OnboardingScreen({
    super.key,
    this.isReplay = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  static const int _totalPages = 4;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    AppHaptics.selectionClick();
    if (_currentPage < _totalPages - 1) {
      if (AppLayout.shouldReduceMotion(context)) {
        _pageController.jumpToPage(_currentPage + 1);
      } else {
        _pageController.nextPage(
          duration: AppLayout.animDefault,
          curve: AppLayout.curveStrongEaseInOut,
        );
      }
    } else {
      _finishOnboarding();
    }
  }

  void _previousPage() {
    AppHaptics.selectionClick();
    if (_currentPage > 0) {
      if (AppLayout.shouldReduceMotion(context)) {
        _pageController.jumpToPage(_currentPage - 1);
      } else {
        _pageController.previousPage(
          duration: AppLayout.animDefault,
          curve: AppLayout.curveStrongEaseInOut,
        );
      }
    }
  }

  void _finishOnboarding() async {
    final settings = context.read<SettingsProvider>();
    AppHaptics.mediumImpact();
    await settings.setHasSeenOnboarding(true);
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      await settings.setLastSeenVersion(packageInfo.version);
    } catch (_) {}

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: _currentPage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentPage > 0) {
          _previousPage();
        }
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: Column(
              children: [
                // Top Action & Progress Bar
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppLayout.spaceXL,
                    vertical: AppLayout.spaceM,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_currentPage + 1} / $_totalPages',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      // Skip / Close Button
                      TextButton(
                        onPressed: _finishOnboarding,
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                        ),
                        child: Text(
                          _currentPage == _totalPages - 1
                              ? (l10n?.done ?? 'Done')
                              : 'Skip',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Page View Content
                Expanded(
                  child: EdgeFadeMask(
                    axis: EdgeFadeAxis.verticalBottom,
                    fadeStop: 0.94,
                    fadeColor: theme.colorScheme.surface,
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (index) {
                        setState(() => _currentPage = index);
                      },
                      children: [
                        OnboardingWelcomeSlide(
                          theme: theme,
                          onNextPage: _nextPage,
                          onFinishOnboarding: _finishOnboarding,
                        ),
                        OnboardingPersonalizationSlide(theme: theme),
                        OnboardingModulesSlide(theme: theme),
                        OnboardingTipsSlide(theme: theme),
                      ],
                    ),
                  ),
                ),

                // Bottom Controls: Page Indicators & Navigation Buttons
                Padding(
                  padding: const EdgeInsets.all(AppLayout.spaceXL),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Back Button (when page > 0)
                      AnimatedOpacity(
                        duration: AppLayout.shouldReduceMotion(context) ? Duration.zero : AppLayout.animShort,
                        curve: AppLayout.curveStrongEaseOut,
                        opacity: _currentPage > 0 ? 1.0 : 0.0,
                        child: IgnorePointer(
                          ignoring: _currentPage == 0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            child: IconButton.outlined(
                              onPressed: _previousPage,
                              icon: const Icon(Icons.arrow_back_rounded),
                              tooltip: l10n?.back ?? 'Back',
                            ),
                          ),
                        ),
                      ),

                      // Animated Page Indicator Dots
                      Row(
                        children: List.generate(_totalPages, (index) {
                          final isActive = index == _currentPage;
                          return AnimatedContainer(
                            duration: AppLayout.shouldReduceMotion(context) ? Duration.zero : AppLayout.animShort,
                            curve: AppLayout.curveStrongEaseInOut,
                            margin: const EdgeInsetsDirectional.only(end: AppLayout.spaceS),
                            width: isActive ? 28 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant.withValues(alpha: isDark ? 0.3 : 0.6),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          );
                        }),
                      ),

                      // Primary Action Button (Next / Get Started)
                      Semantics(
                        button: true,
                        label: _currentPage == _totalPages - 1
                            ? (l10n?.onboardingGetStarted ?? 'Get Started')
                            : 'Next',
                        child: BouncingWidget(
                          onTap: _nextPage,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48, minWidth: 100),
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppLayout.spaceXL,
                                vertical: AppLayout.spaceM,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(AppLayout.radiusStadium),
                                boxShadow: AppLayout.softShadow(context),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _currentPage == _totalPages - 1
                                        ? (l10n?.onboardingGetStarted ?? 'Get Started')
                                        : 'Next',
                                    style: TextStyle(
                                      color: theme.colorScheme.onPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(width: AppLayout.spaceS),
                                  Icon(
                                    _currentPage == _totalPages - 1
                                        ? Icons.check_circle_rounded
                                        : Icons.arrow_forward_rounded,
                                    color: theme.colorScheme.onPrimary,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
