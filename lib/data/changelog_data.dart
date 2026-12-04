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
  version: 'v4.0.0',
  date: 'December 4, 2026',
  isLatest: true,
  categories: [
    ChangelogCategory(
      title: "What's New",
      items: [
        'Daily Wellness Journal & Cycle Insights: Log daily mood, energy, and symptoms alongside 4-cycle projections, fertile and ovulation windows, phase-symptom patterns, and custom reminder times.',
        'Web Companion 2.0 & Scoped P2P Sync: Compose and edit notes directly from your desktop browser, revoke active web sessions, choose which modules sync per paired device, and safely merge or replace encrypted backups.',
        'Command Palette, OLED Pitch-Black & Home Quick-Add: Jump anywhere with Ctrl/Cmd + K, enable true OLED pitch-black dark mode, and log expenses straight from the Home screen widget.',
      ],
    ),
    ChangelogCategory(
      title: 'Improvements',
      items: [
        'Smarter Notes, Receipt Vault & Story Cards: Added note links and backlinks, persistent receipt photo storage, aspect-aware Story Card pagination, subscription summaries, and 1-tap module locking.',
        'Refined Controls & Larger Touch Targets: Smoother spring animations, 48dp touch targets across top bars and chips, monthly auto-backup cadence, and an in-app auto-backup browser.',
      ],
    ),
    ChangelogCategory(
      title: 'Fixes',
      items: [
        'Privacy, Receipt & Sync Reliability: Tightened Home widget lock privacy and lock-screen notification discretion, fixed 4-digit receipt total scanning, and preserved conflict copies during offline device sync.',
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
