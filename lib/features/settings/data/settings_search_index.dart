import 'package:flutter/material.dart';

/// Single source of truth index item for settings search.
class SettingsIndexItem {
  final String id;
  final String title;
  final String subtitle;
  final String section; // 'Appearance', 'Features', 'Finances', 'Security', 'Data', 'About'
  final IconData icon;
  final List<String> keywords;
  final String? settingKey;

  const SettingsIndexItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.section,
    required this.icon,
    required this.keywords,
    this.settingKey,
  });

  /// Evaluates whether this settings item matches [query] across title, subtitle,
  /// section name, or keyword synonyms.
  bool matches(String query, {String? sectionFilter}) {
    final q = query.trim().toLowerCase();
    final qNormalized = q.replaceAll(RegExp(r'[-_]+'), ' ');
    if (q.isEmpty) return false;
    if (sectionFilter != null && sectionFilter != 'All' && section.toLowerCase() != sectionFilter.toLowerCase()) {
      return false;
    }
    bool hit(String value) {
      final v = value.toLowerCase();
      if (v.contains(q)) return true;
      return v.replaceAll(RegExp(r'[-_]+'), ' ').contains(qNormalized);
    }

    if (hit(title)) return true;
    if (hit(subtitle)) return true;
    if (hit(section)) return true;
    if (keywords.any(hit)) return true;
    return false;
  }
}

/// Master index of searchable settings items for both in-settings search and top-bar universal search.
class SettingsSearchIndex {
  static const List<SettingsIndexItem> items = [
    // 1. Appearance & Language
    SettingsIndexItem(
      id: 'theme',
      title: 'Theme',
      subtitle: 'System Default, Light, or Dark mode',
      section: 'Appearance',
      icon: Icons.palette_outlined,
      keywords: ['theme', 'dark mode', 'light mode', 'oled', 'pitch black', 'system theme', 'night mode', 'appearance', 'colors'],
      settingKey: 'themeMode',
    ),
    SettingsIndexItem(
      id: 'oled_dark_mode',
      title: 'OLED Pitch-Black Dark Mode',
      subtitle: 'Use pure black backgrounds in dark mode to save battery',
      section: 'Appearance',
      icon: Icons.dark_mode_outlined,
      keywords: ['oled', 'amoled', 'pure black', 'pitch black', 'true black', 'battery', 'dark mode'],
      settingKey: 'oledDarkMode',
    ),
    SettingsIndexItem(
      id: 'dynamic_color',
      title: 'Dynamic Wallpaper Theme',
      subtitle: 'Match app colors with your device wallpaper (Android 12+)',
      section: 'Appearance',
      icon: Icons.color_lens_outlined,
      keywords: ['dynamic color', 'material you', 'wallpaper', 'monet', 'accent color', 'palette'],
      settingKey: 'useDynamicColor',
    ),
    SettingsIndexItem(
      id: 'text_size',
      title: 'Text Size',
      subtitle: 'Adjust reading and interface font scale',
      section: 'Appearance',
      icon: Icons.text_fields_rounded,
      keywords: ['text size', 'font size', 'scale', 'zoom', 'large text', 'small text', 'reading', 'typography'],
      settingKey: 'textSize',
    ),
    SettingsIndexItem(
      id: 'language',
      title: 'Language',
      subtitle: 'Choose app & widget display language across 8 locales',
      section: 'Appearance',
      icon: Icons.translate_rounded,
      keywords: ['language', 'locale', 'tamil', 'spanish', 'french', 'german', 'chinese', 'russian', 'portuguese', 'translation'],
      settingKey: 'selectedLanguageCode',
    ),
    SettingsIndexItem(
      id: 'haptics',
      title: 'Tactile Haptics',
      subtitle: 'Subtle vibration feedback on taps, toggles, and gestures',
      section: 'Appearance',
      icon: Icons.vibration_rounded,
      keywords: ['haptics', 'vibration', 'tactile', 'feedback', 'touch'],
      settingKey: 'enableHaptics',
    ),
    SettingsIndexItem(
      id: 'home_screen_widgets',
      title: 'Home Screen Widgets',
      subtitle: 'Pin Tasks & Notes or Finances widgets to your home screen',
      section: 'About',
      icon: Icons.widgets_outlined,
      keywords: ['widget', 'home screen', 'launcher', 'todo widget', 'finance widget', 'pin widget'],
    ),

    // 2. Notes & Writing
    SettingsIndexItem(
      id: 'manage_tags',
      title: 'Manage Tags',
      subtitle: 'Rename, colorize, or delete note tags',
      section: 'Features',
      icon: Icons.label_outline_rounded,
      keywords: ['tags', 'labels', 'manage tags', 'tag color', 'rename tag', 'note organization'],
    ),
    SettingsIndexItem(
      id: 'minimal_editor',
      title: 'Minimal Editor Mode',
      subtitle: 'Hide non-essential toolbar items for distraction-free writing',
      section: 'Features',
      icon: Icons.chrome_reader_mode_outlined,
      keywords: ['minimal editor', 'distraction free', 'focus mode', 'clean editor', 'writing'],
      settingKey: 'minimalEditorMode',
    ),
    SettingsIndexItem(
      id: 'tag_filter_bar',
      title: 'Tag Filter Bar',
      subtitle: 'Show quick tag filter pills above your notes list',
      section: 'Features',
      icon: Icons.filter_list_rounded,
      keywords: ['tag bar', 'filter bar', 'tag pills', 'chips'],
      settingKey: 'showTagFilterBar',
    ),
    SettingsIndexItem(
      id: 'clarity_mosaic',
      title: 'Days of Clarity Strip',
      subtitle: 'Calm 14-day activity mosaic above your notes',
      section: 'Features',
      icon: Icons.grid_view_rounded,
      keywords: ['clarity', 'mosaic', 'heatmap', 'streak', 'activity'],
      settingKey: 'showClarityMosaic',
    ),
    SettingsIndexItem(
      id: 'collapse_completed_checklists',
      title: 'Collapse Completed Checklists',
      subtitle: 'Group finished tasks cleanly at the bottom of notes',
      section: 'Features',
      icon: Icons.checklist_rounded,
      keywords: ['completed', 'checklists', 'collapse', 'bottom', 'tasks'],
      settingKey: 'moveCompletedChecklistsToBottom',
    ),
    SettingsIndexItem(
      id: 'trash_auto_purge',
      title: 'Trash Auto-Delete',
      subtitle: 'Automatically empty deleted notes after 7, 14, or 30 days',
      section: 'Features',
      icon: Icons.auto_delete_outlined,
      keywords: ['trash', 'bin', 'purge', 'auto delete', 'recycle bin', 'permanently delete', 'cleanup'],
      settingKey: 'trashAutoPurgeDays',
    ),
    SettingsIndexItem(
      id: 'gemini_nano_ai',
      title: 'On-Device Smart AI',
      subtitle: 'Private offline summaries, tag suggestions & smart SMS cleanup',
      section: 'Features',
      icon: Icons.auto_awesome_outlined,
      keywords: ['gemini', 'nano', 'ai', 'artificial intelligence', 'summarize', 'offline ai', 'aicore', 'smart parse', 'refine', 'on-device smart ai'],
      settingKey: 'useOnDeviceAi',
    ),
    SettingsIndexItem(
      id: 'google_keep_import',
      title: 'Import & Migrate Notes',
      subtitle: 'Import notes, checklists & images from Google Keep or Markdown',
      section: 'Features',
      icon: Icons.archive_outlined,
      keywords: ['google keep', 'takeout', 'import notes', 'keep notes', 'migration', 'zip import', 'markdown'],
    ),
    SettingsIndexItem(
      id: 'offline_voice_input',
      title: 'Offline Voice Input',
      subtitle: 'Optional on-device dictation and voice quick-add powered by TinyASR',
      section: 'Features',
      icon: Icons.mic_none_rounded,
      keywords: ['voice', 'dictation', 'speech', 'microphone', 'tinyasr', 'telegram', 'transcribe', 'offline voice'],
      settingKey: 'voiceInputEnabled',
    ),
    SettingsIndexItem(
      id: 'voice_language_packs',
      title: 'Voice Language Packs',
      subtitle: 'Select and download offline speech recognition languages',
      section: 'Features',
      icon: Icons.translate_rounded,
      keywords: ['voice languages', 'speech packs', 'download voice', 'tamil', 'sinhala', 'english', 'tinypar', 'tinylid'],
    ),
    SettingsIndexItem(
      id: 'system_voice_keyboard',
      title: 'Everything Voice Keyboard',
      subtitle: 'Dictate offline inside WhatsApp, Gmail, Chrome, and any app',
      section: 'Features',
      icon: Icons.keyboard_voice_outlined,
      keywords: ['voice keyboard', 'ime', 'wispr', 'whisper flow', 'other apps', 'whatsapp', 'system voice'],
    ),
    SettingsIndexItem(
      id: 'floating_voice_bubble',
      title: 'Floating Voice Bubble',
      subtitle: 'Optional draggable offline mic bubble over other apps',
      section: 'Features',
      icon: Icons.bubble_chart_outlined,
      keywords: ['floating bubble', 'overlay', 'wispr flow', 'mic bubble', 'quick tile', 'filler cleanup'],
      settingKey: 'voiceFloatingBubbleEnabled',
    ),

    // 3. Finances & Health
    SettingsIndexItem(
      id: 'financial_manager',
      title: 'Financial Manager',
      subtitle: 'Expense tracking, bank SMS ledger & monthly budgets',
      section: 'Finances',
      icon: Icons.account_balance_wallet_outlined,
      keywords: ['finances', 'financial manager', 'money', 'ledger', 'expense', 'income', 'transactions', 'bank'],
      settingKey: 'showFinancialManager',
    ),
    SettingsIndexItem(
      id: 'currency',
      title: 'Currency',
      subtitle: 'Choose your default currency symbol and code',
      section: 'Finances',
      icon: Icons.monetization_on_outlined,
      keywords: ['currency', 'symbol', 'dollar', 'rupee', 'euro', 'pound', 'yen', 'rs', 'inr', 'usd', 'money symbol'],
      settingKey: 'currency',
    ),
    SettingsIndexItem(
      id: 'sms_import_toggle',
      title: 'SMS Bank Import',
      subtitle: 'Turn automatic transaction detection from bank SMS on or off',
      section: 'Finances',
      icon: Icons.sms_outlined,
      keywords: ['sms import', 'bank alerts', 'auto import', 'messages', 'enable sms'],
      settingKey: 'enableSmsImport',
    ),
    SettingsIndexItem(
      id: 'sms_auto_sync',
      title: 'SMS Bank Auto-Sync',
      subtitle: 'Daily background bank message sync and live detection',
      section: 'Finances',
      icon: Icons.sync_outlined,
      keywords: ['sms sync', 'sms auto-sync', 'bank sms', 'auto sync', 'daily sync', 'telephony', 'import sms', 'bank parser'],
      settingKey: 'smsAutoSync',
    ),
    SettingsIndexItem(
      id: 'sms_contacts',
      title: 'SMS Contacts & Senders',
      subtitle: 'Manage recognized bank sender IDs and block spam',
      section: 'Finances',
      icon: Icons.contacts_outlined,
      keywords: ['sms contacts', 'senders', 'bank senders', 'whitelist', 'blacklist', 'blocked senders'],
    ),
    SettingsIndexItem(
      id: 'sms_rules',
      title: 'SMS Parsing Rules',
      subtitle: 'Custom keywords to classify income, expenses & categories',
      section: 'Finances',
      icon: Icons.rule_folder_outlined,
      keywords: ['sms rules', 'custom rules', 'parser rules', 'auto categorize', 'keywords', 'train parser'],
    ),
    SettingsIndexItem(
      id: 'budgets_and_goals_toggle',
      title: 'Budgets & Financial Goals',
      subtitle: 'Show monthly spending limits, charts & goal targets',
      section: 'Finances',
      icon: Icons.donut_large_outlined,
      keywords: ['budgets toggle', 'analytics', 'goals', 'charts', 'spending limits'],
      settingKey: 'enableBudgetsAndAnalytics',
    ),
    SettingsIndexItem(
      id: 'categories',
      title: 'Categories & Budgets',
      subtitle: 'Customize expense & income categories, icons, and colors',
      section: 'Finances',
      icon: Icons.category_outlined,
      keywords: ['categories', 'manage categories', 'expense categories', 'income categories', 'icons'],
    ),
    SettingsIndexItem(
      id: 'category_budgets',
      title: 'Category Budgets',
      subtitle: 'Set monthly spending limits per category',
      section: 'Finances',
      icon: Icons.pie_chart_outline_rounded,
      keywords: ['budget', 'spending limit', 'target', 'monthly budget', 'category budget', 'alert limit'],
    ),
    SettingsIndexItem(
      id: 'budget_alerts',
      title: 'Budget Threshold Alerts',
      subtitle: 'Get notified at 80% and 100% of a monthly budget',
      section: 'Finances',
      icon: Icons.notifications_active_outlined,
      keywords: ['budget alert', '80%', '100%', 'overspend', 'warning', 'limit notification'],
      settingKey: 'budgetAlertsEnabled',
    ),
    SettingsIndexItem(
      id: 'recurring_rules_toggle',
      title: 'Recurring Subscriptions & Rules',
      subtitle: 'Track repeating bills, salaries & automated entries',
      section: 'Finances',
      icon: Icons.event_repeat_outlined,
      keywords: ['subscriptions toggle', 'recurring toggle', 'repeating bills', 'salary'],
      settingKey: 'enableRecurringRules',
    ),
    SettingsIndexItem(
      id: 'recurring_rules',
      title: 'Manage Subscriptions',
      subtitle: 'Edit repeating bills, income & scheduled rules',
      section: 'Finances',
      icon: Icons.edit_calendar_outlined,
      keywords: ['recurring', 'subscriptions', 'repeating', 'auto pay', 'monthly bill', 'salary'],
    ),
    SettingsIndexItem(
      id: 'bill_reminders',
      title: 'Upcoming Bill Reminders',
      subtitle: 'Notify 48 hours before recurring bills are due',
      section: 'Finances',
      icon: Icons.alarm_outlined,
      keywords: ['bill reminder', 'due date', '48 hours', 'upcoming bill', 'subscription alert'],
      settingKey: 'billRemindersEnabled',
    ),
    SettingsIndexItem(
      id: 'weekly_digest',
      title: 'Weekly Spend Digest',
      subtitle: 'Optional Sunday summary of your weekly cash flow',
      section: 'Finances',
      icon: Icons.summarize_outlined,
      keywords: ['weekly digest', 'sunday summary', 'weekly report', 'recap'],
      settingKey: 'weeklyDigestEnabled',
    ),
    SettingsIndexItem(
      id: 'savings_vault',
      title: 'Savings Vault & Dual Accounts',
      subtitle: 'Separate everyday spending from long-term savings',
      section: 'Finances',
      icon: Icons.savings_outlined,
      keywords: ['savings', 'savings goals', 'vault', 'dual accounts', 'piggy bank', 'reserve', 'emergency fund'],
      settingKey: 'enableSavingsVault',
    ),
    SettingsIndexItem(
      id: 'account_names_routing',
      title: 'Account Names & Routing',
      subtitle: 'Rename accounts and pick default accounts per category',
      section: 'Finances',
      icon: Icons.drive_file_rename_outline_rounded,
      keywords: ['account names', 'rename account', 'routing', 'daily account', 'savings account'],
    ),
    SettingsIndexItem(
      id: 'split_bills',
      title: 'Split Bills & Shared Debts',
      subtitle: 'Group bill splitting, balances & WhatsApp reminders',
      section: 'Finances',
      icon: Icons.call_split_rounded,
      keywords: ['split bills', 'split', 'iou', 'shared debt', 'group expense', 'friends', 'settle up', 'whatsapp'],
      settingKey: 'showSplitBills',
    ),
    SettingsIndexItem(
      id: 'default_payment_info',
      title: 'Default Payment Details',
      subtitle: 'Bank, UPI, or pay details included in split bill reminders',
      section: 'Finances',
      icon: Icons.account_balance_outlined,
      keywords: ['payment info', 'bank details', 'upi', 'whatsapp reminder', 'iban'],
      settingKey: 'defaultPaymentInfo',
    ),
    SettingsIndexItem(
      id: 'milestone_delight',
      title: 'Milestone Celebrations',
      subtitle: 'Calm highlights when reaching savings goals or settling debts',
      section: 'Finances',
      icon: Icons.celebration_outlined,
      keywords: ['milestone', 'celebration', 'goal reached', 'delight'],
      settingKey: 'showMilestoneDelight',
    ),
    SettingsIndexItem(
      id: 'period_tracker',
      title: 'Cycle & Health Tracker',
      subtitle: 'Private cycle logging, predictions & moon phase insights',
      section: 'Finances',
      icon: Icons.water_drop_outlined,
      keywords: ['period', 'cycle', 'health', 'menstrual', 'ovulation', 'fertility', 'lunar', 'symptoms'],
      settingKey: 'isPeriodTrackerEnabled',
    ),
    SettingsIndexItem(
      id: 'discreet_health_mode',
      title: 'Discreet Privacy Mode',
      subtitle: 'Hide cycle numbers and phases until you tap to reveal',
      section: 'Finances',
      icon: Icons.visibility_off_outlined,
      keywords: ['discreet', 'privacy', 'hide cycle', 'period privacy', 'notification text'],
      settingKey: 'isDiscreetHealthMode',
    ),
    SettingsIndexItem(
      id: 'period_alert_schedule',
      title: 'Cycle Alert Time & Schedule',
      subtitle: 'Choose reminder timing and daily alert hour',
      section: 'Finances',
      icon: Icons.schedule_rounded,
      keywords: ['period reminder', 'alert time', 'schedule', 'cycle notification', 'health alert'],
      settingKey: 'periodNotifyTime',
    ),

    // 4. Privacy & Security
    SettingsIndexItem(
      id: 'app_lock',
      title: 'App Lock & Security',
      subtitle: 'Biometric fingerprint, Face ID & PIN protection',
      section: 'Security',
      icon: Icons.lock_outlined,
      keywords: ['app lock', 'security', 'pin', 'passcode', 'biometrics', 'fingerprint', 'face unlock', 'privacy', 'timeout', 'lock'],
      settingKey: 'appLockEnabled',
    ),
    SettingsIndexItem(
      id: 'use_biometrics',
      title: 'Use Biometrics',
      subtitle: 'Unlock using fingerprint or face recognition',
      section: 'Security',
      icon: Icons.fingerprint_outlined,
      keywords: ['biometrics', 'fingerprint', 'face id', 'touch id'],
      settingKey: 'useBiometrics',
    ),
    SettingsIndexItem(
      id: 'module_locks',
      title: 'Module Privacy Locks',
      subtitle: 'Lock Finances or Cycle tabs individually',
      section: 'Security',
      icon: Icons.shield_outlined,
      keywords: ['module lock', 'lock finances', 'lock health', 'tab lock', 'privacy lock'],
      settingKey: 'lockFinances',
    ),
    SettingsIndexItem(
      id: 'private_lock_screen_notifications',
      title: 'Private Lock-Screen Notifications',
      subtitle: 'Hide note titles and amounts on lock-screen alerts',
      section: 'Security',
      icon: Icons.notifications_off_outlined,
      keywords: ['private notifications', 'lock screen', 'hide content', 'notification privacy'],
      settingKey: 'privateLockScreenNotifications',
    ),
    SettingsIndexItem(
      id: 'screenshot_shield',
      title: 'Screenshot Shield',
      subtitle: 'Block screenshots and screen recording on Android',
      section: 'Security',
      icon: Icons.no_photography_outlined,
      keywords: ['screenshot', 'screen recording', 'flag secure', 'shield', 'privacy'],
      settingKey: 'screenshotShieldEnabled',
    ),
    SettingsIndexItem(
      id: 'hide_widget_data',
      title: 'Hide Widget Content When Locked',
      subtitle: 'Mask balances and hide tasks on home screen widgets while locked',
      section: 'Security',
      icon: Icons.widgets_outlined,
      keywords: ['widget privacy', 'hide widget', 'mask balances', 'locked widget'],
      settingKey: 'hideWidgetDataWhenLocked',
    ),
    SettingsIndexItem(
      id: 'lock_app_now',
      title: 'Lock App Now',
      subtitle: 'Immediately lock the current unlocked session',
      section: 'Security',
      icon: Icons.lock_reset_rounded,
      keywords: ['lock now', 'sign out', 'clear session', 'lock immediately'],
    ),

    // 5. Sync, Backups & Recovery
    SettingsIndexItem(
      id: 'p2p_sync',
      title: 'Device Sync (Wi-Fi)',
      subtitle: 'Sync directly between your devices with zero cloud accounts',
      section: 'Data',
      icon: Icons.devices_rounded,
      keywords: ['sync', 'p2p', 'wifi sync', 'peer to peer', 'device sync', 'beacon', 'pair code', 'qr code'],
    ),
    SettingsIndexItem(
      id: 'encrypted_backups',
      title: 'Encrypted Backups',
      subtitle: 'Password-protected backup export, restore & safe storage',
      section: 'Data',
      icon: Icons.backup_outlined,
      keywords: ['backup', 'export', 'restore', 'encrypted', 'json', 'saf', 'storage', 'save data', 'cloudless'],
    ),
    SettingsIndexItem(
      id: 'auto_backup',
      title: 'Automatic Backups',
      subtitle: 'Schedule regular encrypted local backup copies',
      section: 'Data',
      icon: Icons.cloud_sync_outlined,
      keywords: ['auto backup', 'automatic', 'schedule', 'daily backup', 'weekly backup', 'folder'],
      settingKey: 'autoBackupEnabled',
    ),
    SettingsIndexItem(
      id: 'browse_auto_backups',
      title: 'Saved Auto-Backups',
      subtitle: 'Inspect, restore, or remove saved local backups',
      section: 'Data',
      icon: Icons.folder_copy_outlined,
      keywords: ['browse backups', 'internal backups', 'backup list', 'auto backups'],
    ),
    SettingsIndexItem(
      id: 'recovery_key',
      title: 'Backup Recovery Key',
      subtitle: 'Copy or import the key to unlock backups on a new phone',
      section: 'Data',
      icon: Icons.vpn_key_outlined,
      keywords: ['recovery key', 'vault key', 'decrypt', 'new phone', 'backup key'],
    ),
    SettingsIndexItem(
      id: 'database_snapshots',
      title: 'Safety Restore Points',
      subtitle: 'Restore points saved automatically before updates and syncs',
      section: 'Data',
      icon: Icons.restore_rounded,
      keywords: ['snapshot', 'recovery', 'restore point', 'rollback', 'migration'],
    ),
    SettingsIndexItem(
      id: 'csv_import_export',
      title: 'CSV Import & Export',
      subtitle: 'Export or import financial transactions as spreadsheets',
      section: 'Data',
      icon: Icons.file_download_outlined,
      keywords: ['csv', 'excel', 'spreadsheet', 'export csv', 'import csv', 'export transactions'],
    ),

    // 6. About & Help
    SettingsIndexItem(
      id: 'changelog',
      title: 'What\'s New / Changelog',
      subtitle: 'View recent release highlights and version history',
      section: 'About',
      icon: Icons.new_releases_outlined,
      keywords: ['changelog', 'whats new', 'updates', 'version', 'release notes', 'history'],
    ),
    SettingsIndexItem(
      id: 'tips_and_gestures',
      title: 'Tips & Gestural Shortcuts',
      subtitle: 'Discover pro gestures, shortcuts, and hidden tools',
      section: 'About',
      icon: Icons.lightbulb_outline_rounded,
      keywords: ['tips', 'gestures', 'shortcuts', 'help', 'guide', 'how to'],
    ),
    SettingsIndexItem(
      id: 'onboarding_replay',
      title: 'Replay Setup & Intro',
      subtitle: 'Revisit theme, workspace setup, and feature overview',
      section: 'About',
      icon: Icons.explore_outlined,
      keywords: ['onboarding', 'tutorial', 'tour', 'setup wizard', 'welcome', 'guide'],
    ),
    SettingsIndexItem(
      id: 'rate_feedback',
      title: 'Rate & Feedback',
      subtitle: 'Share feedback or rate Everything App on the store',
      section: 'About',
      icon: Icons.star_outline_rounded,
      keywords: ['rate', 'review', 'feedback', 'play store', 'app store', 'support'],
    ),
    SettingsIndexItem(
      id: 'test_notifications',
      title: 'Test Notifications',
      subtitle: 'Send a sample alert to verify notification permissions',
      section: 'About',
      icon: Icons.notifications_active_outlined,
      keywords: ['test notification', 'troubleshooting', 'debug', 'alert test', 'advanced'],
    ),
  ];

  /// Returns all items matching [query], optionally filtered by [section]
  /// and excluding any item IDs in [excludeIds].
  static List<SettingsIndexItem> search(
    String query, {
    String? section,
    Set<String> excludeIds = const {},
  }) {
    return items
        .where(
          (item) =>
              !excludeIds.contains(item.id) &&
              item.matches(query, sectionFilter: section),
        )
        .toList();
  }

  /// Returns per-section match counts for [query], including an `'All'` total.
  static Map<String, int> sectionCounts(
    String query, {
    Set<String> excludeIds = const {},
  }) {
    final counts = <String, int>{'All': 0};
    for (final item in items) {
      if (excludeIds.contains(item.id)) continue;
      if (item.matches(query)) {
        counts['All'] = (counts['All'] ?? 0) + 1;
        counts[item.section] = (counts[item.section] ?? 0) + 1;
      }
    }
    return counts;
  }
}
