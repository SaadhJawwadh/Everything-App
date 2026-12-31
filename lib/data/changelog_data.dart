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
  version: 'v5.0.0',
  date: 'December 31, 2026',
  isLatest: true,
  categories: [
    ChangelogCategory(
      title: "What's New",
      items: [
        'System-Wide Offline Voice Keyboard: Switch to Everything Voice in any app—WhatsApp, Gmail, Chrome, Telegram, and more—to dictate 100% offline in your downloaded languages with instant newline and keyboard-switching controls.',
        'Floating Offline Voice Bubble & Quick Settings Tile: Turn on an optional draggable floating mic bubble or Quick Settings tile to dictate anywhere, copy in one tap, or save straight to a new note—completely private with zero Accessibility permissions.',
        'Smart Speech Polishing: Automatically removes spoken fillers like "um" and "uh", cleans up stutters, and preserves clean paragraph breaks.',
      ],
    ),
    ChangelogCategory(
      title: 'Improvements',
      items: [
        'Refined Voice Keyboard Experience: Rounded 3-line live preview showing your latest spoken words, one-tap cancel while listening, smart spacing around existing text, and long-press Enter for a guaranteed new line in any chat or note app.',
        'Reliable Cross-Device Sync & Backups: Improved sync scope filtering and backup hygiene so exporting, merging, and restoring stay consistent across devices.',
      ],
    ),
    ChangelogCategory(
      title: 'Fixes',
      items: [
        'Backup Import & Sync Stability: Fixed a database error that could block backup imports or device sync when notes with tags had been permanently deleted.',
        'Voice Keyboard Newline & Input Fixes: Fixed an issue where tapping Enter could repeat dictated text instead of inserting a new line, and prevented accidental double-inserts or stray leading spaces.',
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
