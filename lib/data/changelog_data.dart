import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// Canonical dataset of Everything App releases and changelogs.
class ChangelogCategory {
  final String title;
  final List<String> items;

  ChangelogCategory({
    required this.title,
    required this.items,
  });

  factory ChangelogCategory.fromJson(Map<String, dynamic> json) {
    return ChangelogCategory(
      title: json['title'] as String? ?? '',
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
    );
  }
}

class ChangelogRelease {
  final String version;
  final String date;
  final bool isLatest;
  final List<ChangelogCategory> categories;

  ChangelogRelease({
    required this.version,
    required this.date,
    this.isLatest = false,
    required this.categories,
  });

  factory ChangelogRelease.fromJson(Map<String, dynamic> json) {
    return ChangelogRelease(
      version: json['version'] as String? ?? '',
      date: json['date'] as String? ?? '',
      isLatest: json['isLatest'] as bool? ?? false,
      categories: (json['categories'] as List<dynamic>? ?? const [])
          .map((cat) => ChangelogCategory.fromJson(cat as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Latest release kept in Dart for synchronous rendering.
final ChangelogRelease kLatestChangelog = ChangelogRelease(
  version: 'v4.3.0',
  date: 'December 21, 2026',
  isLatest: true,
  categories: [
    ChangelogCategory(
      title: "What's New",
      items: [
        'Redesigned Settings & Live Preview: Explore clean connected setting groups with an inline Auto, Light, and Dark theme switcher, quick status pills, expanded settings search with highlight pulses, and a live preview of your workspace style.',
        'Direct Spreadsheet Export & Recovery Tools: Export or import financial spreadsheets (CSV) straight from Sync & Backups, reset custom backup folders back to secure app storage, and access your Android backup recovery key anytime.',
      ],
    ),
    ChangelogCategory(
      title: 'Improvements',
      items: [
        'Smoother Loading & Confirmation States: Added layout-matched loading placeholders across Finances and Health, a subtle monochrome startup screen on App Lock, cancellable receipt scanning and AI options, and satisfying checkmark confirmations for transfers, syncs, and backups.',
        'Refined Menus, Motion & Accessibility: Unified popup menus with crisp spacing and truncation protection, smoother animations that respect system Reduce Motion settings, stronger dynamic wallpaper card contrast across Light and Dark modes, and plain-language backup and safety messages.',
      ],
    ),
    ChangelogCategory(
      title: 'Fixes',
      items: [
        'Settings Sheet & Search Fixes: Fixed saving account routing closing the entire Settings page, removed dead or duplicate search entries, and stopped backup and snapshot actions from running twice on rapid taps.',
        'Layout, Ripple & Overlap Fixes: Fixed invisible touch ripples in the date range picker, prevented empty-state buttons in Finances from hiding behind the floating Add button, fixed bottom sheet scrolling on large text sizes, and removed global Health settings from contextual menus.',
      ],
    ),
  ],
);

/// Synchronous latest-only list; call [loadFullChangelogHistory] for older releases.
final List<ChangelogRelease> kChangelogHistory = [kLatestChangelog];

List<ChangelogRelease>? _cachedFullHistory;

/// Lazily loads historical releases from [assets/changelog_history.json] and
/// prepends [kLatestChangelog], caching the result for subsequent opens.
Future<List<ChangelogRelease>> loadFullChangelogHistory({
  AssetBundle? bundle,
}) async {
  if (bundle == null && _cachedFullHistory != null) {
    return _cachedFullHistory!;
  }
  final targetBundle = bundle ?? rootBundle;
  final rawJson = await targetBundle.loadString('assets/changelog_history.json');
  final decoded = jsonDecode(rawJson) as List<dynamic>;
  final historical = decoded
      .map((entry) => ChangelogRelease.fromJson(entry as Map<String, dynamic>))
      .toList();
  final combined = <ChangelogRelease>[kLatestChangelog, ...historical];
  if (bundle == null) {
    _cachedFullHistory = combined;
  }
  return combined;
}
