// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Everything App';

  @override
  String get navNotes => 'Notes';

  @override
  String get navFinances => 'Finances';

  @override
  String get navTracker => 'Tracker';

  @override
  String get navSplitBills => 'Split Bills';

  @override
  String get greetingMorning => 'Morning, Sun Shine!';

  @override
  String get greetingAfternoon => 'Had Lunch?';

  @override
  String get greetingEvening => 'Good Evening!';

  @override
  String get greetingNight => 'Time to sleep!';

  @override
  String noteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String get searchNotes => 'Search notes...';

  @override
  String get searchFinances => 'Search transactions...';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get newNote => 'New Note';

  @override
  String get newTransaction => 'New Transaction';

  @override
  String get search => 'Search';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get done => 'Done';

  @override
  String get close => 'Close';

  @override
  String get filter => 'Filter';

  @override
  String get sort => 'Sort';

  @override
  String get confirm => 'Confirm';

  @override
  String get back => 'Back';

  @override
  String get copy => 'Copy';

  @override
  String get share => 'Share';

  @override
  String get clear => 'Clear';

  @override
  String get apply => 'Apply';

  @override
  String get discard => 'Discard';

  @override
  String get undo => 'Undo';

  @override
  String get all => 'All';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get pinnedNotes => 'Pinned Notes';

  @override
  String get otherNotes => 'Other Notes';

  @override
  String get emptyNotesTitle => 'No notes yet';

  @override
  String get emptyNotesSubtitle => 'Tap + to capture your thoughts';

  @override
  String get archive => 'Archive';

  @override
  String get trash => 'Trash';

  @override
  String get restore => 'Restore';

  @override
  String get deletePermanently => 'Delete Permanently';

  @override
  String get lockedNote => 'Locked note';

  @override
  String get appLocked => 'App Locked';

  @override
  String get unlock => 'Unlock';

  @override
  String get noteTitlePlaceholder => 'Title';

  @override
  String get noteBodyPlaceholder => 'Start typing...';

  @override
  String get manageTags => 'Manage Tags';

  @override
  String get income => 'Income';

  @override
  String get expense => 'Expense';

  @override
  String get balance => 'Balance';

  @override
  String get netBalance => 'Net Balance';

  @override
  String get monthlySpending => 'Monthly Spending';

  @override
  String get dailySafeToSpend => 'Safe to Spend Today';

  @override
  String get ledger => 'Ledger';

  @override
  String get breakdown => 'Breakdown';

  @override
  String get budgets => 'Budgets';

  @override
  String get savings => 'Savings';

  @override
  String get savingsGoals => 'Savings Goals';

  @override
  String get deposit => 'Deposit';

  @override
  String get dailyAccount => 'Daily Account';

  @override
  String get savingsVault => 'Savings Vault';

  @override
  String get targetAmount => 'Target Amount';

  @override
  String get currentAmount => 'Current Amount';

  @override
  String get noTransactionsYet => 'No financial data yet';

  @override
  String get categories => 'Categories';

  @override
  String get splitBillsTitle => 'Split Bills';

  @override
  String get settleUp => 'Settle Up';

  @override
  String get equalSplit => 'Equal Split';

  @override
  String get customSplit => 'Custom Split';

  @override
  String get paidBy => 'Paid by';

  @override
  String get sendReminder => 'Send Reminder';

  @override
  String cycleDay(int day) {
    return 'Cycle Day $day';
  }

  @override
  String get periodLog => 'Period Log';

  @override
  String get symptoms => 'Symptoms';

  @override
  String get periodStart => 'Period Started';

  @override
  String get periodEnd => 'Period Ended';

  @override
  String get regular => 'Regular';

  @override
  String get irregular => 'Irregular';

  @override
  String get appearance => 'Appearance & UI';

  @override
  String get theme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System Default';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System Default';

  @override
  String get currency => 'Currency';

  @override
  String get security => 'Security & Privacy';

  @override
  String get backupRestore => 'Backup & Restore';

  @override
  String get about => 'About';

  @override
  String get onDeviceAi => 'On-Device AI';

  @override
  String get preferencesAndWorkspaces => 'Preferences & Workspaces';

  @override
  String get notesAndEditorWorkspace => 'Notes & Editor Workspace';

  @override
  String get financesAndHealthModules => 'Finances & Health Modules';

  @override
  String get privacyAndSecurity => 'Privacy & Security';

  @override
  String get syncAndBackups => 'Sync & Backups';

  @override
  String get aboutAndDeviceAi => 'About & Device AI';

  @override
  String get startFromTemplate => 'Start from a template';

  @override
  String get templateMeetingNotes => 'Meeting Notes';

  @override
  String get templateMeetingNotesDesc => 'Agenda, discussion, and action items';

  @override
  String get templateShoppingList => 'Shopping List';

  @override
  String get templateShoppingListDesc => 'A ready-to-tick checklist';

  @override
  String get templateJournal => 'Journal';

  @override
  String get templateJournalDesc => 'Daily reflection prompts';

  @override
  String get themeAndColorSystem => 'Theme & Color System';

  @override
  String get appThemeMode => 'App Theme Mode';

  @override
  String get dynamicWallpaperTheme => 'Dynamic Wallpaper Theme';

  @override
  String get dynamicWallpaperSubtitle =>
      'Match app colors with device wallpaper (Android 12+)';

  @override
  String get interactionAndAccessibility => 'Interaction & Accessibility';

  @override
  String get tactileHaptics => 'Tactile Haptics';

  @override
  String get tactileHapticsSubtitle =>
      'Restrained physical feedback for sliders, long-press, and actions';

  @override
  String get textScale => 'Text Scale';

  @override
  String get textScaleSubtitle => 'Global font sizing';

  @override
  String get textScaleSmall => 'Small';

  @override
  String get textScaleMedium => 'Medium';

  @override
  String get textScaleLarge => 'Large';

  @override
  String get appLanguage => 'App Language';

  @override
  String get selectCurrency => 'Select Currency';

  @override
  String noSettingsFound(String query) {
    return 'No settings matching \"$query\"';
  }

  @override
  String get quickSuggestions => 'Quick suggestions:';

  @override
  String get clearSelection => 'Clear selection';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String get closeSearch => 'Close search';

  @override
  String get clearQuery => 'Clear query';

  @override
  String get createNewFolder => 'Create New Folder';

  @override
  String get folderName => 'Folder name';

  @override
  String get filterByFolder => 'Filter by folder';

  @override
  String get newFolder => 'New Folder';

  @override
  String get allNotes => 'All Notes';

  @override
  String get checklistsAndTasks => 'Checklists & Tasks';

  @override
  String get archivedNotes => 'Archived Notes';

  @override
  String get trashBin => 'Trash Bin';

  @override
  String get sortNotes => 'Sort notes';

  @override
  String get sortByLastModified => 'Sort by Last Modified';

  @override
  String get sortByDateCreated => 'Sort by Date Created';

  @override
  String get sortByTitle => 'Sort by Title';

  @override
  String get sortByColor => 'Sort by Color';

  @override
  String get importNotes => 'Import Notes';

  @override
  String get switchToGridView => 'Switch to grid view';

  @override
  String get switchToListView => 'Switch to list view';

  @override
  String get selectPeriod => 'Select Period';

  @override
  String get thisMonth => 'This Month';

  @override
  String get lastMonth => 'Last Month';

  @override
  String get last90Days => 'Last 90 Days';

  @override
  String get thisYear => 'This Year';

  @override
  String get allTime => 'All Time (Full History)';

  @override
  String get customDateRange => 'Custom Date Range…';

  @override
  String get customDateRangeSubtitle =>
      'Pick exact start and end dates from calendar';

  @override
  String allTasksCompleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count tasks completed',
      one: '1 task completed',
    );
    return '$_temp0';
  }

  @override
  String moreItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more items',
      one: '1 more item',
    );
    return '+$_temp0';
  }

  @override
  String get manageCategories => 'Manage Categories';

  @override
  String get restoreDefaults => 'Restore defaults';

  @override
  String get restoreDefaultCategoriesTitle => 'Restore default categories?';

  @override
  String get restoreDefaultCategoriesContent =>
      'Custom categories will be removed and built-in categories reset to their default colors and keywords. Existing transactions keep their category labels.';

  @override
  String get categoriesRestored => 'Categories restored to defaults';

  @override
  String get newCategory => 'New Category';

  @override
  String get editCategory => 'Edit Category';

  @override
  String get categoryName => 'Category Name';

  @override
  String get categoryNameRequired => 'Category name required';

  @override
  String get categoryNameExists => 'Category name already exists';

  @override
  String get icon => 'Icon';

  @override
  String get colour => 'Colour';

  @override
  String get keywords => 'Keywords';

  @override
  String get addKeywordHint => 'Add keyword…';

  @override
  String get noKeywords => 'No keywords';

  @override
  String get deleteCategoryTooltip => 'Delete category';

  @override
  String get editCategoryTooltip => 'Edit category';

  @override
  String get cannotDeleteOtherCategory =>
      'The \"Other\" fallback category cannot be deleted.';

  @override
  String deleteCategoryTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get deleteCategoryContent =>
      'Existing transactions with this category will be reassigned to \"Other\" so your history stays intact.';

  @override
  String get cyclePhaseGuide => 'Cycle Phase Guide';

  @override
  String get menstrualPhase => 'Menstrual Phase';

  @override
  String get menstrualPhaseDays => 'Days 1–5';

  @override
  String get menstrualPhaseDesc =>
      'Uterine lining sheds. Energy is lower; prioritize rest, hydration, and gentle movement.';

  @override
  String get follicularPhase => 'Follicular Phase';

  @override
  String get follicularPhaseDays => 'Days 6–13';

  @override
  String get follicularPhaseDesc =>
      'Estrogen rises as follicles mature. Energy, mood, and creative focus naturally peak.';

  @override
  String get ovulatoryPhase => 'Ovulatory Phase';

  @override
  String get ovulatoryPhaseDays => 'Days 14–16';

  @override
  String get ovulatoryPhaseDesc =>
      'Luteinizing hormone surge triggers egg release. Peak confidence, social energy, and fertility.';

  @override
  String get lutealPhase => 'Luteal Phase';

  @override
  String get lutealPhaseDays => 'Days 17–28';

  @override
  String get lutealPhaseDesc =>
      'Progesterone rises. Energy turns inward; PMS symptoms may occur. Prioritize winding down.';

  @override
  String get symptomCramps => 'Cramps';

  @override
  String get symptomBloating => 'Bloating';

  @override
  String get symptomHeadache => 'Headache';

  @override
  String get symptomFatigue => 'Fatigue';

  @override
  String get symptomAcne => 'Acne';

  @override
  String get symptomMoodSwings => 'Mood Swings';

  @override
  String get symptomNausea => 'Nausea';

  @override
  String get symptomBackache => 'Backache';

  @override
  String get intensityLight => 'Light';

  @override
  String get intensityMedium => 'Medium';

  @override
  String get intensityHeavy => 'Heavy';

  @override
  String get startDateAfterEndDate => 'Start date cannot be after end date';

  @override
  String get overlapDetectedTitle => 'Overlap Detected';

  @override
  String get overlapDetectedMessage =>
      'The selected dates overlap with an existing logged period. Please adjust the dates.';

  @override
  String notesMovedToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes moved to Trash',
      one: 'Note moved to Trash',
    );
    return '$_temp0';
  }

  @override
  String get lockedNoteDescription =>
      'This note is protected with a password or biometrics.';

  @override
  String get unlockNote => 'Unlock Note';

  @override
  String get timeJustNow => 'Just now';

  @override
  String timeMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String timeHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String get appLockSubtitle =>
      'Require authentication to open app. Home screen widgets still display your info.';

  @override
  String get appLockAuthReason => 'Please authenticate to access the app';

  @override
  String get appLockNoCredentials =>
      'No screen lock or biometric credentials enrolled on this device.';

  @override
  String get appLockAuthFailed => 'Authentication failed. Please try again.';

  @override
  String get disableAppLock => 'Disable App Lock';

  @override
  String get autoLockTimeoutTitle => 'Auto-Lock Timeout';

  @override
  String get timeoutImmediately => 'Immediately';

  @override
  String timeoutSeconds(int seconds) {
    return '$seconds Seconds';
  }

  @override
  String timeoutMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes Minutes',
      one: '1 Minute',
    );
    return '$_temp0';
  }

  @override
  String get peerToPeerSync => 'Peer-to-Peer Sync';

  @override
  String get p2pDeviceSync => 'P2P Device Sync';

  @override
  String get p2pDeviceSyncSubtitle =>
      'Zero-cloud Wi-Fi sync for notes and financial records';

  @override
  String get encryptedJsonBackups => 'Encrypted JSON Backups';

  @override
  String get exportBackup => 'Export Backup';

  @override
  String get exportBackupSubtitle =>
      'Save notes and ledgers to an encrypted file';

  @override
  String get importBackup => 'Import Backup';

  @override
  String get importBackupSubtitle =>
      'Restore from an encrypted JSON backup file';

  @override
  String get snapshotsAndRecovery => 'Snapshots & Recovery';

  @override
  String get snapshotsAndRecoverySubtitle =>
      'Inspect or restore rolling pre-migration & pre-sync snapshots';

  @override
  String get automatedBackgroundBackups => 'Automated Background Backups';

  @override
  String get automaticBackups => 'Automatic Backups';

  @override
  String get automaticBackupsSubtitle =>
      'Schedule regular encrypted local backups';

  @override
  String get backupFrequency => 'Backup Frequency';

  @override
  String get backupFrequencySubtitle => 'Frequency of automated backup tasks';

  @override
  String get backupLocation => 'Backup Location';

  @override
  String get secureAppStorage => 'Secure App Storage (Resilient)';

  @override
  String get lastAutoBackup => 'Last Auto Backup';

  @override
  String get lastAutoBackupSubtitle => 'Most recent successful backup';

  @override
  String get runAutoBackupNow => 'Run Auto-Backup Now';

  @override
  String get runAutoBackupNowSubtitle =>
      'Trigger and verify background auto-backup immediately';

  @override
  String get masterP2pDeviceSync => 'Master P2P Device Sync';

  @override
  String get crossNetworkRelaySettings => 'Cross-Network Relay Settings';

  @override
  String get syncAuditAndActivity => 'Sync Audit & Activity';

  @override
  String get biDirectionalP2pSync => 'Bi-Directional P2P Sync';

  @override
  String get syncingStatus => 'Syncing...';

  @override
  String get errorStatus => 'Error';

  @override
  String get unlinkedStatus => 'Unlinked';

  @override
  String get readyStatus => 'Ready';

  @override
  String get p2pUnlinkedSubtitle =>
      'Link a nearby phone or tablet to merge notes, ledgers & settings offline';

  @override
  String get p2pReadySubtitle =>
      'Merge notes, ledgers & settings non-destructively';

  @override
  String get pairDevice => 'Pair Device';

  @override
  String get pairAgain => 'Pair Again';

  @override
  String get myQr => 'My QR';

  @override
  String get syncAndMergeNow => 'Sync & Merge Now';

  @override
  String get syncCompletedSuccess => 'Sync completed successfully';

  @override
  String get syncFailed => 'Sync failed';

  @override
  String get retry => 'Retry';

  @override
  String get recentSyncEvents => 'Recent Sync Events';

  @override
  String get noSyncActivityYet => 'No sync activity recorded yet';

  @override
  String get noSyncActivitySubtitle =>
      'Sync events appear here whenever two devices exchange data.';

  @override
  String get searchingWifiSubnet => 'Searching for local Wi-Fi subnet...';

  @override
  String get syncAllPairedDevicesNow => 'Sync All Paired Devices Now';

  @override
  String get testPing => 'Test Ping';

  @override
  String get thisDeviceHostingInfo => 'This Device Hosting Info';

  @override
  String get modularEcosystem => 'Modular Ecosystem';

  @override
  String get financialManager => 'Financial Manager';

  @override
  String get financialManagerSubtitle =>
      'Expense tracking, SMS bank ledger & budgets';

  @override
  String get periodTracker => 'Period Tracker';

  @override
  String get periodTrackerSubtitle => 'Optional cycle tracking & predictions';

  @override
  String get ledgerAndBankAutomation => 'Ledger & Bank Automation';

  @override
  String get currencySubtitle => 'Base ledger currency symbol';

  @override
  String get smsBankImport => 'SMS Bank Import';

  @override
  String get smsBankImportSubtitle =>
      'Automatically import and parse transactions from bank SMS';

  @override
  String get smsAutomationRules => 'SMS & Bank Automation Rules';

  @override
  String get smsAutomationRulesSubtitle =>
      'Auto-sync, import rules, sender blocklist & parser testing';

  @override
  String get budgetsAndGoals => 'Budgets & Financial Goals';

  @override
  String get budgetsAndGoalsSubtitle =>
      'Monthly spending limits, analytics chart deck & visual targets';

  @override
  String get categoriesAndBudgets => 'Categories & Budgets';

  @override
  String get categoriesAndBudgetsSubtitle =>
      'Customise keywords, budget allocations & colors';

  @override
  String get onDeviceSmartAi => 'On-Device Smart AI';

  @override
  String get onDeviceSmartAiSubtitle =>
      'Smart merchant cleanup & automatic category classification';

  @override
  String get accountsVaultsAndSplits => 'Accounts, Vaults & Splits';

  @override
  String get recurringRulesTitle => 'Recurring Subscriptions & Rules';

  @override
  String get recurringRulesSubtitle =>
      'Track repeated bills, periodic income & salary reminders';

  @override
  String get manageSubscriptions => 'Manage Subscriptions';

  @override
  String get manageSubscriptionsSubtitle =>
      'Manage repeating bills, salaries & automated rules';

  @override
  String get savingsVaultDualAccounts => 'Savings Vault & Dual Accounts';

  @override
  String get savingsVaultDualAccountsSubtitle =>
      'Separate daily operating cash flow from long-term savings';

  @override
  String get accountNamesAndRouting => 'Account Names & Routing';

  @override
  String get splitBillsAndSharedDebts => 'Split Bills & Shared Debts';

  @override
  String get splitBillsAndSharedDebtsSubtitle =>
      'Group bill splitting, friend balances & receipt scanner';

  @override
  String get defaultPaymentDetails => 'Default Payment Details';

  @override
  String get healthAndPeriodTracker => 'Health & Period Tracker';

  @override
  String get discreetPrivacyMode => 'Discreet Privacy Mode';

  @override
  String get discreetPrivacyModeSubtitle =>
      'Conceal cycle day numbers and phases on dashboard with tap-to-reveal';

  @override
  String get discreetNotificationText => 'Discreet Notification Text';

  @override
  String get discreetNotificationTextSubtitle =>
      'Text shown in cycle prediction alerts';

  @override
  String get autoBackupRecoveryKey => 'Auto-Backup Recovery Key';

  @override
  String get autoBackupRecoveryKeySubtitle =>
      'Copy or import key to restore encrypted auto-backups';

  @override
  String get perModulePrivacyLocks => 'Module Locks & Screen Protection';

  @override
  String get lockFinances => 'Lock Finances Tab';

  @override
  String get lockFinancesSubtitle =>
      'Require authentication to open Finances. Finance widgets still display summaries.';

  @override
  String get lockHealth => 'Lock Health Tab';

  @override
  String get lockHealthSubtitle => 'Require authentication to open Health';

  @override
  String get screenshotShield => 'Screenshot Shield';

  @override
  String get screenshotShieldSubtitle =>
      'Block screenshots and screen recording on Android';

  @override
  String get lockAppNow => 'Lock App Now';

  @override
  String get hideWidgetDataWhenLocked => 'Hide Widget Content When Locked';

  @override
  String get hideWidgetDataWhenLockedSubtitle =>
      'Mask financial balances with •••• and hide tasks on home screen widgets when locked';

  @override
  String get financesDisabledShortcutHint =>
      'Enable Financial Manager in Settings to use this shortcut';

  @override
  String get pinToHomeScreen => 'Pin to Home Screen';

  @override
  String get pinToHomeScreenSubtitle =>
      'Add adaptive home screen widgets directly to your launcher with 1-tap pinning.';

  @override
  String get pinWidgetTasksTitle => 'Tasks & Notes';

  @override
  String get pinWidgetTasksDesc =>
      'Interactive checklist with 1-tap completion, list picker, and quick task capture.';

  @override
  String get pinWidgetFinancesTitle => 'Finances';

  @override
  String get pinWidgetFinancesDesc =>
      'Daily and monthly cash flow, dual account balances, and spending pace sparkline.';

  @override
  String get pinAction => 'Pin';

  @override
  String get pinWidgetSent => 'Pin request sent to your launcher';

  @override
  String get pinWidgetUnsupported =>
      'Launcher pinning not supported. Add from your home screen widget menu.';

  @override
  String get loading => 'Loading';

  @override
  String deleteItemWithLabel(String label) {
    return 'Delete $label';
  }

  @override
  String get moreOptions => 'More options';

  @override
  String get showAll => 'Show all';

  @override
  String get setLimit => 'Set limit';

  @override
  String get clearFilter => 'Clear filter';

  @override
  String get deleteForever => 'Delete Forever';

  @override
  String get deleteForeverConfirm =>
      'Delete this transaction permanently? It will be removed from backups and SMS auto-import will ignore it.';

  @override
  String get permanentDeleteWarning => 'Permanently remove item';

  @override
  String get restoreItem => 'Restore item';

  @override
  String get financesTools => 'Finances Tools';

  @override
  String get healthTools => 'Health Tools';

  @override
  String get notesTools => 'Notes Tools';

  @override
  String get spotlightSearchHint =>
      'Search notes, finances, health, settings or type /...';

  @override
  String get commandPaletteTitle => 'Spotlight Command';

  @override
  String get wellnessNavLabel => 'Wellness';

  @override
  String get emptyFolderTitle => 'No notes in this folder';

  @override
  String get emptyTagTitle => 'No notes with this tag';

  @override
  String get archiveAction => 'Archive';

  @override
  String get trashAction => 'Trash';

  @override
  String get safeZones => 'Safe Zones';

  @override
  String get wordLimit => 'Word Limit';

  @override
  String get tableAddRow => 'Add Row';

  @override
  String get tableAddCol => 'Add Column';

  @override
  String get deleteTableConfirm => 'Delete this table from your note?';

  @override
  String editedAgo(String time) {
    return 'Edited $time';
  }

  @override
  String wordsCount(int count) {
    return '$count words';
  }

  @override
  String get todayLabel => 'Today';

  @override
  String get yesterdayLabel => 'Yesterday';

  @override
  String get dailyBalanceLabel => 'Daily';

  @override
  String get savingsBalanceLabel => 'Savings';

  @override
  String get splitAllSettled => 'All settled up';

  @override
  String get noMatchingFriends => 'No friends match this filter';

  @override
  String get showAllFriends => 'Show All';

  @override
  String get allocatedLabel => 'Allocated';

  @override
  String get remainingLabel => 'left';

  @override
  String get overAllocatedLabel => 'over';

  @override
  String get otpBypass => 'OTP bypass';

  @override
  String get includeDeletedSms => 'Include transactions you previously deleted';

  @override
  String get wellnessOverview => 'Wellness Overview';

  @override
  String get dailySummaryReady => 'Daily summary ready';

  @override
  String get tapToViewDetails => 'Tap to view details';

  @override
  String get showFullDetails => 'Show Full Details';

  @override
  String get addWellnessEntry => 'Add Wellness Entry';

  @override
  String get wellnessGuide => 'Wellness Guide';

  @override
  String get reminderSettings => 'Reminder Settings';

  @override
  String get checkInLabel => 'Check-in';

  @override
  String get energyDrained => 'Drained';

  @override
  String get energyLow => 'Low';

  @override
  String get energyBalanced => 'Balanced';

  @override
  String get energyGood => 'Good';

  @override
  String get energyVibrant => 'Vibrant';

  @override
  String get localDailyAlertDelivery => 'Local daily alert delivery';

  @override
  String cyclesLoggedProgress(int logged, int total) {
    return '$logged of $total cycles logged — add 2 cycle start dates to unlock regularity stats';
  }

  @override
  String get onboardingWelcomeHeadline =>
      'Your private workspace, always offline.';

  @override
  String get onboardingSetupFresh => 'Start Fresh';

  @override
  String get onboardingSetupPair => 'Pair Existing Device';

  @override
  String get onboardingSetupMigrate => 'Import Notes';

  @override
  String get onboardingPersonalizeTitle => 'Personalize Your Look';

  @override
  String get onboardingModulesTitle => 'Modular Powerups';

  @override
  String get onboardingReadyTitle => 'Ready to Explore!';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get onboardingConfigureP2p => 'Configure P2P Sync →';

  @override
  String get onboardingAiSectionTitle => 'On-Device AI Assistant';

  @override
  String get onboardingLivePreviewTitle => 'Live Workspace Preview';

  @override
  String get onboardingTrustOffline => 'Zero Cloud';

  @override
  String get onboardingTrustEncrypted => 'SQLCipher';

  @override
  String get onboardingTrustP2p => 'Local P2P';

  @override
  String get searchSettingsHint => 'Search settings, modules, or tools...';

  @override
  String get liveWorkspacePreview => 'Live Workspace Preview';

  @override
  String get p2pSyncTitle => 'Bi-Directional Device Sync';

  @override
  String get p2pBiDirectional => 'Bi-Directional Sync';

  @override
  String get p2pShowQr => 'Show QR';

  @override
  String get p2pScanQr => 'Scan QR';

  @override
  String get p2pEnterManually => 'Enter Manually';

  @override
  String get p2pUpToDate => 'Up to date (0 changes)';

  @override
  String get p2pWifiOfflineHint =>
      'Connect both devices to the same Wi-Fi network to display your local address.';

  @override
  String get p2pCopyCode => 'Copy Code';

  @override
  String get p2pShareUrl => 'Share URL';

  @override
  String get autoBackupDeleteConfirm =>
      'Delete this encrypted auto-backup file permanently?';

  @override
  String get voiceOfflineTitle => 'Offline Voice Input';

  @override
  String get voiceEnableToggle => 'Enable Offline Voice Input';

  @override
  String get voicePickLanguages => 'Step 1 · Choose Your Languages';
}
