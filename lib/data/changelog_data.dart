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
  version: 'v4.4.0',
  date: 'December 22, 2026',
  isLatest: true,
  categories: [
    ChangelogCategory(
      title: "What's New",
      items: [
        'Redesigned Settings Dashboard: Browse cleaner connected setting groups with a refreshed privacy overview card, quick App Lock and Backup actions, category-filtered search with inline highlights and safe quick toggles, and a cohesive visual style across every settings page.',
        'Upgraded Checklist Previews: Track progress right on your note cards with an animated progress bar and completion pill, read up to two lines per task instead of cut-off previews, enjoy smoother 1-tap check-offs, and celebrate finished lists with clean completion badges.',
      ],
    ),
    ChangelogCategory(
      title: 'Improvements',
      items: [
        'Unified Sync Animations & Pull-to-Refresh: SMS sync in Finances now matches Notes sync with smooth morphing indicators, a matching 48dp search bar, a cleaner progress banner with a clear Cancel button, and properly aligned pull-to-refresh across Notes, Finances, and Health.',
        'Bottom Bar AI Placement & Filter Polish: Moved the Gemini AI Assist button to the trailing end of the note editor toolbar for easier thumb reach, added scroll-aware edge fades and an active formatting dot, refined sleek filter pills with matching folder counts, and added tap-to-scroll-top on active bottom navigation tabs.',
      ],
    ),
    ChangelogCategory(
      title: 'Fixes',
      items: [
        'Fixed Blank Grid Column Gap: Resolved a layout issue where an empty column space could appear next to the top note card in the masonry grid after editing, toggling, or reordering notes.',
        'Better Readability, Touch Separation & Stability: Improved tag pill balance and reading width on 2-column note cards, strengthened dark-mode floating button contrast, replaced the last legacy spinner with the expressive morphing indicator, and ensured SMS sync states settle cleanly when leaving the screen.',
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
