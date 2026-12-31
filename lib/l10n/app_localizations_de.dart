// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Everything App';

  @override
  String get navNotes => 'Notizen';

  @override
  String get navFinances => 'Finanzen';

  @override
  String get navTracker => 'Zyklus';

  @override
  String get navSplitBills => 'Rechnungen Teilen';

  @override
  String get greetingMorning => 'Guten Morgen!';

  @override
  String get greetingAfternoon => 'Schon zu Mittag gegessen?';

  @override
  String get greetingEvening => 'Guten Abend!';

  @override
  String get greetingNight => 'Zeit zum Schlafen!';

  @override
  String noteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizen',
      one: '1 Notiz',
    );
    return '$_temp0';
  }

  @override
  String get searchNotes => 'Notizen durchsuchen...';

  @override
  String get searchFinances => 'Transaktionen durchsuchen...';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get newNote => 'Neue Notiz';

  @override
  String get newTransaction => 'Neue Transaktion';

  @override
  String get search => 'Suchen';

  @override
  String get save => 'Speichern';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get done => 'Fertig';

  @override
  String get close => 'Schließen';

  @override
  String get filter => 'Filtern';

  @override
  String get sort => 'Sortieren';

  @override
  String get confirm => 'Bestätigen';

  @override
  String get back => 'Zurück';

  @override
  String get copy => 'Kopieren';

  @override
  String get share => 'Teilen';

  @override
  String get clear => 'Löschen';

  @override
  String get apply => 'Anwenden';

  @override
  String get discard => 'Verwerfen';

  @override
  String get undo => 'Rückgängig';

  @override
  String get all => 'Alle';

  @override
  String get copiedToClipboard => 'In die Zwischenablage kopiert';

  @override
  String get pinnedNotes => 'Angeheftete Notizen';

  @override
  String get otherNotes => 'Andere Notizen';

  @override
  String get emptyNotesTitle => 'Noch keine Notizen';

  @override
  String get emptyNotesSubtitle => 'Tippe auf +, um Gedanken festzuhalten';

  @override
  String get archive => 'Archivieren';

  @override
  String get trash => 'Papierkorb';

  @override
  String get restore => 'Wiederherstellen';

  @override
  String get deletePermanently => 'Endgültig löschen';

  @override
  String get lockedNote => 'Gesperrte Notiz';

  @override
  String get appLocked => 'App gesperrt';

  @override
  String get unlock => 'Entsperren';

  @override
  String get noteTitlePlaceholder => 'Titel';

  @override
  String get noteBodyPlaceholder => 'Beginne zu tippen...';

  @override
  String get manageTags => 'Tags verwalten';

  @override
  String get income => 'Einnahmen';

  @override
  String get expense => 'Ausgaben';

  @override
  String get balance => 'Saldo';

  @override
  String get netBalance => 'Nettosaldo';

  @override
  String get monthlySpending => 'Monatliche Ausgaben';

  @override
  String get dailySafeToSpend => 'Heute verfügbar';

  @override
  String get ledger => 'Hauptbuch';

  @override
  String get breakdown => 'Aufschlüsselung';

  @override
  String get budgets => 'Budgets';

  @override
  String get savings => 'Ersparnisse';

  @override
  String get savingsGoals => 'Sparziele';

  @override
  String get deposit => 'Einzahlen';

  @override
  String get dailyAccount => 'Girokonto';

  @override
  String get savingsVault => 'Sparkonto';

  @override
  String get targetAmount => 'Zielbetrag';

  @override
  String get currentAmount => 'Aktueller Betrag';

  @override
  String get noTransactionsYet => 'Noch keine Finanzdaten';

  @override
  String get categories => 'Kategorien';

  @override
  String get splitBillsTitle => 'Rechnungen Teilen';

  @override
  String get settleUp => 'Abrechnen';

  @override
  String get equalSplit => 'Gleichmäßig teilen';

  @override
  String get customSplit => 'Individuell teilen';

  @override
  String get paidBy => 'Bezahlt von';

  @override
  String get sendReminder => 'Erinnerung senden';

  @override
  String cycleDay(int day) {
    return 'Zyklustag $day';
  }

  @override
  String get periodLog => 'Periodenprotokoll';

  @override
  String get symptoms => 'Symptome';

  @override
  String get periodStart => 'Periode begonnen';

  @override
  String get periodEnd => 'Periode beendet';

  @override
  String get regular => 'Regelmäßig';

  @override
  String get irregular => 'Unregelmäßig';

  @override
  String get appearance => 'Erscheinungsbild';

  @override
  String get theme => 'Design';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeSystem => 'Systemstandard';

  @override
  String get language => 'Sprache';

  @override
  String get languageSystem => 'Systemstandard';

  @override
  String get currency => 'Währung';

  @override
  String get security => 'Sicherheit & Datenschutz';

  @override
  String get backupRestore => 'Sicherung & Wiederherstellung';

  @override
  String get about => 'Über die App';

  @override
  String get onDeviceAi => 'On-Device KI';

  @override
  String get preferencesAndWorkspaces => 'Einstellungen & Bereiche';

  @override
  String get notesAndEditorWorkspace => 'Notizen & Editor';

  @override
  String get financesAndHealthModules => 'Finanzen & Gesundheit';

  @override
  String get privacyAndSecurity => 'Datenschutz & Sicherheit';

  @override
  String get syncAndBackups => 'Synchronisierung & Backups';

  @override
  String get aboutAndDeviceAi => 'Über die App & KI';

  @override
  String get startFromTemplate => 'Aus Vorlage erstellen';

  @override
  String get templateMeetingNotes => 'Besprechungsnotizen';

  @override
  String get templateMeetingNotesDesc => 'Agenda, Diskussion und Aufgaben';

  @override
  String get templateShoppingList => 'Einkaufsliste';

  @override
  String get templateShoppingListDesc => 'Checkliste zum Abhaken';

  @override
  String get templateJournal => 'Tagebuch';

  @override
  String get templateJournalDesc => 'Tägliche Reflexionsfragen';

  @override
  String get themeAndColorSystem => 'Design & Farbsystem';

  @override
  String get appThemeMode => 'App-Design';

  @override
  String get dynamicWallpaperTheme => 'Dynamische Hintergrundfarben';

  @override
  String get dynamicWallpaperSubtitle =>
      'Farben an das Geräte-Hintergrundbild anpassen (Android 12+)';

  @override
  String get interactionAndAccessibility => 'Interaktion & Barrierefreiheit';

  @override
  String get tactileHaptics => 'Haptisches Feedback';

  @override
  String get tactileHapticsSubtitle =>
      'Dezente Vibration bei Schiebereglern und Aktionen';

  @override
  String get textScale => 'Schriftgröße';

  @override
  String get textScaleSubtitle => 'Globale Textskalierung';

  @override
  String get textScaleSmall => 'Klein';

  @override
  String get textScaleMedium => 'Mittel';

  @override
  String get textScaleLarge => 'Groß';

  @override
  String get appLanguage => 'App-Sprache';

  @override
  String get selectCurrency => 'Währung wählen';

  @override
  String noSettingsFound(String query) {
    return 'Keine Einstellungen für \"$query\" gefunden';
  }

  @override
  String get quickSuggestions => 'Schnellvorschläge:';

  @override
  String get clearSelection => 'Auswahl aufheben';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ausgewählt',
      one: '1 ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Alle auswählen';

  @override
  String get deselectAll => 'Alle abwählen';

  @override
  String get closeSearch => 'Suche schließen';

  @override
  String get clearQuery => 'Eingabe löschen';

  @override
  String get createNewFolder => 'Neuen Ordner erstellen';

  @override
  String get folderName => 'Ordnername';

  @override
  String get filterByFolder => 'Nach Ordner filtern';

  @override
  String get newFolder => 'Neuer Ordner';

  @override
  String get allNotes => 'Alle Notizen';

  @override
  String get checklistsAndTasks => 'Checklisten & Aufgaben';

  @override
  String get archivedNotes => 'Archivierte Notizen';

  @override
  String get trashBin => 'Papierkorb';

  @override
  String get sortNotes => 'Notizen sortieren';

  @override
  String get sortByLastModified => 'Nach Änderungsdatum';

  @override
  String get sortByDateCreated => 'Nach Erstellungsdatum';

  @override
  String get sortByTitle => 'Nach Titel';

  @override
  String get sortByColor => 'Nach Farbe';

  @override
  String get importNotes => 'Notizen importieren';

  @override
  String get switchToGridView => 'Zur Rasteransicht wechseln';

  @override
  String get switchToListView => 'Zur Listenansicht wechseln';

  @override
  String get selectPeriod => 'Zeitraum auswählen';

  @override
  String get thisMonth => 'Diesen Monat';

  @override
  String get lastMonth => 'Letzten Monat';

  @override
  String get last90Days => 'Letzte 90 Tage';

  @override
  String get thisYear => 'Dieses Jahr';

  @override
  String get allTime => 'Gesamter Zeitraum';

  @override
  String get customDateRange => 'Benutzerdefinierter Zeitraum…';

  @override
  String get customDateRangeSubtitle =>
      'Start- und Enddatum im Kalender wählen';

  @override
  String allTasksCompleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Aufgaben erledigt',
      one: '1 Aufgabe erledigt',
    );
    return '$_temp0';
  }

  @override
  String moreItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Elemente',
      one: '1 weiteres Element',
    );
    return '+$_temp0';
  }

  @override
  String get manageCategories => 'Kategorien verwalten';

  @override
  String get restoreDefaults => 'Standard wiederherstellen';

  @override
  String get restoreDefaultCategoriesTitle =>
      'Standardkategorien wiederherstellen?';

  @override
  String get restoreDefaultCategoriesContent =>
      'Benutzerdefinierte Kategorien werden entfernt und integrierte Kategorien auf ihre Standardfarben und Schlüsselwörter zurückgesetzt. Bestehende Transaktionen behalten ihre Kategoriebezeichnungen.';

  @override
  String get categoriesRestored => 'Kategorien auf Standard zurückgesetzt';

  @override
  String get newCategory => 'Neue Kategorie';

  @override
  String get editCategory => 'Kategorie bearbeiten';

  @override
  String get categoryName => 'Kategoriename';

  @override
  String get categoryNameRequired => 'Kategoriename erforderlich';

  @override
  String get categoryNameExists => 'Kategoriename existiert bereits';

  @override
  String get icon => 'Symbol';

  @override
  String get colour => 'Farbe';

  @override
  String get keywords => 'Schlüsselwörter';

  @override
  String get addKeywordHint => 'Schlüsselwort hinzufügen…';

  @override
  String get noKeywords => 'Keine Schlüsselwörter';

  @override
  String get deleteCategoryTooltip => 'Kategorie löschen';

  @override
  String get editCategoryTooltip => 'Kategorie bearbeiten';

  @override
  String get cannotDeleteOtherCategory =>
      'Die Standardkategorie „Sonstiges“ kann nicht gelöscht werden.';

  @override
  String deleteCategoryTitle(String name) {
    return '„$name“ löschen?';
  }

  @override
  String get deleteCategoryContent =>
      'Bestehende Transaktionen mit dieser Kategorie werden „Sonstiges“ zugewiesen, damit der Verlauf erhalten bleibt.';

  @override
  String get cyclePhaseGuide => 'Zyklusphasen-Leitfaden';

  @override
  String get menstrualPhase => 'Menstruationsphase';

  @override
  String get menstrualPhaseDays => 'Tage 1–5';

  @override
  String get menstrualPhaseDesc =>
      'Die Gebärmutterschleimhaut wird abgestoßen. Geringere Energie; Ruhe, Flüssigkeitszufuhr und sanfte Bewegung bevorzugen.';

  @override
  String get follicularPhase => 'Follikelphase';

  @override
  String get follicularPhaseDays => 'Tage 6–13';

  @override
  String get follicularPhaseDesc =>
      'Östrogen steigt mit der Eizellreifung. Energie, Stimmung und Kreativität erreichen ihren Höhepunkt.';

  @override
  String get ovulatoryPhase => 'Ovulationsphase';

  @override
  String get ovulatoryPhaseDays => 'Tage 14–16';

  @override
  String get ovulatoryPhaseDesc =>
      'LH-Anstieg löst den Eisprung aus. Höchststand an Selbstvertrauen, sozialer Energie und Fruchtbarkeit.';

  @override
  String get lutealPhase => 'Lutealphase';

  @override
  String get lutealPhaseDays => 'Tage 17–28';

  @override
  String get lutealPhaseDesc =>
      'Progesteron steigt. Energie zieht sich nach innen; PMS-Symptome möglich. Entspannung priorisieren.';

  @override
  String get symptomCramps => 'Krämpfe';

  @override
  String get symptomBloating => 'Blähungen';

  @override
  String get symptomHeadache => 'Kopfschmerzen';

  @override
  String get symptomFatigue => 'Müdigkeit';

  @override
  String get symptomAcne => 'Akne';

  @override
  String get symptomMoodSwings => 'Stimmungsschwankungen';

  @override
  String get symptomNausea => 'Übelkeit';

  @override
  String get symptomBackache => 'Rückenschmerzen';

  @override
  String get intensityLight => 'Leicht';

  @override
  String get intensityMedium => 'Mittel';

  @override
  String get intensityHeavy => 'Stark';

  @override
  String get startDateAfterEndDate =>
      'Das Startdatum darf nicht nach dem Enddatum liegen';

  @override
  String get overlapDetectedTitle => 'Überschneidung erkannt';

  @override
  String get overlapDetectedMessage =>
      'Die ausgewählten Daten überschneiden sich mit einer bereits eingetragenen Periode. Bitte Daten anpassen.';

  @override
  String notesMovedToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizen in den Papierkorb verschoben',
      one: 'Notiz in den Papierkorb verschoben',
    );
    return '$_temp0';
  }

  @override
  String get lockedNoteDescription =>
      'Diese Notiz ist durch ein Passwort oder Biometrie geschützt.';

  @override
  String get unlockNote => 'Notiz entsperren';

  @override
  String get timeJustNow => 'Gerade eben';

  @override
  String timeMinutesAgo(int minutes) {
    return 'vor $minutes Min.';
  }

  @override
  String timeHoursAgo(int hours) {
    return 'vor $hours Std.';
  }

  @override
  String get appLockSubtitle =>
      'Authentifizierung zum Öffnen der App erforderlich. Startbildschirm-Widgets zeigen weiterhin Infos an.';

  @override
  String get appLockAuthReason =>
      'Bitte authentifiziere dich, um auf die App zuzugreifen';

  @override
  String get appLockNoCredentials =>
      'Auf diesem Gerät ist keine Bildschirmsperre oder Biometrie eingerichtet.';

  @override
  String get appLockAuthFailed =>
      'Authentifizierung fehlgeschlagen. Bitte versuche es erneut.';

  @override
  String get disableAppLock => 'App-Sperre deaktivieren';

  @override
  String get autoLockTimeoutTitle => 'Zeitlimit für Auto-Sperre';

  @override
  String get timeoutImmediately => 'Sofort';

  @override
  String timeoutSeconds(int seconds) {
    return '$seconds Sekunden';
  }

  @override
  String timeoutMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes Minuten',
      one: '1 Minute',
    );
    return '$_temp0';
  }

  @override
  String get peerToPeerSync => 'Peer-to-Peer-Sync';

  @override
  String get p2pDeviceSync => 'P2P-Gerätesync';

  @override
  String get p2pDeviceSyncSubtitle =>
      'WLAN-Sync ohne Cloud für Notizen und Finanzdaten';

  @override
  String get encryptedJsonBackups => 'Verschlüsselte JSON-Backups';

  @override
  String get exportBackup => 'Backup exportieren';

  @override
  String get exportBackupSubtitle =>
      'Notizen und Finanzen verschlüsselt speichern';

  @override
  String get importBackup => 'Backup importieren';

  @override
  String get importBackupSubtitle =>
      'Aus einer verschlüsselten JSON-Backupdatei wiederherstellen';

  @override
  String get snapshotsAndRecovery => 'Schnappschüsse & Wiederherstellung';

  @override
  String get snapshotsAndRecoverySubtitle =>
      'Automatische Datenbank-Schnappschüsse prüfen oder wiederherstellen';

  @override
  String get automatedBackgroundBackups => 'Automatische Hintergrund-Backups';

  @override
  String get automaticBackups => 'Automatische Backups';

  @override
  String get automaticBackupsSubtitle =>
      'Regelmäßige verschlüsselte lokale Backups planen';

  @override
  String get backupFrequency => 'Backup-Häufigkeit';

  @override
  String get backupFrequencySubtitle => 'Intervall für automatische Backups';

  @override
  String get backupLocation => 'Backup-Speicherort';

  @override
  String get secureAppStorage => 'Sicherer App-Speicher (Stabil)';

  @override
  String get lastAutoBackup => 'Letztes Auto-Backup';

  @override
  String get lastAutoBackupSubtitle => 'Letztes erfolgreiches Backup';

  @override
  String get runAutoBackupNow => 'Auto-Backup jetzt starten';

  @override
  String get runAutoBackupNowSubtitle =>
      'Hintergrund-Backup sofort ausführen und prüfen';

  @override
  String get masterP2pDeviceSync => 'Master-P2P-Gerätesync';

  @override
  String get crossNetworkRelaySettings =>
      'Netzwerkübergreifende Relay-Einstellungen';

  @override
  String get syncAuditAndActivity => 'Sync-Protokoll & Aktivität';

  @override
  String get biDirectionalP2pSync => 'Bidirektionaler P2P-Sync';

  @override
  String get syncingStatus => 'Synchronisiere...';

  @override
  String get errorStatus => 'Fehler';

  @override
  String get unlinkedStatus => 'Unverknüpft';

  @override
  String get readyStatus => 'Bereit';

  @override
  String get p2pUnlinkedSubtitle =>
      'Verknüpfe ein Gerät in der Nähe, um Notizen, Finanzen & Einstellungen offline abzugleichen';

  @override
  String get p2pReadySubtitle =>
      'Notizen, Finanzen & Einstellungen verlustfrei zusammenführen';

  @override
  String get pairDevice => 'Gerät koppeln';

  @override
  String get pairAgain => 'Erneut koppeln';

  @override
  String get myQr => 'Mein QR';

  @override
  String get syncAndMergeNow => 'Jetzt synchronisieren';

  @override
  String get syncCompletedSuccess =>
      'Synchronisierung erfolgreich abgeschlossen';

  @override
  String get syncFailed => 'Synchronisierung fehlgeschlagen';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get recentSyncEvents => 'Letzte Sync-Ereignisse';

  @override
  String get noSyncActivityYet => 'Noch keine Sync-Aktivität aufgezeichnet';

  @override
  String get noSyncActivitySubtitle =>
      'Sync-Ereignisse erscheinen hier, sobald zwei Geräte Daten austauschen.';

  @override
  String get searchingWifiSubnet => 'Suche nach lokalem WLAN-Subnetz...';

  @override
  String get syncAllPairedDevicesNow =>
      'Alle gekoppelten Geräte jetzt synchronisieren';

  @override
  String get testPing => 'Test-Ping';

  @override
  String get thisDeviceHostingInfo => 'Host-Info dieses Geräts';

  @override
  String get modularEcosystem => 'Modulares Ökosystem';

  @override
  String get financialManager => 'Finanzmanager';

  @override
  String get financialManagerSubtitle =>
      'Ausgaben-Tracking, SMS-Bankbuch & Budgets';

  @override
  String get periodTracker => 'Zyklus-Tracker';

  @override
  String get periodTrackerSubtitle =>
      'Optionale Zyklusverfolgung & Vorhersagen';

  @override
  String get ledgerAndBankAutomation => 'Konto- & Bankautomation';

  @override
  String get currencySubtitle => 'Basis-Währungssymbol';

  @override
  String get smsBankImport => 'SMS-Bankimport';

  @override
  String get smsBankImportSubtitle =>
      'Transaktionen aus Bank-SMS automatisch importieren';

  @override
  String get smsAutomationRules => 'SMS- & Bank-Automationsregeln';

  @override
  String get smsAutomationRulesSubtitle =>
      'Auto-Sync, Importregeln, Sperrliste & Parser-Test';

  @override
  String get budgetsAndGoals => 'Budgets & Finanzziele';

  @override
  String get budgetsAndGoalsSubtitle =>
      'Monatliche Ausgabenlimits, Diagramme & Sparziele';

  @override
  String get categoriesAndBudgets => 'Kategorien & Budgets';

  @override
  String get categoriesAndBudgetsSubtitle =>
      'Schlüsselwörter, Budgetlimits & Farben anpassen';

  @override
  String get onDeviceSmartAi => 'Lokale Smart-KI';

  @override
  String get onDeviceSmartAiSubtitle =>
      'Intelligente Händlerbereinigung & automatische Kategorisierung';

  @override
  String get accountsVaultsAndSplits => 'Konten, Tresor & Aufteilungen';

  @override
  String get recurringRulesTitle => 'Wiederkehrende Abos & Regeln';

  @override
  String get recurringRulesSubtitle =>
      'Wiederholte Rechnungen, Einkommen & Gehaltserinnerungen';

  @override
  String get manageSubscriptions => 'Abos verwalten';

  @override
  String get manageSubscriptionsSubtitle =>
      'Wiederkehrende Rechnungen, Gehälter & Regeln verwalten';

  @override
  String get savingsVaultDualAccounts => 'Spartresor & Doppelkonten';

  @override
  String get savingsVaultDualAccountsSubtitle =>
      'Tägliche Ausgaben von langfristigen Ersparnissen trennen';

  @override
  String get accountNamesAndRouting => 'Kontonamen & Zuweisung';

  @override
  String get splitBillsAndSharedDebts => 'Geteilte Rechnungen & Schulden';

  @override
  String get splitBillsAndSharedDebtsSubtitle =>
      'Gruppenrechnungen teilen, Freundesalden & Belegscanner';

  @override
  String get defaultPaymentDetails => 'Standard-Zahlungsdetails';

  @override
  String get healthAndPeriodTracker => 'Gesundheit & Zyklus-Tracker';

  @override
  String get discreetPrivacyMode => 'Diskreter Privatmodus';

  @override
  String get discreetPrivacyModeSubtitle =>
      'Zyklustage und -phasen auf dem Dashboard erst nach Antippen anzeigen';

  @override
  String get discreetNotificationText => 'Diskreter Benachrichtigungstext';

  @override
  String get discreetNotificationTextSubtitle =>
      'Text für Zyklus-Vorhersagebenachrichtigungen';

  @override
  String get autoBackupRecoveryKey => 'Auto-Backup-Wiederherstellungsschlüssel';

  @override
  String get autoBackupRecoveryKeySubtitle =>
      'Schlüssel kopieren oder importieren, um verschlüsselte Backups wiederherzustellen';

  @override
  String get perModulePrivacyLocks => 'Modulsperren & Bildschirmschutz';

  @override
  String get lockFinances => 'Finanzen-Tab sperren';

  @override
  String get lockFinancesSubtitle =>
      'Authentifizierung zum Öffnen von Finanzen erforderlich. Finanz-Widgets zeigen weiterhin Übersichten an.';

  @override
  String get lockHealth => 'Gesundheit-Tab sperren';

  @override
  String get lockHealthSubtitle =>
      'Authentifizierung zum Öffnen von Gesundheit erforderlich';

  @override
  String get screenshotShield => 'Screenshot-Schutz';

  @override
  String get screenshotShieldSubtitle =>
      'Screenshots und Bildschirmaufnahmen unter Android blockieren';

  @override
  String get lockAppNow => 'App jetzt sperren';

  @override
  String get hideWidgetDataWhenLocked => 'Widget-Inhalte bei Sperre ausblenden';

  @override
  String get hideWidgetDataWhenLockedSubtitle =>
      'Kontostände mit •••• maskieren und Aufgaben in Widgets bei Sperre ausblenden';

  @override
  String get financesDisabledShortcutHint =>
      'Aktiviere den Finanzmanager in den Einstellungen, um diese Verknüpfung zu nutzen';

  @override
  String get pinToHomeScreen => 'Zum Startbildschirm hinzufügen';

  @override
  String get pinToHomeScreenSubtitle =>
      'Adaptive Startbildschirm-Widgets direkt per Fingertipp anheften.';

  @override
  String get pinWidgetTasksTitle => 'Aufgaben & Notizen';

  @override
  String get pinWidgetTasksDesc =>
      'Interaktive Checkliste mit 1-Tipp-Erledigung, Listenauswahl und Schnellerfassung.';

  @override
  String get pinWidgetFinancesTitle => 'Finanzen';

  @override
  String get pinWidgetFinancesDesc =>
      'Täglicher und monatlicher Cashflow, Kontostände und Ausgabenverlauf.';

  @override
  String get pinAction => 'Anheften';

  @override
  String get pinWidgetSent => 'Anfrage zum Anheften gesendet';

  @override
  String get pinWidgetUnsupported =>
      'Direktes Anheften nicht unterstützt. Über das Widget-Menü des Startbildschirms hinzufügen.';

  @override
  String get loading => 'Laden';

  @override
  String deleteItemWithLabel(String label) {
    return '$label löschen';
  }

  @override
  String get moreOptions => 'Weitere Optionen';

  @override
  String get showAll => 'Alle anzeigen';

  @override
  String get setLimit => 'Limit setzen';

  @override
  String get clearFilter => 'Filter löschen';

  @override
  String get deleteForever => 'Endgültig löschen';

  @override
  String get deleteForeverConfirm =>
      'Diese Transaktion endgültig löschen? Sie wird aus Backups entfernt und vom SMS-Autoimport ignoriert.';

  @override
  String get permanentDeleteWarning => 'Eintrag endgültig entfernen';

  @override
  String get restoreItem => 'Eintrag wiederherstellen';

  @override
  String get financesTools => 'Finanz-Tools';

  @override
  String get healthTools => 'Gesundheits-Tools';

  @override
  String get notesTools => 'Notiz-Tools';

  @override
  String get spotlightSearchHint =>
      'Notizen, Finanzen, Gesundheit, Einstellungen suchen...';

  @override
  String get commandPaletteTitle => 'Spotlight-Befehl';

  @override
  String get wellnessNavLabel => 'Wohlbefinden';

  @override
  String get emptyFolderTitle => 'Keine Notizen in diesem Ordner';

  @override
  String get emptyTagTitle => 'Keine Notizen mit diesem Tag';

  @override
  String get archiveAction => 'Archivieren';

  @override
  String get trashAction => 'Papierkorb';

  @override
  String get safeZones => 'Schutzbereiche';

  @override
  String get wordLimit => 'Wortlimit';

  @override
  String get tableAddRow => 'Zeile hinzufügen';

  @override
  String get tableAddCol => 'Spalte hinzufügen';

  @override
  String get deleteTableConfirm => 'Diese Tabelle aus der Notiz löschen?';

  @override
  String editedAgo(String time) {
    return 'Bearbeitet $time';
  }

  @override
  String wordsCount(int count) {
    return '$count Wörter';
  }

  @override
  String get todayLabel => 'Heute';

  @override
  String get yesterdayLabel => 'Gestern';

  @override
  String get dailyBalanceLabel => 'Alltag';

  @override
  String get savingsBalanceLabel => 'Sparen';

  @override
  String get splitAllSettled => 'Alles ausgeglichen';

  @override
  String get noMatchingFriends => 'Keine passenden Freunde gefunden';

  @override
  String get showAllFriends => 'Alle anzeigen';

  @override
  String get allocatedLabel => 'Zugewiesen';

  @override
  String get remainingLabel => 'übrig';

  @override
  String get overAllocatedLabel => 'drüber';

  @override
  String get otpBypass => 'OTP-Ausnahme';

  @override
  String get includeDeletedSms => 'Zuvor gelöschte Transaktionen einbeziehen';

  @override
  String get wellnessOverview => 'Wohlbefinden-Übersicht';

  @override
  String get dailySummaryReady => 'Tagesübersicht bereit';

  @override
  String get tapToViewDetails => 'Tippen für Details';

  @override
  String get showFullDetails => 'Alle Details zeigen';

  @override
  String get addWellnessEntry => 'Eintrag hinzufügen';

  @override
  String get wellnessGuide => 'Wohlbefinden-Leitfaden';

  @override
  String get reminderSettings => 'Erinnerungen';

  @override
  String get checkInLabel => 'Check-in';

  @override
  String get energyDrained => 'Erschöpft';

  @override
  String get energyLow => 'Niedrig';

  @override
  String get energyBalanced => 'Ausgeglichen';

  @override
  String get energyGood => 'Gut';

  @override
  String get energyVibrant => 'Energiegeladen';

  @override
  String get localDailyAlertDelivery => 'Lokale tägliche Zustellung';

  @override
  String cyclesLoggedProgress(int logged, int total) {
    return '$logged von $total Zyklen erfasst — 2 Startdaten für Statistiken hinzufügen';
  }

  @override
  String get onboardingWelcomeHeadline =>
      'Dein privater Arbeitsbereich, immer offline.';

  @override
  String get onboardingSetupFresh => 'Neu starten';

  @override
  String get onboardingSetupPair => 'Gerät koppeln';

  @override
  String get onboardingSetupMigrate => 'Notizen importieren';

  @override
  String get onboardingPersonalizeTitle => 'Design anpassen';

  @override
  String get onboardingModulesTitle => 'Modulare Funktionen';

  @override
  String get onboardingReadyTitle => 'Alles bereit!';

  @override
  String get onboardingGetStarted => 'Loslegen';

  @override
  String get onboardingConfigureP2p => 'P2P-Sync einrichten →';

  @override
  String get onboardingAiSectionTitle => 'Lokaler KI-Assistent';

  @override
  String get onboardingLivePreviewTitle => 'Live-Vorschau';

  @override
  String get onboardingTrustOffline => 'Ohne Cloud';

  @override
  String get onboardingTrustEncrypted => 'SQLCipher';

  @override
  String get onboardingTrustP2p => 'Lokales P2P';

  @override
  String get searchSettingsHint => 'Einstellungen, Module oder Tools suchen...';

  @override
  String get liveWorkspacePreview => 'Live-Vorschau';

  @override
  String get p2pSyncTitle => 'Bidirektionale Gerätesynchronisierung';

  @override
  String get p2pBiDirectional => 'Bidirektionaler Sync';

  @override
  String get p2pShowQr => 'QR zeigen';

  @override
  String get p2pScanQr => 'QR scannen';

  @override
  String get p2pEnterManually => 'Manuell eingeben';

  @override
  String get p2pUpToDate => 'Aktuell (0 Änderungen)';

  @override
  String get p2pWifiOfflineHint =>
      'Verbinde beide Geräte mit demselben WLAN, um die lokale Adresse anzuzeigen.';

  @override
  String get p2pCopyCode => 'Code kopieren';

  @override
  String get p2pShareUrl => 'URL teilen';

  @override
  String get autoBackupDeleteConfirm =>
      'Diese verschlüsselte Sicherungsdatei endgültig löschen?';

  @override
  String get voiceOfflineTitle => 'Offline-Spracheingabe';

  @override
  String get voiceEnableToggle => 'Offline-Spracheingabe aktivieren';

  @override
  String get voicePickLanguages => 'Schritt 1 · Sprachen auswählen';
}
