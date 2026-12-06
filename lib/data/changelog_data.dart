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
  version: 'v4.0.1',
  date: 'December 6, 2026',
  isLatest: true,
  categories: [
    ChangelogCategory(
      title: 'Improvements',
      items: [
        'Cleaner Finances & Settings: Removed redundant top-bar lock buttons, differentiated the SMS sync icon, streamlined App Theme Mode into a single 1-tap control, and enabled direct 1-tap Home screen widget pinning.',
        'Readable Balances & Consistent Headers: Stacked dual-account pills so large balances never truncate, matched Running Balance totals with all-time income and expenses, aligned header heights across all tabs, and smoothed the morphing action button.',
        'Clearer Transfers & Checklists: Added directional arrows and labels for account transfers, refined grouped transaction cards, and hid bulk completed-task actions until expanded.',
      ],
    ),
    ChangelogCategory(
      title: 'Fixes',
      items: [
        'Charts, Ledger & Grammar: Stopped spending chart forecast labels from bleeding across slides, shortened budget pacing labels to prevent truncation, fixed transaction subtitle wraps, and fixed singular completed-task grammar in notes and widgets.',
        'Home Screen Widgets & Deep Links: Improved Finance widget column spacing and rounding, refreshed widgets immediately when leaving the app or quick-adding an expense, and fixed a screen flash when opening tasks from the Home widget.',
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
