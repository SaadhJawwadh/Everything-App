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
  version: 'v4.2.0',
  date: 'December 14, 2026',
  isLatest: true,
  categories: [
    ChangelogCategory(
      title: "What's New",
      items: [
        'Streamlined 4-Step Setup & Split Bills Toolbar: Get started faster with a cleaner 4-step welcome experience, and manage group expenses effortlessly using the new Split Bills floating toolbar.',
        'Redesigned Note Editor Dock & OLED Contrast: Enjoy a compact formatting toolbar that never overlaps your writing, paired with deeper, easier-to-read OLED pitch-black cards and surfaces.',
      ],
    ),
    ChangelogCategory(
      title: 'Improvements',
      items: [
        'Unified Card Themes, Contrast & Tabular Numbers: Refined note card palettes, hero summaries, and calculator controls for crisp readability across Light, Dark, and OLED modes, with aligned tabular numbers throughout Finances and Sync.',
        'Larger Touch Targets, RTL & Safer Prompts: Expanded buttons, pickers, and calendar headers to comfortable 48dp tap sizes, added full right-to-left layout and keyboard focus order support, and added clear confirmation prompts before permanent deletions or backup restores.',
      ],
    ),
    ChangelogCategory(
      title: 'Fixes',
      items: [
        'Sheets, Charts, Calendar & Web Companion: Eliminated double drag handles on bottom sheets, restored crisp tap ripples and haptics, fixed Finance chart selection drops, resolved Health symptom pill stacking and calendar state collisions, and improved desktop Web Companion stability.',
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
