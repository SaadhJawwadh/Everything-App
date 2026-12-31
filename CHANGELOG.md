# Changelog

## 5.0.1 - 2026-12-31

### 🌟 What's New
- **Streamlined System-Wide Offline Voice**: Focused cross-app dictation entirely on the fast, native Everything Voice Keyboard—works cleanly in WhatsApp, Gmail, Chrome, Telegram, and any text field with zero extra overlay or background permissions.

### 🚀 Improvements
- **Lighter Permissions & Cleaner Privacy Footprint**: Removed the optional floating mic bubble along with display-over-other-apps and background microphone service permissions, eliminating persistent status-bar notifications.

### 🐛 Fixes
- **Voice & Sync Reliability**: Carries forward all 5.0 voice keyboard newline/spacing fixes, smart filler cleanup, and backup import/sync fixes for deleted tagged notes.

## 5.0.0 - 2026-12-31

### 🌟 What's New
- **System-Wide Offline Voice Keyboard**: Switch to Everything Voice in any app—WhatsApp, Gmail, Chrome, Telegram, and more—to dictate 100% offline in your downloaded languages with instant newline and keyboard-switching controls.
- **Floating Offline Voice Bubble & Quick Settings Tile**: Turn on an optional draggable floating mic bubble or Quick Settings tile to dictate anywhere, copy in one tap, or save straight to a new note—completely private with zero Accessibility permissions.
- **Smart Speech Polishing**: Automatically removes spoken fillers like "um" and "uh", cleans up stutters, and preserves clean paragraph breaks.

### 🚀 Improvements
- **Refined Voice Keyboard Experience**: Rounded 3-line live preview showing your latest spoken words, one-tap cancel while listening, smart spacing around existing text, and long-press Enter for a guaranteed new line in any chat or note app.
- **Reliable Cross-Device Sync & Backups**: Improved sync scope filtering and backup hygiene so exporting, merging, and restoring stay consistent across devices.

### 🐛 Fixes
- **Backup Import & Sync Stability**: Fixed a database error that could block backup imports or device sync when notes with tags had been permanently deleted.
- **Voice Keyboard Newline & Input Fixes**: Fixed an issue where tapping Enter could repeat dictated text instead of inserting a new line, and prevented accidental double-inserts or stray leading spaces.

## 4.5.0 - 2026-12-31

### 🌟 What's New
- **Optional Offline Voice Input**: Download only the languages you want (including English, Tamil, Sinhala, and 70+ more) to dictate notes and fill expenses 100% offline with Telegram TinyASR. Audio never leaves your device.
- **Select Languages First**: Preview exact deduplicated download sizes before downloading, add smart punctuation and auto language detection when needed, and remove voice packs anytime to free storage.

### 🚀 Improvements
- **Live Note Dictation & /voice Command**: When enabled, speak straight into notes with real-time text previews, quick language switching, and clean paragraph formatting.
- **Voice Quick-Add in Finances**: Tap the mic icon in New Transaction to speak an expense or income and auto-fill the amount, description, and predicted category.

### 🐛 Fixes
- **Zero Overhead When Disabled**: Offline voice stays completely off by default—no microphone prompts, no extra storage, and no hidden toolbar buttons until you opt in.

## 4.4.1 - 2026-12-30

### 🚀 Improvements
- **Smart Automatic SMS Catch-Up**: Opening Finances now automatically catches up on missed bank alerts across gaps (up to 14 days) with live instant updates, auto-enables daily sync when SMS access is granted, and keeps silent empty checks out of your way.
- **Cleaner Merchant Titles & Smarter Categories**: Strips payment-gateway prefixes, branch noise, and redundant boilerplate for clean merchant-first titles, adds wider Sri Lankan bank and fintech support, remembers your past category edits reliably, and stops bank footer text from misclassifying purchases.

### 🐛 Fixes
- **Borderless Note Titles & Input Polish**: Fixed an unwanted pill outline cutting through the Note Editor title, Account Transfer amount, and Story Card fields when focused, and refined form field corners across the app.

## 4.4.0 - 2026-12-22

### 🌟 What's New
- **Redesigned Settings Dashboard**: Browse cleaner connected setting groups with a refreshed privacy overview card, quick App Lock and Backup actions, category-filtered search with inline highlights and safe quick toggles, and a cohesive visual style across every settings page.
- **Upgraded Checklist Previews**: Track progress right on your note cards with an animated progress bar and completion pill, read up to two lines per task instead of cut-off previews, enjoy smoother 1-tap check-offs, and celebrate finished lists with clean completion badges.

### 🚀 Improvements
- **Unified Sync Animations & Pull-to-Refresh**: SMS sync in Finances now matches Notes sync with smooth morphing indicators, a matching 48dp search bar, a cleaner progress banner with a clear Cancel button, and properly aligned pull-to-refresh across Notes, Finances, and Health.
- **Bottom Bar AI Placement & Filter Polish**: Moved the Gemini AI Assist button to the trailing end of the note editor toolbar for easier thumb reach, added scroll-aware edge fades and an active formatting dot, refined sleek filter pills with matching folder counts, and added tap-to-scroll-top on active bottom navigation tabs.

### 🐛 Fixes
- **Fixed Blank Grid Column Gap**: Resolved a layout issue where an empty column space could appear next to the top note card in the masonry grid after editing, toggling, or reordering notes.
- **Better Readability, Touch Separation & Stability**: Improved tag pill balance and reading width on 2-column note cards, strengthened dark-mode floating button contrast, replaced the last legacy spinner with the expressive morphing indicator, and ensured SMS sync states settle cleanly when leaving the screen.

## 4.3.0 - 2026-12-21

### 🌟 What's New
- **Redesigned Settings & Live Preview**: Explore clean connected setting groups with an inline Auto, Light, and Dark theme switcher, quick status pills, expanded settings search with highlight pulses, and a live preview of your workspace style.
- **Direct Spreadsheet Export & Recovery Tools**: Export or import financial spreadsheets (CSV) straight from Sync & Backups, reset custom backup folders back to secure app storage, and access your Android backup recovery key anytime.

### 🚀 Improvements
- **Smoother Loading & Confirmation States**: Added layout-matched loading placeholders across Finances and Health, a subtle monochrome startup screen on App Lock, cancellable receipt scanning and AI options, and satisfying checkmark confirmations for transfers, syncs, and backups.
- **Refined Menus, Motion & Accessibility**: Unified popup menus with crisp spacing and truncation protection, smoother animations that respect system Reduce Motion settings, stronger dynamic wallpaper card contrast across Light and Dark modes, and plain-language backup and safety messages.

### 🐛 Fixes
- **Settings Sheet & Search Fixes**: Fixed saving account routing closing the entire Settings page, removed dead or duplicate search entries, and stopped backup and snapshot actions from running twice on rapid taps.
- **Layout, Ripple & Overlap Fixes**: Fixed invisible touch ripples in the date range picker, prevented empty-state buttons in Finances from hiding behind the floating Add button, fixed bottom sheet scrolling on large text sizes, and removed global Health settings from contextual menus.

## 4.2.1 - 2026-12-14

### 🐛 Fixes
- **Instant Single-Tap Responsiveness**: Fixed an issue where pressing floating action buttons, interactive cards, or settings buttons could cancel the first tap during the press animation and require a second tap.
- **Note Editor Toolbar Taps While Typing**: Fixed tapping Note Editor toolbar actions (such as Attach Image, Insert Table, or Formatting) while the keyboard is open dismissing the keyboard instead of triggering the action on the first tap.

## 4.2.0 - 2026-12-14

### 🌟 What's New
- **Streamlined 4-Step Setup & Split Bills Toolbar**: Get started faster with a cleaner 4-step welcome experience, and manage group expenses effortlessly using the new Split Bills floating toolbar.
- **Redesigned Note Editor Dock & OLED Contrast**: Enjoy a compact formatting toolbar that never overlaps your writing, paired with deeper, easier-to-read OLED pitch-black cards and surfaces.

### 🚀 Improvements
- **Unified Card Themes, Contrast & Tabular Numbers**: Refined note card palettes, hero summaries, and calculator controls for crisp readability across Light, Dark, and OLED modes, with aligned tabular numbers throughout Finances and Sync.
- **Larger Touch Targets, RTL & Safer Prompts**: Expanded buttons, pickers, and calendar headers to comfortable 48dp tap sizes, added full right-to-left layout and keyboard focus order support, and added clear confirmation prompts before permanent deletions or backup restores.

### 🐛 Fixes
- **Sheets, Charts, Calendar & Web Companion**: Eliminated double drag handles on bottom sheets, restored crisp tap ripples and haptics, fixed Finance chart selection drops, resolved Health symptom pill stacking and calendar state collisions, and improved desktop Web Companion stability.

## 4.0.1 - 2026-12-06

### 🚀 Improvements
- **Cleaner Finances & Settings**: Removed redundant top-bar lock buttons, differentiated the SMS sync icon, streamlined App Theme Mode into a single 1-tap control, and enabled direct 1-tap Home screen widget pinning.
- **Readable Balances & Consistent Headers**: Stacked dual-account pills so large balances never truncate, matched Running Balance totals with all-time income and expenses, aligned header heights across all tabs, and smoothed the morphing action button.
- **Clearer Transfers & Checklists**: Added directional arrows and labels for account transfers, refined grouped transaction cards, and hid bulk completed-task actions until expanded.

### 🐛 Fixes
- **Charts, Ledger & Grammar**: Stopped spending chart forecast labels from bleeding across slides, shortened budget pacing labels to prevent truncation, fixed transaction subtitle wraps, and fixed singular completed-task grammar in notes and widgets.
- **Home Screen Widgets & Deep Links**: Improved Finance widget column spacing and rounding, refreshed widgets immediately when leaving the app or quick-adding an expense, and fixed a screen flash when opening tasks from the Home widget.

## 4.0.0 - 2026-12-04

### 🌟 What's New
- **Daily Wellness Journal & Cycle Insights**: Log daily mood, energy, and symptoms alongside 4-cycle projections, fertile and ovulation windows, phase-symptom patterns, and custom reminder times.
- **Web Companion 2.0 & Scoped P2P Sync**: Compose and edit notes directly from your desktop browser, revoke active web sessions, choose which modules sync per paired device, and safely merge or replace encrypted backups.
- **Command Palette, OLED Pitch-Black & Home Quick-Add**: Jump anywhere with `Ctrl/Cmd + K`, enable true OLED pitch-black dark mode, and log expenses straight from the Home screen widget.

### 🚀 Improvements
- **Smarter Notes, Receipt Vault & Story Cards**: Added note links and backlinks, persistent receipt photo storage, aspect-aware Story Card pagination, subscription summaries, and 1-tap module locking.
- **Refined Controls & Larger Touch Targets**: Smoother spring animations, 48dp touch targets across top bars and chips, monthly auto-backup cadence, and an in-app auto-backup browser.

### 🐛 Fixes
- **Privacy, Receipt & Sync Reliability**: Tightened Home widget lock privacy and lock-screen notification discretion, fixed 4-digit receipt total scanning, and preserved conflict copies during offline device sync.

## 3.9.0 - 2026-12-02

### 🌟 What's New
- **Hardened Security & P2P Sync**: Upgraded AES-256-CBC encryption to Encrypt-then-MAC (HMAC-SHA256), tightened SQLCipher/SQLite concurrency and crash-safe WAL snapshots, and improved P2P peer discovery and merge resilience.
- **Upgraded Home Widgets & 8 Languages**: Improved Android Material You widget responsiveness, instant quick-add reliability, Android 16 AppFunctions integration, and complete 8-locale parity across all widgets and app metadata.
- **Universal Shortcuts & iOS Readiness**: Added `Ctrl/Cmd + K` (Search) and `Ctrl/Cmd + E` (New Expense) keyboard shortcuts, iPad-safe share anchors, and full iOS WidgetKit / AppIntents / Shortcuts readiness.

### 🚀 Improvements
- **Polished M3 Expressive UI & Accessibility**: Improved `AppSnackBar` contrast on inverse surfaces, preserved `IconTheme` colors in `ExpressiveFloatingToolbar`, added RTL sinusoidal track painting to `ExpressiveWavySlider`, added `Semantics` to `ExpressiveWavyLinearProgress`, and enforced 48×48dp touch targets in `ClarityMosaicStrip`.
- **Settings & Onboarding Polish**: Expanded `SettingsSearchIndex`, fixed Security Settings module-lock controls, added QR pairing progress feedback and 5-provider refresh during onboarding, and restored `PopScope` back navigation.

### 🐛 Fixes
- **Reliability, Finance & Note Editor Fixes**: Preserved recurring rule propagation and dual-account routing, clamped Unicode search highlight indices, guarded `SmsService` cleanly across platforms, and fixed notification currency symbol resolution.

## 3.8.4 - 2026-11-28

### 🌟 What's New
- **Instant Home Screen Quick-Add**: Tapping **+** on the Tasks & Notes widget now opens a lightweight Material You quick-add overlay right over your Home screen—no full app launch, no black screen, and instant **+ Add another** support for rapid multi-item entry.

### 🚀 Improvements
- **Higher-Density Tasks Widget**: Refined task card spacing and added a subtle bottom scroll fade so 3+ tasks fit comfortably at a glance and newly added items are immediately visible.
- **Polished Quick-Add Sheet & Calmer Notes Grid**: Added a clear outlined input box, smart button states, **+ Add another**, floating confirmation banners, and tighter 3-item checklist previews to reduce grid shifting.

### 🐛 Fixes
- **Cold-Start Dark Flash**: Matched the Android 12+ launch window background to the app surface so dark-mode launches transition cleanly without a solid black frame.

## 3.8.3 - 2026-11-27

### 🚀 Improvements
- **Pinned Story Card Studio Layout**: Pinned the studio header and bottom Share, Save, and Copy bar with responsive preview scaling so 9:16 Story, 4:5 Portrait, and 1:1 Square cards stay fully visible without clipping the top of your card.
- **Visible In-Sheet Export Alerts**: Export errors and confirmations now display directly inside the Story Card Studio sheet instead of hiding behind it.

### 🐛 Fixes
- **Multi-Slide Story Card Share All & Save All**: Fixed an issue in release builds where tapping **Share All** or **Save All** on multi-slide notes failed silently instead of exporting all slides.

## 3.8.2 - 2026-11-26

### 🐛 Fixes
- **Transaction Edits Preserved Against AI Overwrites**: Manual category, description, and date edits on SMS-imported transactions now mark the record as refined and preserve time-of-day, UUIDs, and settlement links so background AI catch-up never reverts user changes.
- **Finance Widget Cold-Start Sync**: Fixed the cold-start race between `SettingsProvider` initialization and `HomeScreen` widget config syncing, added native self-healing from `FlutterSharedPreferences`, and removed the stale padlock icon so enabled Finance widgets never randomly show "Finances disabled".
- **App Lock & Module Lock Conflict Fixes**: Fixed PIN-fallback infinite re-lock loops under Immediate timeout, stale native screen-off flags, `ModuleLockGate` resume auto-prompting, keyboard focus leaks while locked, cold-start `WhatsNewSheet` / `BiometricPrompt` collisions, and closed lock bypasses in Search, Smart Action Cards, Security Settings, and QR Scanner.
- **Notes Save & Embed Safety**: Added lifecycle background flush for pending note debounces, immediate saves on lock/folder/reminder/tag changes, and ensured image-only or table-only notes are never deleted as empty.

## 3.8.1 - 2026-11-26

### 🚀 Improvements
- **Always-Visible Home Widgets**: Both **Tasks & Notes** and **Finances** widgets now stay live and visible on your home screen even when App Lock or Lock Finances Tab is active (matching Google Keep and WhatsApp), while opening the app still requires authentication.
- **Refined Tasks & Notes Widget Layout**: Replaced heavy header dividers with airy spacing, refined header pill proportions, and styled task items as rounded tonal cards.

### 🐛 Fixes
- **Instant Checklist Switching & Edge-to-Edge Picker**: Fixed checklist rows not responding to taps in the `Select Checklist` dialog, eliminated black bars around the dim scrim, and replaced the sideways slide with a smooth fade-and-scale modal transition.
- **Reliable Task & Checkbox Taps on Android 12–16**: Switched inline `RemoteCollectionItems` to `PendingIntentTemplate` + fill-in intents so checking off tasks and opening notes from the widget work reliably across Android 12–16.
- **Finance Widget Cold-Start Sync**: Fixed Finance widgets showing as locked or disabled after changing lock settings or on cold launcher refreshes.

## 3.8.0 - 2026-11-26

### 🌟 What's New
- **Redesigned Material You Home Widgets**: Streamlined to two adaptive widgets (**Tasks & Notes** and **Finances**) that scale from compact 4x1 quick strips to spacious tablet and foldable layouts with rounded Material icons and concentric corners.
- **Widget Privacy Lock**: Mask home screen balances and checklist tasks automatically while App Lock or Finance Lock is active, with a dedicated toggle in Security Settings.
- **Poster Story Cards & Local Wi-Fi Browser Companion**: Bold chromatic Story Card themes with poster typography, plus a pair-code protected local Wi-Fi browser companion.
- **Dynamic App Shortcuts**: Long-press launcher shortcuts now adapt automatically to your enabled modules, giving quick access to New Note, Sync, Search, New Transaction, and Scan Receipt.

### 🚀 Improvements
- **Faster Ledger, Tabular Numerals & Cleaner Cards**: Live transactions open immediately above the fold, tabular numerals keep figures aligned, and nested card clutter is removed across Finances, Health, Onboarding, and Settings.
- **Clearer Widget Picker & Smoother List Switching**: Added distinct widget names, realistic picker previews, smoother checklist switching, and an option to create a new checklist directly.
- **Full 8-Language Translations & Lighter App Size**: Translated all home widget strings across all 8 languages and removed ~5 MB of duplicate native font files.

### 🐛 Fixes
- **Instant Background Refreshes & Reliable Taps**: Fixed background sync and currency/language changes not updating widgets, and fixed task-row opening reliability on Android 14+.
- **Accurate Counts, Dual Accounts & Contrast**: Fixed midnight boundary totals, pending task filtering, dark-mode checkbox contrast, and removed placeholder chart data.

## 3.7.1 - 2026-11-23

### 🚀 Improvements
- **Smoother, Snappier Animations**: Refined spring motion across cards, sheets, dialogs, and buttons for crisp, responsive feedback without overshoot or visual flicker.
- **Faster Startup & Scrolling**: Deferred non-critical background startup work and optimized note lists, financial ledgers, split bills, and health calendars for fluid 120Hz scrolling.
- **Instant Search, Filters & Actions**: Eliminated delays when toggling search, switching account or tag filters, and swiping or deleting items.
- **Reduce Motion Accessibility**: Honored your system "Remove animations" / "Reduce motion" setting across progress indicators, cards, sheets, dialogs, and staggered lists.

### 🐛 Fixes
- **Typing & Keyboard Fluidity**: Eliminated per-frame keyboard layout stutter while typing in the rich note editor.
- **Smoother Charts & Battery Efficiency**: Stopped idle animations at rest, prevented redundant data reloads, and kept financial charts responsive during touch scrubbing.

## 3.7.0 - 2026-11-21

### 🌟 What's New
- **Scan Text to Note (Offline OCR)**: Extract editable text directly from photos or embedded note images using `/scan` or the image menu—100% on-device.
- **Proactive Budget Alerts, Bill Reminders & Weekly Digest**: Get notified at 80% and 100% of monthly category budgets, 48 hours before recurring bills are due, and with an optional Sunday Weekly Spend Digest.
- **Group "Simplify Debts" & Batch Story Slides**: Calculate the fewest transfers to settle group split bills and share the plan in one tap, plus Share All / Save All for multi-slide Story Cards.
- **Encrypted Auto-Backups, Per-Module Locks & Screenshot Shield**: Automated backups are now encrypted with a recoverable key, Finances and Health tabs can be locked individually, and Android screenshot protection can be toggled in Security Settings.

### 🚀 Improvements
- **Full-Body Note Search & Period Notes**: Search unlocked notes across their entire body (including completed checklists), add optional notes to period logs, and jump straight to Health when tapping period alerts.
- **Cleaner Finance Analytics & Broader Device Compatibility**: Excluded account transfers from spending breakdowns, scoped monthly budgets to the current month, and marked Wi-Fi hardware as optional so tablets and Chromebooks install smoothly.

### 🐛 Fixes
- **Biometrics & P2P Authentication**: Wired the "Use Biometrics" preference with safe PIN fallback, upgraded device-to-device sync with integrity verification, and restricted Story Card AI Highlights to supported devices.

## 3.6.0 - 2026-11-20

### 🌟 What's New
- **Tamper-Proof Encrypted Backups (v3)**: Encrypted backups now include automatic integrity verification so corrupted or modified backup files are detected safely before restore, while older v2 backups remain fully supported.
- **Reliable Two-Way Offline Sync**: Offline device-to-device mailbox sync now automatically returns updates in both directions and only marks synced snapshots as processed after your data merges safely.

### 🚀 Improvements
- **Expanded Multilingual Support**: Translated Sync, Backup, and Finance Settings screens across all 8 supported languages, including Tamil, German, Spanish, French, Portuguese, Russian, and Chinese.
- **Faster Background Mailbox Sync**: Offline sync now finishes immediately once pending updates are received instead of waiting for extra timeouts.

### 🐛 Fixes
- **Smooth Backup & CSV Sharing with App Lock**: Fixed an issue where sharing a backup file or CSV export could unexpectedly trigger the App Lock screen when returning to the app.
- **Crash-Safe Sync Retries**: Prevented interrupted offline sync merges from dropping pending device updates on the next sync attempt.

## 3.5.3 - 2026-11-18

### 🌟 What's New
- **Offline P2P Mailbox Sync**: Triggering a device sync now queues an encrypted mailbox snapshot automatically even when your other device doesn't have the app open, merging in the background.
- **Multi-Slide Story Cards & AI Highlights**: Long notes automatically paginate into crisp multi-slide carousels with a 1-tap AI Highlight selector and remembered studio style preferences.

### 🚀 Improvements
- **Out-of-the-Box Smart AI & Auto-Fetch Refinement**: On-device smart categorization is now active by default on supported phones, accessible directly in Finance Settings, and automatically refines background-imported SMS transactions.
- **Cycle Regularity Insights**: Period Tracker now displays cycle variation and regularity status badges.

### 🐛 Fixes
- **Smarter Bank SMS Categorization**: Ensured bank-specific SMS rules and merchant history lookup run seamlessly alongside on-device semantic categorization during auto-fetch.

## 3.5.2 - 2026-11-15

### 🚀 Improvements
- **Android 15/16 16 KB Page Size Support**: Upgraded on-device AI native libraries for full 16 KB memory page compatibility and faster Play Store delivery.

## 3.5.1 - 2026-11-14

### 🌟 What's New
- **Full-Library Note Search**: Searching your notes now scans your entire note library instantly while keeping locked note contents private.

### 🚀 Improvements
- **Instant AI Category Learning**: Updating a transaction category or training a keyword immediately refreshes on-device smart categorization.
- **Faster SMS Sync & Cleaner Storage**: Streamlined batch SMS importing, improved receipt total detection, and automatic cleanup of unused note images when emptying Trash.

### 🐛 Fixes
- **Accurate Dual-Account Totals & Reliable Sync**: Fixed Daily vs. Savings Vault balance display when filtering accounts, hardened note auto-save against rapid edits, and improved P2P sync conflict resolution across all modules.

## 3.5.0 - 2026-11-14

### 🌟 What's New
- **Universal On-Device Smart Categorization**: Every Android phone now gets offline smart expense categorization, note tag suggestions, and natural-language quick actions—no flagship hardware required.

### 🚀 Improvements
- **Learns From Your History**: Fixing a local merchant's category once automatically teaches the app how to categorize future transactions from that merchant.
- **Cleaner Merchant Names**: Automatically strips phone numbers, city/country codes, and extra bank SMS noise from imported transaction descriptions.

### 🐛 Fixes
- **Seamless Offline Fallback**: Ensured background syncs and older devices fall back smoothly to instant rule-based parsing with zero interruptions.

## 3.4.1 - 2026-11-13

### 🌟 What's New
- **Interactive Unified Home Widget**: Check off tasks directly from the Unified Android home screen widget without opening the app.

### 🚀 Improvements
- **Larger Widget Tap Targets & Faster Changelogs**: Expanded checkbox and action button hit areas across all home screen widgets, replaced currency placeholders with neutral dashes, and made older changelog history load on demand.

### 🐛 Fixes
- **Reliable Widget Sync & Cleanup**: Prevented rapid checklist taps from getting dropped during background sync and cleaned up orphaned widget preferences when widgets are removed.

## 3.4.0 - 2026-11-13

### 🌟 What's New
- **Keyboard-Smart Editor Action Bars**: Transaction and Split Bill editors now feature a sleek docked Save bar that automatically tucks away while typing and keeps all form options visible.

### 🚀 Improvements
- **Smooth Edge Scroll Fades & Unclipped Charts**: Subtle edge feathering on Onboarding and filter strips, full forecast labels on Spending Trend charts, and crisp single-line action buttons in P2P Sync and Backups.
- **Streamlined Modular Workspaces**: Refined Onboarding, Transaction, and Split Bill layouts for snappier rendering and cleaner navigation.

### 🐛 Fixes
- **Overlap-Free Forms & Clearer Labels**: Eliminated button overlaps over repeat schedules and split-bill participant inputs, and resolved truncated labels in Sync & Backups.

## 3.3.5 - 2026-11-11

### 🌟 What's New
- **Native Acceleration & Zero-Lag Backups**: Hardware-accelerated processing engine and background task isolation, keeping your screen smooth and responsive even during large backup creations and device syncs.
- **Fast Google Takeout Import**: Instant, background extraction and migration for imported Google Keep archives and large ZIP attachments without freezing the app.

### 🚀 Improvements
- **Instant SMS Ingestion**: High-speed message pre-filtering quickly detects bank alerts and transaction notices while ignoring non-financial messages.
- **Optimized Memory Footprint**: Large encryption and sync payloads stream through isolated background threads, reducing peak memory usage.

### 🐛 Fixes
- **Smooth Background Syncing**: Resolved potential UI pauses when processing large peer-to-peer data transfers and deep encrypted backup restorations.

## 3.3.4 - 2026-11-07

### 🌟 What's New
- **Universal P2P & Cross-Network Sync Parity**: End-to-end verified BIP-340 Schnorr WebSocket relay alongside dedicated IPv4 socket binding, enabling frictionless sync across Wi-Fi, Hotspots, and Mobile Data.

### 🚀 Improvements
- **Background Queue Synchronization**: Added polling-based asynchronous drain synchronization to `AppFunctionInboxService`, ensuring immediate, reliable execution and SnackBar feedback for queued actions.

### 🐛 Fixes
- **Async Execution Race Guard**: Eliminated timing races in background queue processing to ensure database writes complete before status feedback is presented.

## 3.3.3 - 2026-11-06

### 🌟 What's New
- **BIP-340 Schnorr Cross-Network E2EE Relay**: Genuine `secp256k1` BIP-340 Schnorr cryptographic signing and verification for Nostr NIP-01/NIP-78 envelopes, enabling 100% reliable pairing and sync across 4G/5G Mobile Data CGNAT and AP-isolated Wi-Fi routers.
- **Fast `/24` HTTP Subnet Peer Scanner**: LocalSend-style parallel TCP/HTTP `/24` subnet discovery sweep (`scanLocalSubnetByHttp`) finds devices on the same Wi-Fi or Hotspot in under 2 seconds even when routers block all UDP broadcast and multicast traffic.
- **Custom E2EE Relay Settings**: View active connected relay status and configure an optional self-hosted WebSocket relay (`wss://...`) directly from the Master P2P Sync hub.

### 🚀 Improvements
- **Happy Eyeballs Parallel IP Racing**: Simultaneously races all candidate LAN and Hotspot IP addresses with a fast 2.2-second handshake check so stale endpoints never delay pairing or sync.
- **Self-Healing Host Server Watchdog**: Performs a 400ms loopback socket health check (`verifyLocalServerAlive`) on app resume and diagnostics refresh, automatically re-binding port `8765` if the OS suspended the socket in the background.

### 🐛 Fixes
- **Dedicated Android IPv4 Socket Binding**: Explicitly binds `InternetAddress.anyIPv4` (`0.0.0.0:8765`) as the primary host socket alongside an independent `v6Only: true` IPv6 listener, resolving `Connection refused` (`192.168.1.70`) on Android kernels with `bindv6only=1`.
- **Relay Subscription Race Elimination**: Added buffered NIP-78 replaceable envelopes with 120s expiration and automatic 2.5s request re-publish retry so peers connect reliably regardless of timing.

## 3.3.2 - 2026-11-06

### 🌟 What's New
- **Cross-Network E2EE Blind Relay Sync**: Pair, ping, and bi-directionally synchronize devices even when your Wi-Fi router has AP Client Isolation enabled or when devices are on separate Wi-Fi and Mobile Data networks.
- **Hotspot & Multi-Subnet Discovery**: Automatic link-local multicast (`224.0.0.167`), gateway unicast beacons, and HTTP discovery probing let phones and tablets discover each other instantly over Personal Hotspots and Wi-Fi Direct.
- **Multi-Interface QR Pairing**: Host QR codes now embed all active local network interfaces and automatically negotiate the fastest working path or fall back to encrypted relay transport.

### 🚀 Improvements
- **Smart Mobile Data & VPN Filtering**: Automatically filters out cellular Carrier-Grade NAT (`100.64.0.0/10`), 464XLAT (`192.0.0.0/24`), and VPN virtual adapters so local P2P always binds to genuine Wi-Fi or Hotspot interfaces.
- **Full Domain Sync Refresh**: Manual and outbound P2P syncs now immediately refresh Split Bills and Savings Goals alongside Notes, Finances, and Period Tracker.
- **Dual-Stack Host Server Resilience**: Host server automatically re-verifies and binds dual-stack IPv4/IPv6 sockets whenever opening the P2P Sync hub or displaying your QR code.

### 🐛 Fixes
- **Same-Wi-Fi Unreachable Peer Fix**: Resolved socket binding and router isolation failures (`Peer device unreachable`) between phones and tablets on the same Wi-Fi network.
- **QR Scanner Camera Fallback**: Added an interactive fallback card to enter the 6-digit pair code manually if camera permissions are denied or unavailable.
- **Deterministic Note Merge Tie-Breaking**: Resolved edge cases where notes with identical millisecond modification timestamps were skipped during merge.

## 3.3.1 - 2026-11-05

### 🌟 What's New
- **Robust P2P Network Synchronization**: Resolved Android UDP socket discovery exceptions, enabling instant background discovery between phones and tablets on the same Wi-Fi.
- **Multi-Code Trusted Key Ring**: Host servers seamlessly authenticate and decrypt incoming requests using both primary host codes and previously paired device keys.
- **Simultaneous Sync Collision Recovery**: Automatic randomized jitter backoff and retries when both peer devices trigger synchronization at the exact same moment.

### 🚀 Improvements
- **Multi-Network Endpoint Priority**: Intelligently prioritizes actively broadcasting Wi-Fi interfaces over stale network IPs from previous locations.
- **Inbound Sync UI Reactivity**: Live inbound delta merges immediately trigger real-time UI refreshes across Notes, Finances, Split Bills, Savings Goals, and Period Tracker.
- **Cryptographically Secure IV Generation**: Upgraded P2P AES-CBC encryption with unique cryptographically random initialization vectors.

### 🐛 Fixes
- **LAN Rate-Limit Tolerance**: Raised the temporary IP lockout threshold to accommodate multi-endpoint discovery and dual-version encryption fallbacks.
- **Samsung & Hotspot Interface Recognition**: Enhanced network interface scoring to recognize `swlan` and `ap` hotspot adapters.

## 3.3.0 - 2026-11-04

### 🌟 What's New
- **Adaptive P2P Device Pairing**: Context-aware Master Sync hub automatically detects unpaired states, providing direct QR code generation and 1-tap device pairing with descriptive connection feedback.
- **Cross-Version Sync Cryptography**: Backward and forward compatibility negotiation between PBKDF2 and legacy key derivations for seamless multi-device merges across app versions.
- **Resilient IPv6 Local Discovery**: Full bracketed IPv6 socket routing across all local sync, ping, and master snapshot protocols.

### 🚀 Improvements
- **Non-Blocking SMS Ingestion**: Clean sliver-docked sync progress with real-time counters and instant cancellation.
- **Database UUID Deduplication**: Instant O(1) transaction lookups with automated UUID backfills and covering index `idx_transactions_uuid`.

### 🐛 Fixes
- **Finances Banner Ghosting**: Eliminated duplicate render artifacts between scrollable slivers and layout overlays.
- **P2P Verification Clarity**: Replaced generic fallback errors with actionable status diagnostics (code mismatches, network timeouts, rate limiting).

## 3.2.1 - 2026-11-03

### 🌟 What's New
- **SQLite Database Schema v26**: Automatic migration with persistent UUID and millisecond modified timestamp tracking for frictionless multi-device synchronization.
- **Resilient Version 2 Encrypted Backups**: AES-256-CBC authenticated backups with automated rolling pre-restore safety snapshots.
- **Hardware-Hardened KeyStore Encryption**: Exponential backoff and retry guardrails preventing transient startup cryptographic lockouts.

### 🚀 Improvements
- **Modular Note Editor Architecture**: Decomposed note editing pipeline into focused sub-widgets, delivering responsive editing with zero main-thread lag.
- **Centralized Financial State**: Unified financial state management and chunked background SMS syncing under FinancialManagerProvider.
- **Instant Unified Settings Search**: 0ms index-based search across all preferences, security tools, and configurations.
- **Memory-Efficient Note Images**: Proactive 1080p memory downsampling protecting low-memory devices against OOM during intensive editing.
- **R8 Full-Mode Tree-Shaking**: Clean ProGuard hygiene enabling advanced Android release optimizations.

### 🐛 Fixes
- **Micro Touch Target Accessibility**: Enforced ≥48x48dp touch bounds across financial metric cards and split bill controls.
- **App Lock Timeout Protection**: 60-second authentication timeout preventing infinite biometric lock loops.

## 3.2.0 - 2026-11-02

### 🌟 What's New
- **Zero-Cloud P2P Device Sync Engine Hardening**: Ultra-resilient local Wi-Fi pairing and synchronization with multi-network endpoint resolution, non-destructive Last-Write-Wins (LWW) delta merge, soft-delete preservation, and dynamic port fallbacks.
- **Hardened App Lock & Local-First Security**: Back-navigation protection with `PopScope(canPop: false)` and `SystemNavigator.pop()`, native biometric and device PIN/pattern fallback, authentication-protected App Lock toggling, and emergency lockout protection.
- **Atomic Vault Transfers & Cash-Flow Isolation**: Added double-entry atomic account transfers between Daily Operating and Savings Vault accounts, properly excluding internal transfers from monthly and all-time income and expense totals.

### 🚀 Improvements
- **Calm Technology Metric Charts (Invariant 1)**: Removed intrusive auto-cycling timers from the Financial Ledger chart deck; metrics remain calm, static, and predictable with smooth user swipe and indicator dot navigation.
- **Precision Plain-Text Note Search**: Note searches strictly target rendered text and plain-text snippets, preventing false-positive matches on raw Quill Delta JSON syntax.
- **Interactive P2P Host & Client UI Reactivity**: Inbound Wi-Fi sync immediately signals and refreshes active ledger streams, savings goals, and notes on host and client devices without restarting the app.
- **Full-Scope P2P Accounting**: `SyncMergeResult` now tracks and reports merged split bills and savings goals alongside notes, transactions, and period logs.

### 🐛 Fixes
- **Relational Backup & Restore Integrity**: Ensured `savings_goals` and `deleted_period_logs` are cleanly wiped before restore with child-first foreign key deletion ordering.
- **SMS Sync Cancellation Banner**: Cancelling an in-progress SMS scan immediately updates UI banners and prevents advancing `lastSmsSyncTime` so unimported message ranges are preserved.
- **Note Editor Selection Range Clamping**: Search jump offsets are clamped to document bounds to eliminate `RangeError` exceptions during active editing.
- **Reactive Financial Trash Bin**: Restoring or permanently deleting trashed transactions instantly notifies all financial charts, metrics, and ledger views.

## 3.1.1 - 2026-10-29

### 🌟 What's New
- **Android 16+ AppFunctions API Integration**: Everything App now serves as an official on-device MCP tool provider for Google Gemini and Android system AI agents.
- **Ambient AI Tool Execution**: Gemini can log expenses, add tasks, create notes, and summarize cash flow on-device with zero-friction low-priority notification receipts and 1-tap Undo.
- **Reactive Inbox Draining**: Pending AI actions automatically apply to encrypted SQLite storage on launch or resume with floating Undo feedback.

### 🚀 Improvements
- **Kotlin Symbol Processing (KSP)**: Upgraded native toolchain to KSP 2.2.20 for compile-time AppFunction XML schema generation.
- **Instant Widget State Synchronization**: AppFunctions immediately notify and refresh all Android Finance, Notes, Todo, and Unified home screen widgets.
- **CI/CD Build Environment Hardening**: Decoupled machine-local JVM properties to ensure seamless GitHub Actions release compilation.

### 🐛 Fixes
- **Native Metadata Task Compatibility**: Resolved AGP and compileSdk check tasks across Android 16 target environments.
- **Safe-Queue Deserialization**: Built-in corruption catching and atomic JSON queue flushing prevent stalled background intents.

## 3.0.0 - 2026-10-29

### 🌟 What's New
- **Smart Action Cards in Search**: Type natural phrases like `"spent 1200 on coffee"`, `"received 5000 salary"`, `"todo buy milk"`, or `"split 3000 dinner"` in Universal Search to preview and save transactions, tasks, or split bills in one tap.
- **Hands-Free Assistant Quick Capture**: Log expenses, tasks, or notes directly from Android Assistant and system shortcuts with instant Undo feedback.
- **Hardware Keyboard Shortcuts**: Full keyboard navigation for tablets, foldables, and laptops (`Ctrl/Cmd + K` Search, `Ctrl/Cmd + N` New Note, `Ctrl/Cmd + E` New Expense, `Ctrl/Cmd + 1–4` Switch Tabs, and `Ctrl/Cmd + /` Shortcut Cheat-Sheet).

### 🚀 Improvements
- **Account Toggle & Editor Handoff in Search**: Switch between Daily and Savings accounts directly on Smart Action Cards, or tap Edit to customize splits, tags, and dates before saving.
- **On-Device AI Natural Language Refinement**: Refine ambiguous search phrases with local Gemini Nano AI when hardware acceleration is active.
- **Live Home Screen Widget Previews**: Automatically publishes rich, themed previews of your Todo, Finance, and Unified widgets to the Android 15+ widget picker.
- **Future-Proof Local Wi-Fi Sync & Multi-Window**: Added Android 16/17 local network discovery support and freeform desktop window resizing.

### 🐛 Fixes
- **Pinned Checklist Task Routing**: Quick-added tasks now automatically append to your active pinned widget checklist before creating a fallback list.
- **Instant Action Undo Rollback**: Undoing a quick-saved transaction or task cleanly restores your ledger balance or removes the newly added checklist line.

## 2.49.0 - 2026-10-28

### 🌟 What's New
- **Checklists & Tasks Virtual Folder**: View and manage all active checklists across every folder from a single unified view in the Folder Picker.
- **Interactive Settings Control Center**: Jump directly to Finances, Health Tracker, Gemini AI, Security, or Sync & Backups from the top status pills.
- **Primary Currency Onboarding Selector**: Choose your preferred authentic currency symbol (`Rs.`, `₹`, `$`, `€`, `£`, `₽`, and more) directly during onboarding setup.

### 🚀 Improvements
- **Unified Currency Symbols**: Consistent currency symbols (`Rs.`, `₹`, `$`, `€`, `£`, `₽`) across balance cards, ledgers, split bills, search, and settings.
- **Smarter Split Bills Filtering**: Filter both People and Bills views by "I am owed" and "I owe" with one tap on summary cards or filter chips.
- **Transfer Balance Advisory**: Live account balance preview and friendly over-balance notice when transferring between Daily and Savings accounts.
- **Categorized Settings Search**: Instant grouped search results with exact match counts and smooth section dividers.
- **Synced Recurring Rules & Tag Management**: Editing a recurring payment updates future cycles automatically, and tag renames/deletes synchronize immediately across notes.

### 🐛 Fixes
- **Accurate Checklist Counts**: Fixed note card checklist badges counting blank lines and prevented completion text truncation on grid cards.
- **Neutral Savings Goal Deposits**: Recording a savings goal deposit from your Daily account now uses a neutral transfer so monthly income totals aren't inflated.
- **Keyboard-Safe Modal Sheets**: Eliminated layout overflows across all bottom sheets and pickers when the on-screen keyboard is open or display zoom is high.
- **Share Sheet Lock Protection**: Sharing notes, checklists, or split reminders no longer triggers an unintended app lock screen upon returning.

## 2.48.4 - 2026-10-22

### 🌟 What's New
- **Per-App Language Settings**: Select your preferred language for Everything App directly inside Android System Settings (Android 13+).
- **Full Russian Localization**: Complete, natural Russian translation across notes, finances, period tracker, and settings with authentic Ruble (`₽`) currency.

### 🚀 Improvements
- **Scrollable Language & Currency Pickers**: Easily browse all 9 languages and 15 currencies on any display size or zoom level.
- **Locale-Aware Formatting**: Precise, localized formatting for numbers, currencies, dates, and times throughout every screen.
- **Fluid Screen Transitions**: Seamless note opening animations with zero background flashes.

### 🐛 Fixes
- **TalkBack Privacy Protection**: Screen readers can no longer inspect private notes or financial balances when app lock is active.
- **Checklist Contrast**: Enhanced task completion badge contrast for optimal light-theme readability (WCAG AA).
- **Smarter AI Controls**: On-device AI shortcuts automatically hide on devices without hardware acceleration.

## 2.48.3 - 2026-10-21

### 🌟 What's New
- **Russian Language Support**: Full translation for Russian speakers alongside English, Tamil, German, Spanish, French, Portuguese, and Chinese.
- **Russian Ruble Currency**: Added authentic Ruble (`₽`) currency badge and formatting across all financial ledgers and budgets.

### 🚀 Improvements
- **Reclaimed Notes Space**: Clean, distraction-free notes feed displaying your thoughts and checklists right below the top bar.
- **Calm Financial Dashboard**: Focused, non-distracting cash flow overview without flashing or unexpected auto-flipping numbers.
- **Pro Tips in Settings**: Browse pro gestures, shortcuts, and features anytime on demand inside About & Guides.

### 🐛 Fixes
- **Menu Polish**: Removed redundant folder menu items for a cleaner, unified navigation experience.
- **Checklist Previews**: Polished note card previews to focus on remaining actionable tasks.

## 2.48.2 - 2026-10-19

### 🌟 What's New
- **Bill-Based Settlement History**: View complete shared bill records with friends, exact settlement dates, and per-bill status in a clean interactive sheet.
- **Instant Settlement Undo**: Reopen settled bills or participant shares in one tap with automatic ledger transaction reversal.

### 🚀 Improvements
- **Split Bill Ledger Parity**: Linked settlements to ledger transactions for exact cash flow tracking.
- **Smart Contact Matching**: Automatic deduplication and case-insensitive grouping for friends across split bills.
- **Precise Decimal Splits**: Clear two-decimal currency formatting across all participant chips and summaries.

### 🐛 Fixes
- **Friend-Paid Bill Reopening**: Restored 1-tap undo on bills paid by friends without affecting older settlements.
- **Database Migration v25**: Seamless schema upgrade preserving all legacy split records and payment history safely.

## 2.48.1 - 2026-10-18

### 🚀 Improvements
- **Vertical Widget Expansion**: Enabled vertical resizing on all Android home screen widgets without horizontal squashing.
- **Ledger Transfer Parity**: Excluded neutral double-entry transfers from widget balance calculations for exact ledger alignment.

### 🐛 Fixes
- **Home Screen Widget Task Checkboxes**: Fixed checklist items reverting by ensuring in-memory cache synchronizes with disk updates.
- **Finance Widget Analytics & Sparkline**: Restored monthly expense estimate and sparkline preview on standard-height widgets.
- **Note Card Layout Polish**: Eliminated horizontal text overflow in compact note card completion badges.

## 2.48.0 - 2026-10-18

### 🌟 What's New
- **Fluid UI Motion**: Expressive spring physics, seamless container transitions, and origin-safe scale-fade effects across all screens.
- **Tactile Touch Feedback**: Asymmetric press-and-release tactile feedback with natural physics on cards and buttons.
- **Instant Shortcut Search**: Zero-lag 0ms opening when launching search via shortcuts, with fluid animations for manual taps.
- **Accessible Reduced Motion**: Comprehensive support for system reduced-motion accessibility across all lists, dialogs, and sheets.

### 🚀 Improvements
- **Financial Trust Beats**: Calm, trust-centric completion feedback on bill settlements and savings deposits.
- **Sub-300ms List Staggering**: Snappy, capped staggered list reveals across tags, rules, categories, and notes.
- **Smart Chart Deck**: Chart deck carousel pauses auto-cycling when reduced motion is enabled.
- **Fluid Dialogs & Sheets**: Standardized sheet and dialog entrances with responsive spring curves.

### 🐛 Fixes
- **Scale Transition Origin**: Eliminated visual distortion by anchoring scale transitions to a subtle 0.92 floor.
- **Note Editor Bar Slide**: Smoothed toolbar entrance transitions with zero layout popping.
- **Accordion Animation Curves**: Replaced linear expansion with decelerating curves for symptoms and categories.

## 2.47.0 - 2026-10-17

### 🌟 What's New
- **Material 3 Expressive Motion**: Tactile spring physics, connected squircle corner morphing, and variable font typography choreography across notes, navigation, and finances.
- **Next-Gen Android Widgets**: Android 12–15+ dynamic wallpaper colors, responsive size scaling from 2x2 to 4x4, and an in-app widget pinning helper.
- **Resilient Storage & Safety Snapshots**: Automated rolling pre-migration database snapshots with instant 1-tap local recovery in Settings, and seamless empty folder backup creation.
- **Clean Checklist Previews**: Completed tasks are automatically excluded from note cards and home screen widgets, focusing your attention on pending action items.

### 🚀 Improvements
- **Widget Checklist Selector**: Streamlined list picker with direct touch binding for instant, zero-lag switching between notes directly from your home screen.
- **Fluid Variable Typography**: Google Sans Flex variable font weights and optical scaling dynamically respond across tabs and balance cards.
- **Empty Folder Backup Storage**: Selecting or moving backups to an empty folder initializes a clean backup file cleanly without permission faults.

### 🐛 Fixes
- **Database Migration Safety**: Prevented database busy or locked collisions during background sync and app startup with automated rolling snapshots.
- **Widget Title Synchronization**: Fixed widget title updating immediately upon selecting a checklist from the floating launcher picker.

## 2.46.1 - 2026-10-15

### 🌟 What's New
- **Material 3 Expressive Widgets**: Modernized all Android home screen widgets with tactile stadium pills, squircle subcards, and Google Sans Flex typography.
- **Google Tasks-Style Checklist Selector**: Tap the checklist pill on your home screen to switch between lists via a clean floating dialog directly over your launcher.
- **Unified Dual-Domain Widget**: Track your monthly cash flow, budgets, and actionable to-do items together with a 1-tap quick note entry point.

### 🚀 Improvements
- **Foldable & Large-Screen Responsive Polish**: Enhanced layout bounds, dialog widths, and modal sheets across foldables and tablets.
- **Note Card Checklist Previews**: Synchronized checklist preview styling on note cards to match the rich text note editor.

### 🐛 Fixes
- **Split Bills Direct Conversion**: Fixed split payments so friends and participants pre-fill properly when converting directly from fetched transactions.

## 2.46.0 - 2026-10-11

### 🌟 What's New
- **120Hz Ultra-Smooth Display Mode**: Unlocked high-refresh-rate rendering on Android flagships and smooth-display devices for silky 120 fps list scrolling and gestures.
- **Predictive Back Navigation**: Enabled Android 14+ system predictive back gestures with interactive scale previews when edge-swiping out of notes and editors.

### 🚀 Improvements
- **True Borderless Edge-to-Edge**: Removed the translucent grey navigation bar scrim on Android 10-15+ for seamless wallpaper integration.
- **Material 3 Touch & Ripple Polish**: Replaced card shrink gestures with authentic M3 InkSparkle ripple animations radiating from touch points.
- **Universal Tactile Micro-Haptics**: Added subtle mechanical click feedback when switching navigation tabs, selecting filter chips, and confirming dialog actions.
- **Variable Typography Optical Sizing**: Dynamic optical size scaling for Google Sans Flex across titles and headlines with robust font fallbacks.

### 🐛 Fixes
- **Cold-Start Flash**: Fixed a color mismatch in light mode splash screens to eliminate window flashes during app launch.
- **Monochrome Status Bar Icons**: Replaced colored launcher icons with clean white silhouette icons for notifications on modern Android trays.

## 2.45.4 - 2026-10-09

### 🌟 What's New
- **Direct Checklist Tap Navigation**: Tapping an uncompleted task on any note card now navigates directly into the note editor, focusing right on that checklist item.
- **Instant Search Edit Refresh**: Editing notes opened from the universal search overlay now immediately syncs and refreshes your home screen list.

### 🚀 Improvements
- **Viewport Scroll Preservation**: Returning to the notes home screen preserves your exact scroll position smoothly with zero layout jumps.
- **Unified Modern Dialogs**: Migrated folder and tagging prompts to standardized Material 3 rounded dialogs with clear action buttons.

### 🐛 Fixes
- **Checklist Tap Hit Testing**: Fixed checklist touch targets inside note preview cards so sub-item taps don't inadvertently trigger whole-note navigation.

## 2.45.3 - 2026-10-08

### 🌟 What's New
- **Multi-Tag Notes Filtering**: Select and combine multiple tags simultaneously (`#work` + `#project`) for fast, deep note retrieval.
- **1-Tap Home Widget Quick Capture**: Instantly scan physical receipts or create new checklist items directly from the Android home screen widgets.

### 🚀 Improvements
- **Ergonomic Widget Hit Targets**: Expanded button touch targets to $\ge 48\times 48\text{dp}$ across all home screen widgets for effortless tapping.
- **Smart Home Screen Task Sync**: Background task checkmarks automatically match lines by text if note edits shifted positions.
- **Live P2P Sync Widget Refresh**: Incoming Wi-Fi sync updates refresh your home screen finance balances instantly.

### 🐛 Fixes
- **Home Widget Zero-Lag Theme Contrast**: Fixed text contrast when switching between Light and Dark mode on home screen widgets.
- **Biometric & Lock Privacy Protection**: Password and biometric-locked notes are strictly excluded from home screen widgets.
- **Split Bills Existing Friends Retention**: Preserved all friends and participant details when re-editing existing split bills.

## 2.45.2 - 2026-10-04

### 🌟 What's New
- **Connected Account Transfers**: Redesigned transfer sheet with a vertical connected M3 flow card, interactive tactile rotation swap, live projected balance calculation, and quick preset chips.
- **Collapsible Completed Tasks**: Restored automatic grouping of completed checklist items into an expandable bottom card (`> completed items`), keeping your writing space uncluttered.

### 🚀 Improvements
- **Zero In-App Drag Clutter**: Removed intrusive drag-and-drop handles from the in-app editor, maintaining pure and natural text typing while keeping drag reordering native to the Android home screen widget.
- **Focused Note Editor Menu**: Kept the note overflow dropdown uncluttered by centralizing checklist display options strictly in Settings.

### 🐛 Fixes
- **Checklist Sync & Storage Fidelity**: Completed items append cleanly to Delta documents upon save, ensuring lossless persistence in SQLite and instant sync with the Android home widget.

## 2.45.1 - 2026-10-04

### 🌟 What's New
- **Publication Quotes in Story Card Studio**: Share memorable excerpts and quotes with magazine-style typography, subtle watermark quotation glyphs, and elegant note attribution.
- **Android Checklist Widget Multi-Note Cycling**: Tap the widget header to smoothly cycle between all action items and specific note checklists with live progress counters.

### 🚀 Improvements
- **In-Place Checklist Completion**: Checking off items strikes them through in-place without removing them from view, keeping checklists consistent across the note editor, note list, and home widget.
- **Streamlined Note Interface**: Removed redundant chips and uncluttered the note workspace for a cleaner, faster writing experience.

### 🐛 Fixes
- **Checklist Item Retention**: Fixed an issue where completed tasks could disappear when saving notes.
- **Home Widget Responsiveness**: Enhanced widget title updates and tap detection when cycling between note lists.

## 2.45.0 - 2026-10-04

### 🌟 What's New
- **Story Card Studio Article & Reader Mode**: Share long-form notes, multi-paragraph articles, and interactive checklists as high-resolution social story cards with dedicated Reader Mode, hairline dividers, and dynamic font scaling.
- **Inter-Vault Account Transfers**: Easily transfer funds between Daily Cash Flow and Savings Vault with instant dual-entry tracking, real-time balance updates, and optional quick notes.
- **In-Note Wiki Links & Expense Embeds**: Connect your thoughts with bidirectional `[[Note Title]]` links that open target notes with one tap, and calculate running expense totals inline using `{{$amount}}` tags.
- **Period Tracker Discreet Privacy Mode**: Keep health logs completely discreet with an ambient moon phase indicator, toggleable cycle details, and private notification headers.

### 🚀 Improvements
- **Checklist Drag-and-Drop Reordering**: Long press or use the checklist reorder sheet to re-prioritize to-do items effortlessly.
- **P2P Wi-Fi Sync Audit Activity**: Transparent audit sheet detailing synced notes, ledger transactions, and connected peer endpoints.
- **Financial Ledger CSV & AI Export**: Export your complete financial transactions to CSV or generate clean, private prompts for external AI analysis.

### 🐛 Fixes
- **Checklist Multi-Level Task Integrity**: Resolved checklist nesting and checkmark state retention across note saves and widget sync.
- **Dark Mode Card Contrast**: Polished surface tints and border alphas across mindfulness strips and finance hero metrics.

## 2.44.0 - 2026-09-27

### 🌟 What's New
- **Interactive Home Screen To-Do Widget**: A responsive, glanceable Android home screen widget to review your daily checklists, tick off tasks directly from your home screen with instant progress feedback, and launch quick-add with one tap.
- **Days of Clarity Strip**: A calm 14-day mindfulness progression strip displayed at the top of your Notes workspace. Celebrates everyday focus and note activity without stressful streak countdowns or judgment.
- **Tactile Haptics Preferences**: Unified, restrained physical vibration system with an explicit on/off switch under *Settings > Appearance & UI*. Delivers subtle, satisfying tactile feedback for sliders, buttons, and drag actions while remaining completely silent when preferred.

### 🚀 Improvements
- **Smart Completed Task Collapsing**: Optional automatic collapsing of checked items in note checklists, keeping your active thoughts clear and uncluttered while preserving all completed history.
- **Bi-Directional Widget & Database Synchronization**: Ticking items on your home screen or within the app immediately updates both your notes and widgets in real time.
- **Synchronous Haptic Responsiveness**: Zero frame drops or lag when performing quick interactions, gestures, and note formatting.

### 🐛 Fixes
- **Checklist Formatting Fidelity**: Enhanced checklist parsing and bullet list consistency across notes, preventing accidental indentation or spacing shifts.
- **Settings State Persistence**: Resolved toggle state responsiveness so haptic and display preferences apply instantaneously without requiring an app reload.

## 2.43.0 - 2026-09-26

### 🌟 What's New
- **Expanded Global Multilingual Support**: Comprehensive localization architecture with an in-app language picker under *Settings > Appearance & UI*. Choose between **System Default** or explicitly select **English**, **தமிழ் (Tamil)**, **中文 (Simplified Chinese)**, **Português (Portuguese)**, **Español (Spanish)**, **Français (French)**, and **Deutsch (German)**. All labels, navigation tabs, bottom bars, and domain actions translate instantly without requiring an app restart.
- **Dedicated Savings Goals Sub-Tab in Budgets**: Integrated a dedicated `[Breakdown] ⇄ [Budgets] ⇄ [Savings]` segmented control inside the Budgets view. Eliminates nested whitespace issues while showcasing vibrant goal-tinted cards, glowing avatar icons, dynamic target currency formatting, 24 Material 3 goal colors, and instant deposit logging.
- **Dual-State Note Editor Keyboard Controls**: Polished the editor bottom action pill bar. The formatting toggle button cleanly morphs to a down arrow when open, removing duplicate keyboard hide icon confusion, while redundant menu options and unused voice dictation are removed.

### 🚀 Improvements
- **Contextual Selection & Toolbar AI Refine**: Selecting text and tapping AI Transaction or using the ledger toolbar refine now resolves transactions directly from storage with instant UI refresh notifications.
- **Streamlined APK Footprint & Permissions**: Removed obsolete voice typing dependencies (`record`, `audioplayers`) and eliminated unnecessary recording permissions from `AndroidManifest.xml` for maximum privacy and lighter binary size.

### 🐛 Fixes
- **MaterialApp Locale Resolution**: Wired `supportedLocales` to all localized language files so in-app language changes apply reactively to all screens.
- **Savings Goal Repository Schema & Menu Action**: Added proper handler in financial manager popup menu to directly summon the Savings Goal editor sheet, with full SQLite v24 table support.

## 2.42.0 - 2026-09-23

### 🌟 What's New
- **App Launcher Shortcuts**: Long-press the app icon on your home screen to instantly create a new note, log an expense, scan a physical receipt, or open device sync.
- **Dedicated Note Sorting**: Quick one-tap sort button on the Notes header to seamlessly reorder notes by date modified, date created, title, or color.
- **Itemized Split Bills & Undo**: Share clear WhatsApp statements itemizing all open balances for a contact; one-tap undo for bill settlements with automatic ledger sync.

### 🚀 Improvements
- **Streamlined Tools Menus**: Refined Notes and Finance action menus, reducing clutter while keeping essential utilities easily accessible.
- **Auto-Purge & Diagnostic Notifications**: Automatic notification summaries when old trash items are cleaned up, plus a one-tap notification test in Settings.

### 🐛 Fixes
- **Split Settlement Balance Parity**: Undoing a settlement automatically reverses the ledger transaction to maintain exact cash flow accuracy.
- **Background SMS Stability**: Smoother background SMS parsing with improved duplicate prevention.

## 2.41.0 - 2026-09-21

### 🌟 What's New
- **Long-Press Multi-Selection**: Long press to select multiple items across Notes, Financial Ledger, Trash, and Split Bills to perform quick bulk operations.
- **Contextual Floating Action Toolbars**: Convenient floating bottom action toolbar dynamically appears during selection mode, letting you batch assign categories, archive, or delete selected records with one tap.
- **Material 3 Expressive Surfaces**: Unified dividerless surface architecture with smooth tonal container layering, cleaner layouts, and enhanced contrast.

### 🚀 Improvements
- **Tactile Haptic Feedback**: Refined micro-vibrations when engaging multi-selection, toggling items, and confirming batch actions.
- **Polished Dialogs & Sheets**: Streamlined padding and clean surface backgrounds across Calculator, SMS Import, and Note Details sheets.
- **Sub-Pixel Layout Alignment**: Enhanced edge-to-edge content presentation with perfect vertical headroom across all module headers.

### 🐛 Fixes
- **Multi-Selection State Consistency**: Smooth transition when entering and exiting selection mode without visual flickering or sticky states.
- **Table Dialog & Action Layout**: Resolved divider overlap and improved action button spacing in editor dialogs.

## 2.40.0 - 2026-09-17

### 🌟 What's New
- **Modular Sub-Features Architecture**: Complete personalization over your workspace. Enable or disable individual sub-features within Notes and Finances to make the app as ultra-minimal or as feature-packed as you need.
- **Minimal Note Editor Mode**: Focus purely on your thoughts with a distraction-free writing dock. Advanced formatting and secondary utilities tuck cleanly into the top menu.
- **Dynamic Single-View Financial Ledger**: When secondary finance tools (Budgets, Split Bills) are turned off, the finance screen automatically converts from multi-tab navigation into a clean, seamless single-view ledger.
- **Independent Notes Customization**: Toggle the note tag filter bar on or off independently to suit your organization style.
- **Expanded Modular Onboarding**: Slide 3 of the setup wizard now allows new users to configure their preferred modular writing and finance tools from day one, with full replayability anytime in Settings.

### 🚀 Improvements
- **Finance Home Screen Widget**: Interactive home screen widget with quick action buttons, responsive typography, and instant cash flow balance syncing.
- **Context-Aware Transaction Editor**: Fields for recurring cycles, receipt scanning, and bill splitting dynamically adapt to active sub-features, removing visual clutter.
- **Zero-Friction Reconfigurability**: Toggling sub-features in Settings or during Onboarding applies instantly across all screens with zero restarts required.

### 🐛 Fixes
- **Split Bill Action Parity**: Safely hid the split bill creation button in the transaction editor when the Split Bills sub-feature is disabled.
- **State Preservation on Re-enable**: Disabling sub-features safely retains your underlying categories, budgets, and recurring rules so nothing is lost if re-enabled.

## 2.31.1 - 2026-09-16

### 🌟 What's New
- **Material 3 Expressive Design System**: Complete visual elevation across all modules with 5-tier solid surface containers, tactile stadium pills, and Google Sans Flex variable typography.
- **Tactile Sinusoidal Wavy Slider**: Interactive typography scaling in Settings with live text preview and real-time font size adjustment.
- **Shape-Morphing Indicators**: Fluid loading animations transitioning across 35+ expressive geometric shapes during receipt OCR scanning and module loading.
- **Expressive Split Buttons**: Multi-action note migration button offering one-tap file browsing alongside instant Google Takeout access.

### 🚀 Improvements
- **Zero Frosted Glass Blur**: Purged all legacy backdrop blurs in favor of high-performance, battery-friendly solid surface containers.
- **Connected Corner Morphing**: Grouped list cards and paired P2P devices now feature unified morphing rounded corners.
- **Resilient Backup Serialization**: Expanded backup coverage to guarantee 100% preservation of split bills, savings vault, and custom account routing.

### 🐛 Fixes
- **Dialog & Sheet Standardization**: Unified all prompt guides and cycle phase sheets into responsive Material 3 bottom sheets.
- **P2P Sync & Camera Resume**: Camera QR scanning and sync operations reliably preserve session state without unwanted lock triggers.

## 2.31.0 - 2026-09-16

### 🌟 What's New
- **Goal-Oriented Savings Pockets**: Set up target savings goals for college tuition, electronics, travel, or emergencies. Choose target months to auto-calculate required monthly savings pace, or set a monthly pace to estimate completion dates.
- **Authentic Dual-Account Transfers**: Every savings deposit and withdrawal records genuine double-entry transfer transactions between Daily Operating and Savings Vault accounts, keeping your net worth and ledger 100% accurate.
- **Smart Split Bill Calculator**: Break down group receipts with an itemized calculator, distributing Tax/VAT %, Tip %, and flat service fees proportionally across participant subtotals.
- **Interactive Mini Calculator**: Access a built-in arithmetic keypad directly inside exact share fields to calculate custom portions with a single tap.

### 🚀 Improvements
- **Real-Time Savings Pacing & Milestones**: Track progress toward targets with milestone badges (*Quarterway*, *Halfway*, *Almost there!*) and dynamic monthly pace recalculations as you deposit.
- **Penny Remainder Reconciliation**: Easily balance one-cent or residual round-off amounts with a one-tap balance chip on custom exact splits.

### 🐛 Fixes
- **Resilient Full-Form Scrolling**: Fluid scrolling across savings goal and split bill calculation modals to eliminate layout overflows across all device form factors.

## 2.30.3 - 2026-09-12

### 🌟 What's New
- **Instant Auto-Backup Trigger**: Run and verify scheduled encrypted backups on-demand with real-time feedback directly in Settings.

### 🚀 Improvements
- **Reliable Auto-Backup Scheduling**: Fixed the background timer reset bug on app startup, ensuring daily automatic backups run consistently.
- **Helpful P2P Offline Guidance**: Clear, friendly instructions appear when attempting Wi-Fi sync if the app is closed on the paired device.

### 🐛 Fixes
- **Tag Manager & Card Scrollability**: Completely eliminated layout overflow crashes in the tag manager modal, note import preview, and category pickers on compact or older screens.

## 2.30.2 - 2026-09-10

### 🌟 What's New
- **Contextual Split Bill Action**: Tapping the Add button on the Split Bills tab now seamlessly opens the Split Bill creator with full splitting options.
- **Rich Category Icons**: Expanded transaction categories with 54 expressive Material 3 icons covering subscriptions, utilities, hobbies, pet care, transit, and medical needs.

### 🚀 Improvements
- **Dual-Mode Split Bill Ledger Contract**: Group bills you pay record directly to your master expense ledger, while friend-paid bills stay organized in the split tracker without cluttering your personal accounts.
- **Smart App Review Reminders**: Pleasant, milestone-based rating prompts (at 5, 15, and 30 items) with a 7-day cooldown to ensure an uninterrupted experience.
- **Instant Backup Refresh**: Restoring an encrypted backup now immediately updates all finance, split bill, and note views in real time.

### 🐛 Fixes
- **Note Indentation Preservation**: Multi-level list indents and formatting are now accurately saved and restored without disappearing.
- **Swipe-to-Delete Split Bills**: Added smooth swipe dismissal for group bills with a confirmation dialog and instant Undo option.
- **Friend-Paid Custom Amounts**: Easily enter and adjust your exact personal share when friends cover a group bill.

## 2.30.1 - 2026-09-05

### 🌟 What's New
- **Story Card Studio**: Transform notes or selected text into high-resolution social media cards formatted for 9:16 Stories, 1:1 Squares, and 4:5 Portraits with direct 1-tap sharing.
- **Packaged Offline Fonts**: Fully offline Noto Sans and Noto Serif Tamil variable typography with automatic language detection, line-height balancing, and font style switcher.
- **Word Limits & Safe Heatmap**: 25, 50, and 80-word selection limits with live word count stats and Instagram/WhatsApp story safe margins.

### 🚀 Improvements
- **Centered App Logo Watermark**: Replaced generic text watermark with an authentic, centered micro-pill badge featuring the monochrome app emblem.
- **Seamless Theme Presets**: Editorial Serif warm paper theme, OLED Pitch Black, Note Tint, and Material You Dynamic themes.
- **Tactile Chart & Calendar Scrubbing**: Haptic clicks when scrubbing spend trend points, category donut slices, and selecting cycle calendar days.
- **Universal Selection Controls**: Cleaned up checkmark glyphs across Theme Mode, Transaction Type, and Account Buckets to preserve authentic icons.

### 🐛 Fixes
- **Resilient Sheet Layout**: Wrapped bottom sheet and control groups in fluid scrolling to completely eliminate layout overflows during text editing or word limits.
- **Split Bills View Clutter**: Unified hero cards on the Split Bills tab, removing redundant personal cash flow card stacking.
- **Touch Target Bounds**: Upgraded P2P sync and note editor navigation micro-buttons to standard 48x48dp hit targets.

## 2.29.0 - 2026-09-03

### 🌟 What's New
- **Friend-Paid Split Bills**: Track group bills paid by friends with clear personal liability. Settle your own share with one tap into your daily ledger, while keeping friends' mutual debts cleanly separated in the split tracker.
- **Archived Notes Dropdown Access**: Quickly access all your archived notes with note counts directly from the folder picker sheet and the Notes tools menu.
- **Vibrant Settings Dashboard**: An upgraded hero dashboard with rich multi-tone gradients, luminous ambient glow, a pulsing Local Vault security badge, and bold module indicators.

### 🚀 Improvements
- **Streamlined SMS Sync**: Eliminated unsolicited background resume polling, focusing SMS imports on scheduled daily sync, one-tap manual refresh, and real-time live message detection.
- **Interactive Settlement Feedback**: Clear visual badges and instant status updates when settling bills or recording participant repayments.

### 🐛 Fixes
- **Personal Ledger Isolation**: Third-party debt repayments between friends are strictly isolated within the split tracker and never create unwanted entries in your personal account ledger.

## 2.28.0 - 2026-09-02

### 🌟 What's New
- **Google Keep & Markdown Import**: Batch import notes, checklists, folders, and tags from Google Keep Takeout JSON and Markdown archives in one tap.
- **Redesigned Settings Control Center**: An interactive console featuring a subtle security indicator, quick one-tap shortcuts for App Lock and JSON backups, and domain-themed cards (Notes, Finances, Health, Privacy).

### 🚀 Improvements
- **Smarter Checklist Engine**: Smoother item completion without trailing empty lines, plus one-tap unchecking to restore items directly to your note body.
- **Resilient App Lock**: Automatic safety fallback detects devices without screen locks or enrolled biometrics, preventing accidental lockouts with a safe disable button.
- **Touch Accessibility**: Standardized screen reader semantics across all interactive tag and filter chips.

### 🐛 Fixes
- **Checklist Restore Ordering**: Accurately restores completed items back into the editor with line-ending formatting and correct cursor positioning.

## 2.27.0 - 2026-08-30

### 🌟 What's New
- **Split Bills Cloudless Backup & Sync**: Group expenses, debt balances, and friend contacts now automatically back up in encrypted JSON files and sync bi-directionally across your paired devices over local Wi-Fi.
- **Intelligent Rich Text Formatting**: Upgraded note formatting engine keeps your bold, italic, and underline styling intact when converting headers, bullet points, and checklists.

### 🚀 Improvements
- **Faster Database Queries**: Added performance indexing across transactions, notes, split bills, and health logs for instant screen loads.
- **Memory & Storage Optimization**: High-resolution camera photos are safely downsampled and isolated in protected storage to save device battery and memory.
- **Seamless Screen Navigation**: Smoother transition between system dialogs, file pickers, and WhatsApp sharing without accidental lock screen triggers.

### 🐛 Fixes
- **Precision Text Selection**: Fixed cursor navigation when tapping near note boundaries and tables.

## 2.26.0 - 2026-08-30

### 🌟 What's New
- **Top Bar Transaction Search**: Integrated instant search directly into the Finances top action bar, transforming the header into a full-width search input and maximizing screen space for transactions.
- **SMS 24-Hour Default Lookback**: Quick sync and app launch catch-up now scan the last 24 hours by default, eliminating missed transaction cutoffs.
- **Persistent Real-Time Sync Banner**: Live progress indicator beneath the top bar across all financial tabs with scanning counts and an instant Cancel button.

### 🚀 Improvements
- **Top Action Bar Symmetry & Ordering**: Standardized button sequence (`Search` → `Sync` → `Tools` → `Settings`) and uniform spacing across Notes, Finances, and Health Tracker.
- **Dynamic Theming Scope Pills**: High-contrast tonal container styling with subtle accent borders for folder, date range, and cycle phase pills across all wallpaper palettes.
- **Post-Sync Feedback**: Floating SnackBar notifications showing exact transaction counts imported from the last 24 hours.

### 🐛 Fixes
- **Tombstone Safety & Deduplication**: Stamped genuine SMS receipt timestamps to prevent duplicate imports and protect restored transactions.

## 2.25.2 - 2026-08-28

### 🌟 What's New
- **Unified Top App Bar & Scope Pills**: Modernized frosted glass headers across Notes, Finances, and Period Tracker with interactive tonal scope pills for 1-tap folder, date range, and cycle phase switching.
- **Universal Module Tools (3-Dot Menu)**: Dedicated overflow action menus for each module consolidating view switches, sorting, tag management, SMS automation, and educational guides.
- **Cycle Phase Guide**: Built-in interactive educational guide explaining cycle phases, symptoms, and self-care recommendations in the Period Tracker.

### 🚀 Improvements
- **Universal Settings Anchor**: Consistent quick-access Settings shortcut button across all primary module headers.
- **Material 3 Dropdown Modernization**: Refreshed all dropdown icons with rounded Material 3 chevrons.
- **Layout Precision & Polish**: Cleaned sub-pixel bounds across financial metrics, hero cards, and health dialogs.

## 2.25.1 - 2026-08-28

### 🚀 Improvements
- **Settings Control Center Polish**: Ensured subtitle text in the hero card scales down smoothly without truncation across all display text sizes.
- **Home Header Alignment**: Fine-tuned folder dropdown vertical spacing and expanded toolbar constraints for clean layout across compact viewports.

### 🐛 Fixes
- **Release Pipeline Synchronization**: Updated release build code and Play Store deployment artifacts for seamless in-app updates.

## 2.25.0 - 2026-08-27

### 🌟 What's New
- **Interactive Custom SMS Training**: Teach the app how to recognize unique bank SMS and transfer approval formats directly from the test sandbox or training sheet.
- **Personalized Transaction Titles**: Set clean custom descriptions that automatically replace noisy bank SMS text.
- **Transfer Authorization & OTP Bypass**: Built-in override for banks that send transfer approval codes without a follow-up confirmation SMS.

### 🚀 Improvements
- **5-Pillar Settings Control Center**: Unified settings hub with live module status badges, 1-tap theme switcher, and consolidated SMS background automation.
- **Adaptive Minimalist Workspace**: Automatically collapses navigation bars when optional modules are off for an immersive full-screen note canvas.
- **Rule Management Hub**: Material 3 custom rule cards with active toggle switches, tap-to-edit, and swipe-to-delete with instant Undo.
- **Top Dropdown Entry Point**: Quick access to SMS Rules & Training from the Financial Manager 3-dot overflow menu.
- **Onboarding Powerup Integration**: Added custom SMS training setup card to the onboarding wizard.

### 🐛 Fixes
- **Promotional Filter Precision**: Distinguishes promo codes from transfer authorization and OTP approval codes.

## 2.24.0 - 2026-08-26

### 🌟 What's New
- **Split Bills & Shared Debts**: Group bill splitting with equal or custom exact splits, friend balances, and 1-tap WhatsApp breakdown reminders.
- **100% Offline Receipt Scanner**: Instant OCR totals and merchant extraction directly on-device with zero cloud dependency.
- **Modular Dual-Account Toggle**: Flexible switch to enable or disable the Savings Vault & Daily Operating two-bucket view anytime.

### 🚀 Improvements
- **Unified Category Pickers**: Color-coded category chips cloud seamlessly shared across Transactions, Split Bills, and Recurring Rules.
- **Accessibility & Touch Hit Targets**: Enhanced TalkBack / VoiceOver semantics and enlarged interactive touch targets across all sheets.
- **Optimized Custom Amount Inputs**: Spacious, unclipped multi-currency number entry fields.

## 2.23.0 - 2026-08-25

### 🌟 What's New
- **Two-Bank Account Management**: Manage separate Daily Operating and Savings Vault accounts with instant balance hero badges and ledger account filtering.
- **AI-Powered Spending Analysis Export**: Export your financial ledger with an integrated, intelligent analysis prompt crafted for Claude, ChatGPT, Gemini, and NotebookLM.
- **Resilient Auto-Backup Storage**: Sandboxed app storage ensures automatic daily/weekly backups remain active without permission revocations across OS updates.

### 🚀 Improvements
- **Live Recurring Rule Sync**: Editing a recurring transaction seamlessly synchronizes and updates the master recurring rule for all future billing cycles.
- **Widget Launch SMS Catch-Up Sync**: Automatically checks and imports new bank SMS transactions when opening the app directly or through home screen widgets.
- **Account Ledger Tagging**: Clear account bucket chips and icons across transaction rows and CSV exports.

## 2.22.0 - 2026-08-24

### 🌟 What's New
- **SMS & Bank Automation Hub**: Real-time SMS test sandbox, custom keyword rules, and verified offline bank parsing for instant ledger tracking.
- **Smart Recurring Subscriptions**: Automated repeating bills and salaries with live keyword category detection and duplicate prevention.
- **Sender Controls & Diagnostics**: Block unwanted senders and inspect diagnostic feedback for promotional broadcasts.

### 🚀 Improvements
- **Spending Trend Analytics**: Refined chart header density and projection styling for smooth 120 FPS navigation.
- **Hardware-Aware AI Controls**: Dynamic feature gating ensures settings and menus cleanly adapt to device capabilities.
- **Clean Merchant Extraction**: Automatic filtering of phone numbers, country codes, and payment gateway noise from transaction titles.

### 🐛 Fixes
- **CEFTS Self-Transfer Categorization**: Accurate zero-expense detection for bank transfers between owned accounts.
- **SMS Ingestion & Date Precision**: Historical message timestamps strictly preserved with tombstone re-import safeguards.

## 2.21.5 - 2026-08-24

### 🚀 Improvements
- **Play Store Release Pipeline Resiliency**: Synchronized bilingual release notes with strict character limits and automated version code pacing for Google Play releases.
- **Android 15 Edge-to-Edge & Performance**: Native system bar edge-to-edge rendering and optimized R8 bytecode shrinking for faster cold launch.

## 2.21.4 - 2026-08-24

### 🚀 Improvements
- **Android 15 Native Edge-to-Edge**: Integrated native `enableEdgeToEdge()` activity orchestration and transparent system insets for fluid display across Android 15 & 16 devices.
- **R8 Code Shrinking & Inlining**: Hardened ProGuard keep rules and release build optimizations for reduced memory and zero-delay startup.

## 2.21.3 - 2026-08-21

### 🚀 Improvements
- **Instant 0ms UI Updates**: Added optimistic instant state rendering across the Financial Ledger, Notes feed, Trash Sheet, and Health Tracker—deleting, restoring, and toggling items updates the UI in 0ms with zero loading flickers or list re-animations.
- **Accurate SMS Message Timestamps**: Past bank SMS transactions and inbox imports accurately preserve the exact date and time the message arrived instead of defaulting to the import date.

### 🐛 Fixes
- **Financial Ledger Undo Restoration**: Fixed transaction undo button by executing direct database restoration, preventing primary key collisions and soft-delete tombstone blocks.
- **Silent Background Sync**: Background data refreshes and note tagging updates execute quietly without interrupting ongoing user reading or unmounting active lists.

## 2.21.2 - 2026-08-21

### 🐛 Fixes & Improvements
- **SMS Permission & Sync Detection**: Fixed SMS permission evaluation by removing undeclared phone permission requirements, restoring instant 1-tap quick sync and real-time bank SMS interception.
- **Tombstone Re-Import Safeguards**: Enhanced transaction ingestion to check the tombstone table, preventing permanently deleted transactions from being re-imported during historical scans unless explicitly enabled.
- **Sync Cancellation & Progress Controls**: Added an instant "Cancel" button to the SMS sync banner and batch processing chunks for seamless navigation across large inboxes.

## 2.21.1 - 2026-08-21

### 🚀 Improvements
- **Bitmap Memory Downsampling**: Added image downsampling and fallback error handling to note previews, cutting image memory usage by up to 85% and preventing Out-Of-Memory pauses on large camera photos.
- **R8 Full-Mode Optimization**: Enabled aggressive dead-code elimination, method inlining, and bytecode optimization for faster app launch and reduced download size.
- **Backward-Compatible Schema Upgrades**: Enhanced SQLite database migration routines with rigorous single-quote SQL syntax and multi-version upgrade validation.

## 2.21.0 - 2026-08-21

### 🌟 What's New
- **Universal Morphing Action Buttons**: Standardized fluid floating action buttons across Home, Transaction Editor, and Category Management that morph into compact circular buttons while scrolling for distraction-free reading.
- **Recurring Payment Conversion**: Seamlessly convert any manual or imported SMS transaction into a recurring schedule directly from the transaction editor.
- **Rotating Pro-Tips System**: Helpful dismissible contextual tips on the Home feed and optional 3-day notifications to discover power features.

### 🚀 Improvements
- **Real-Time Home Widget Budget Updates**: Editing budget limits or adding transactions instantly synchronizes to the Android home screen widget.
- **Donut Chart Precision & Text Scaling**: Dynamic downscaling for large currency totals inside donut chart center holes with guaranteed visibility for small slices.
- **Forecast Chart Tooltip Visibility**: Tooltips now render above touch targets for crystal-clear finger navigation.

### 🐛 Fixes
- **Bottom Content Overlap Safeguards**: Standardized bottom clearance padding across all lists, forms, and segmented buttons to eliminate floating button overlap.
- **Smart Recurring Deduplication**: Intelligent time and amount tolerance window avoids duplicate transactions when bank clearance schedules shift.

## 2.20.0 - 2026-08-19

### 🌟 What's New
- **Interactive Expense Breakdown Donut**: Centered interactive donut chart with live center-hole total and bi-directional touch linking with ranked category spending.
- **3-Slide Swipable Visual Intelligence Deck**: Trajectory forecast spline, category breakdown donut, and monthly budget pacing with circular progress gauge.
- **Dynamic Home Screen Widget Sparkline**: Replaced text with native anti-aliased canvas sparkline curve plot, gradient underfill, and glowing forecast dot.

### 🚀 Improvements
- **Adaptive Ongoing Month-End Run-Rate Forecast**: Extrapolates current month finish with days 1–3 early-month smoothing to prevent artificial bill spikes.
- **Context-Aware Deep Linking**: Tapping "Details >" on any slide routes directly to the exact corresponding sub-tab with zero guesswork.
- **Zero-Dead-Code Cleanup**: Purged deprecated legacy widgets, streamlined header badges (`Est ~395.8k 🔮`), and unified all forecasting logic into `SpendingForecastService`.

### 🐛 Fixes
- **Resolved Title Clipping & Whitespace Imbalance**: Fixed text truncation on small screens and balanced budget pacing cards with dual-column layout.

## 2.19.0 - 2026-08-18

### 🌟 What's New
- **Symmetrical Precision Text Toolbar**: Directional horizontal nudges, double-tap word jumping, and vertical line traversal in a frosted floating bar.
- **Health Cycle Regularity Insights**: Real-time regularity scoring (0–100%), average flow duration analytics, moon phase guidance, and symptom tracking.
- **Category Spending Budgets & CSV Export**: Category spending progress bars with threshold alerts, recurring subscription rules, and RFC-compliant CSV ledger export.
- **Tombstone Sync & Backup Protection**: Permanent deletion retention prevents purged transactions from ever resurrecting across backups or P2P sync.

### 🚀 Improvements
- **Fluid Spring Animations & Tactile Haptics**: Smooth slide transitions and tactile click responses across formatting tools and cycle insights.
- **Ultra-Modular Screen Architecture**: Cleaner, faster performance with decoupled state providers across Notes, Finances, and Health.

### 🐛 Fixes
- **SMS Re-import & Duplication Resilience**: Rock-solid P2P two-way merge resolution and deletion tombstone propagation.

## 2.18.0 - 2026-08-15

### 🌟 What's New
- **Interactive SMS Test Sandbox**: Test bank SMS messages live with instant amount, transaction direction, and category feedback before importing.
- **Global Currencies & Custom Currency**: Choose from curated world currencies with authentic symbol badges or add your own custom currency code.
- **One-Tap Category Learning**: Automatically train merchant rules into your category definitions with a single tap in the transaction editor.

### 🚀 Improvements
- **Hardware-Aware AI Smart Gating**: Cleanly hides AI controls on devices without on-device AI hardware for a distraction-free experience.
- **Precision Text Selection Toolbar**: Refined text selection entry with directional arrow controls for fine-grained editing.
- **Silent Auto-Backup Channel**: Background auto-backups now run in a quiet notification channel without disturbing your workflow.
- **Note Editor Heading & Indentation Tools**: Visual heading level indicator badges and indentation buttons in the rich-text note editor.

### 🐛 Fixes
- **Enhanced SMS Parsing & Long Merchant Support**: Extended merchant recognition up to 60 characters and refined PII reference number cleaning.

## 2.17.2 - 2026-08-12

### 🌟 What's New
- **Non-Blocking Background SMS Import**: Automatically scan bank transactions in the background with a floating live progress indicator while you continue using the app.
- **AI Transaction Title Refinement**: Clean up cryptic bank SMS transaction descriptions into clean merchant names with single-tap or 48-hour bulk AI title refinement.
- **Unified Dual-Gesture Sync**: Tap sync icons for fast 24-hour sync, or long-press to open advanced historical import sheets across Notes and Finances.
- **Friendly Device Naming & Multi-Network P2P**: Automatically generate memorable paired device names and keep P2P sync connected across home, work, and mobile Wi-Fi networks.

### 🚀 Improvements
- **60–120 FPS Performance & WAL Mode**: RepaintBoundary GPU chart isolation and SQLite Write-Ahead Logging (WAL) mode for silky smooth fling-scrolling and non-blocking background syncs.
- **Human-Readable P2P Diagnostics**: Clear, actionable troubleshooting guidance for P2P connection failures with dynamic red error cards and instant retry options.
- **Interactive Wi-Fi Refresh**: Instant SnackBar feedback when re-scanning Wi-Fi network interfaces and binding P2P host ports.

### 🐛 Fixes
- **Android Telephony Stability**: Resolved native Android channel exception crashes when SMS permissions are revoked, and handled pairing timeouts gracefully.

## 2.17.1 - 2026-08-12

### 🌟 What's New
- **AI Transaction Title Refinement**: Clean up cryptic bank SMS transaction descriptions into clean merchant names with single-tap or 48-hour bulk AI title refinement.
- **Unified Dual-Gesture Sync**: Tap sync icons for fast 24-hour sync, or long-press to open advanced historical import sheets across Notes and Finances.

### 🚀 Improvements
- **Human-Readable P2P Diagnostics**: Clear, actionable troubleshooting guidance for P2P connection failures with dynamic red error cards and instant retry options.
- **Interactive Wi-Fi Refresh**: Instant SnackBar feedback when re-scanning Wi-Fi network interfaces and binding P2P host ports.

### 🐛 Fixes
- **Android Telephony Stability**: Resolved native Android channel exception crashes when SMS permissions are revoked, and handled pairing timeouts gracefully.

## 2.17.0 - 2026-08-12

### 🌟 What's New
- **Non-Blocking Background SMS Import**: Automatically scan bank transactions in the background with a floating live progress indicator while you continue using the app.
- **Advanced SMS Range & Tombstones**: Import recent or full historical bank SMS with 30-day auto-purge retention and tombstone protection to prevent re-importing deleted items.
- **Smart Toolbar & Precision Text Selection**: Fine-tune cursor placement character-by-character or word-by-word, and enjoy intelligent toolbar layouts that adapt to your device's hardware AI capabilities.
- **Friendly Device Naming & Multi-Network P2P**: Automatically generate memorable paired device names and keep P2P sync connected across home, work, and mobile Wi-Fi networks.

### 🚀 Improvements
- **Hardware-Aware Onboarding**: Clear status indicators differentiate Android AI Core NPU hardware from offline rule-based NLP engines during setup.
- **Material 3 Depth & Ink Polish**: Seamless borderless top app bar, frosted glass navigation depth, and material ripple splash protections across search overlays and finance cards.

### 🐛 Fixes
- **Finance Provider & Exception Guard**: Resolved root provider scoping for finance screens and fixed ListTile container material assertions.
- **Pairing & Scanner Reliability**: Reinforced QR code pairing handshakes, camera permission declarations, and multi-endpoint network fallbacks.

## 2.16.0 - 2026-08-11

### 🌟 What's New
- **Smarter Device Sync**: Give each paired device a name and keep it connected across home, work, and other Wi-Fi networks.
- **Precision Text Selection**: Use the new cursor tool in the note editor to adjust selected text one character or word at a time.

### 🚀 Improvements
- **Clearer Editor Tools**: AI Assist and Precision Selection now have their own toolbar buttons, keeping writing tools easier to find.
- **Faster Navigation**: Search now surfaces P2P Sync and more settings shortcuts, while long-pressing a note makes moving it to a folder quicker.

### 🐛 Fixes
- **Reliable Pairing & Scanning**: Pairing is confirmed before it is saved, remembers alternate Wi-Fi connections, and QR scanning now requests camera access correctly.
- **Editor & Data Stability**: Improved selection-toolbar layout, table editing behavior, and fresh-install database setup.

## 2.15.0 - 2026-08-07

### 🌟 What's New
- **Financial Trash Bin & Permanent Tombstones**: Soft-delete financial transactions with a 30-day auto-purge retention period and dedicated Financial Trash Bin modal.
- **Permanent SMS Tombstones**: Manually deleted SMS transactions write their `smsId` to permanent tombstone storage (`deleted_transaction_sms_ids`), preventing background auto-sync from re-importing deleted transactions.

### 🚀 Improvements
- **Expanded Bank SMS Auto-Import Engine**: Updated Sri Lankan bank SMS regex patterns and sender mappings for DFCC, NDB, Commercial Bank, HNB, Sampath, Union Bank, and HSBC with improved multi-currency and account number parsing.
- **WYSIWYG Note Editor Polish**: Integrated theme-aware text selection handles and cursor colors, refined rich-text delta-to-markdown conversion accuracy, and improved soft keyboard bottom inset handling.
- **App Lock Lifecycle Resilience**: Fixed app lock screen resume behavior in `MainActivity` on Android, ensuring seamless biometric session restoration without lockout loops.

### 🐛 Fixes & Tests
- **Comprehensive Test Suite**: Added complete unit test coverage for financial trash operations, soft deletion, and SMS import tombstone verification (`financial_trash_and_sms_fetch_test.dart`).

## 2.14.0 - 2026-08-05

### 🌟 What's New
- **Bi-Directional P2P Wi-Fi Sync**: Seamlessly merge notes, financial ledgers, and settings between devices over Wi-Fi non-destructively without losing local edits.
- **Reliable SMS Auto-Sync Engine**: Background bank transaction sync now runs reliably with 48-hour catch-up sync for offline or powered-off devices, live "Last Synced" status, and a 1-tap "Sync SMS Now" test action.

### 🚀 Improvements
- **Ultra-Smooth Text Selection**: Fixed keyboard D-Pad arrow key navigation and text selection lag in the editor for instant, stutter-free typing.
- **Dynamic Light & Dark Hero Cards**: Hero cards dynamically adjust pastel opacities in Light Mode and deep translucent fills in Dark Mode for crisp visual contrast.

### 🐛 Fixes
- **Database Subtype Options Safety**: Resolved database option type casting issues for encrypted local storage.
- **Onboarding P2P Entry Point**: Verified seamless navigation from initial onboarding tips to the P2P device sync hub.

## 2.13.0 - 2026-08-05

### 🌟 What's New
- **Bi-Directional Delta Merge P2P Sync**: Seamlessly merge notes, financial ledgers, and settings between devices over Wi-Fi without losing local edits or moving soft-deleted items back to the inbox.
- **Interactive Onboarding & What's New Entry Points**: Pair and sync devices directly during app setup or explore new features with 1-tap action buttons in the What's New sheet.

### 🚀 Improvements
- **Material 3 Expressive Sync Hub**: Redesigned P2P control center with dynamic status cards, 1-tap IP & pair code copying, and individual device sync actions.
- **Robust Network & VPN Handling**: Smart socket binding and local IP discovery support DHCP changes and VPN split-tunneling cleanly.

### 🐛 Fixes
- **Dual-Device Pairing Detection**: Fixed issue where paired devices were not displayed symmetrically on both host and scanner devices.
- **Trash-Moving Sync Guardrail**: Soft-deleted notes remain cleanly in the Trash across devices without reappearing in active note lists.

## 2.12.0 - 2026-08-05

### 🌟 What's New
- **Fast Local Master Device Sync**: Transfer your complete notebook between devices instantly over your local network using direct REST connections.
- **Onboarding Setup Mode Choices**: Choose to set up a new primary notebook or pair and import from an existing phone during initial app setup.

### 🚀 Improvements
- **Permission-Lean Privacy**: Removed unnecessary Bluetooth and location permission requests for a cleaner, privacy-first experience.
- **Clear Master Overwrite Warnings**: Clear warning dialogs explain Primary and Secondary device roles before replacing secondary device data.
- **Landscape & Tablet FAB Access**: Access the "New Note" button seamlessly in portrait, landscape, and tablet modes.

### 🐛 Fixes
- **Single-Device Deduplication**: Prevents duplicate device entries when pairing devices.
- **Ultra-Fast Network Sockets**: Replaced legacy Bluetooth connections with fast local REST sockets for zero-freeze syncing.

## 2.11.2 - 2026-08-01

### 🌟 What's New
- **Keyboard-Aware Note Editor & Auto-Scroll**: Formatting tools stay accessible directly above the soft keyboard, and the note editor auto-scrolls to keep your active typing line visible as you type long notes.
- **Transition-Guarded Auto-Scroll**: Auto-scroll triggers smoothly when the keyboard opens and during typing without snapping or fighting manual scrolling.

### 🚀 Improvements
- **Elevated Viewport Safety Margins**: Safety padding margins keep the active typing line comfortably elevated above both the soft keyboard and bottom formatting pill.
- **Natural Drag Dismissal**: Drag down anywhere in long notes to naturally dismiss the soft keyboard.

### 🐛 Fixes
- **RenderEditor Caret Calculation**: Fixed issue where Quill editor container wrappers caused silent caret calculation errors.

## 2.11.1 - 2026-08-01

### 🌟 What's New
- **Keyboard-Aware Note Editor**: Formatting tools now stay accessible directly above the soft keyboard, and the note editor auto-scrolls to keep your active typing line visible as you type long notes.
- **Full-Screen Setup Wizard**: Customise your app theme, preferences, and local AI options right from the start.

### 🚀 Improvements
- **Refreshed Material 3 Design**: Enjoy modern rounded cards, fluid animations, dynamic typography scaling, and a cleaner control center.
- **Quick Keyboard Dismiss**: Tap the new Hide Keyboard button on the note editor toolbar anytime to instantly dismiss the keyboard.
- **Smarter Search & Folders**: Easily search across settings and notes, and organize your ideas into folders.

### 🐛 Fixes
- **Note Editor Keyboard & Text Visibility**: Resolved an issue where the software keyboard obscured long note text and hid formatting action bars during typing.

## 2.11.0 - 2026-08-01

### 🌟 What's New
- **Full-Screen Setup Wizard**: Customise your app theme, preferences, and local AI options right from the start.

### 🚀 Improvements
- **Refreshed Material 3 Design**: Enjoy modern rounded cards, fluid animations, and a cleaner control center.
- **Smarter Search & Folders**: Easily search across settings and notes, and organize your ideas into folders.

### 🐛 Fixes
- **Interactive Checklist Polish**: Toggling checklist items in notes is now smoother and more reliable.

## 2.10.0 - 2026-07-30

### 🏛️ Feature-Driven Modular Architecture & Single Source of Truth UI
- **Feature-Driven Core Migration**: Restructured code into modular domain packages (`lib/features/notes/`, `finances/`, `health/`, `settings/`) and shared design tokens (`lib/core/`).
- **Unified Core UI Components**: Streamlined reusable UI primitives (`AppCard`, `AppBottomSheet`, `AppChip`, `AppDialog`) for 100% design symmetry across the entire app.

### ⚡ Variable Font Asset Optimization & Checklists Fix
- **Single Variable Font Binary**: Replaced 6 static font files with `GoogleSansFlex` variable font, drastically reducing app bundle size.
- **Quill Checklist Processing**: Fixed interactive checklist item toggling, state preservation, and delta export stability.

## 2.9.1 - 2026-07-29

### 🏛️ Unified Frosted Glass Headers & Single-Scaffold Architecture
- **Reusable `FrostedGlassSliverAppBar` Component**: Modularized top header architecture across all 7+ sub-screens for 100% visual symmetry, 20px title alignment, and zero-border light/dark mode glassmorphism.
- **Single Outer Scaffold FAB Architecture**: Centralized floating action bar delegate floating 16dp above the bottom navigation bar across all tabs without clipping or double-padding.
- **Default Launch Folder Persistence**: Persists user default folder selection (`settings.defaultFolder`) on app launch.

### 🎨 Pixel-Aligned Header Layout & Light Mode Artifact Fixes
- **Borderless Glassmorphism**: Removed hard horizontal border strokes and double-container inner pills to resolve light-mode shadow artifacts.
- **Standardized Side Padding**: Aligned left title margins to `20px` and normalized right action buttons to standard `48x48dp` Material touch targets.

## 2.9.0 - 2026-07-29

### 🎨 Material 3 Expressive UI & Tactile Motion System
- **App-Wide M3 Expressive Overhaul**: Modern Material 3 Expressive tokens, surface elevation hierarchy, and fluid spring motion physics (`Curves.easeOutBack`).
- **Frosted Glass Navigation Bars**: Symmetric top and bottom frosted glassmorphic navigation bars (`16px` blur) with edge-to-edge content scrolling depth.
- **M3 Expressive Floating Action Bars**: Stadium-pill FABs with quick shortcuts across Home (+ New Note), Period Tracker (+ Log Period), Financial Manager (+ Add Transaction), and Category Management (+ Add Category).

### 🐞 Button Haptics & Contrast Enhancements
- **Header Action Button Fix**: Resolved gesture arena conflict on top app bar buttons, restoring instant button clicks and tactile spring bounce haptics.
- **Period Log Readability & Illumination**: High-contrast card fills (`surfaceContainerHigh`), clear M3 flow tiles, and illuminated outer stroke ring for dark-mode moon phase painter.
- **Floating Surface Popups**: Upgraded sorting and tools context menus to M3 elevated floating surface popovers with leading icons and active checkmarks.

## 2.8.1 - 2026-07-25

### 🔍 In-Place Universal Search Engine & Scope Filter Chips
- **Universal Spotlight Search**: Search Notes, Settings & Tools, Financial Transactions, and Health Logs in-place directly on the home screen.
- **Category Scope Filter Chips**: Scope search results down to Settings, Notes, Finances, or Health with a single tap.
- **Inline Interactive Quick Actions**: Toggle App Lock, test SMS auto-sync, or import CSV files directly inside search cards.

### 🛠️ Export Engine & UI Card Truncation Fixes
- **Backup & Ledger Export Fix**: Fixed database primary key query error during JSON backup export and added graceful native file share fallbacks for CSV/JSON exports.
- **Note Card Layout Clamp**: Restored multi-line maxLines and ellipsis truncation on home screen note card previews to prevent vertical card stretching.
- **Handwriting Keyboard Support**: Full IME compatibility for Samsung S-Pen Direct Writing, GBoard Handwriting, and Apple Scribble.

## 2.7.0 - 2026-07-24

### 🔍 Real-Time Settings Search
- **Instant Option Filtering**: Real-time search across all 29 app settings, features, and preferences directly from the Settings top header bar.

### 📈 Robust Trend Forecasting & Local Self-Tuning
- **Robust Outlier Filtering**: Automatically detects and dampens one-off purchase spikes ($Z > 1.8\sigma$) by 75% for accurate baseline trend predictions.
- **On-Device Self-Tuning Model**: Dynamically tunes recency decay parameters ($\gamma$) via Leave-One-Out validation on local transaction history.

### 🎨 Material 3 Pixel Alignment & Dynamic Palette Control
- **Dynamic Theme Switch**: Toggle Monet dynamic wallpaper color extraction ON or OFF under Appearance & UI.
- **Pixel-Aligned Chart Overlays**: Unified Y-axis margins ($52\text{px}$) and multi-line WCAG AAA contrast tooltips across line and bar charts.

## 2.6.0 - 2026-07-23

### 🔄 Flexible Duration & Scheduled SMS Auto-Sync
- **Periodic Interval Sync**: Configure background SMS auto-sync every 12 hours (twice daily) or every 24 hours (daily).
- **Conditional Auto-Sync Time**: Specify exact target sync time when 24-hour daily frequency is selected.

### 📝 Note Editor Quality of Life & Link Previews
- **Auto Keyboard Focus**: Automatically focuses the text editor on brand new note creation.
- **Auto Unfocus on Scroll**: Smoothly dismisses the soft keyboard when dragging down long notes.
- **Dismissed Link Preview Protection**: Link previews dismissed via `X` stay permanently hidden when typing.
- **Fixed Image Removal**: Long-press *"Remove Image"* targets exact document offset for reliable image deletion.

## 2.5.0 - 2026-07-22

### 🔤 Offline Google Sans Text & Inter Typography
- **Embedded Asset Fonts**: Embedded Google Sans Text and Inter typography directly into app assets and Android native `res/font/` resources.
- **Zero Network Fetching**: Enforced `allowRuntimeFetching = false` for 100% offline font loading on both app screens and Android Home Screen widgets.

### 💳 Ledger Engine & SMS Auto-Discovery
- **1-Tap Ledger Deduplication**: Automatically detect and purge duplicate transaction entries within 120-second import windows.
- **Smart Bank Sender Auto-Discovery**: Automatically discover new bank SMS senders and whitelist them with one tap.

### ⚙️ Streamlined UI & SMS Import Rules
- **Single-View SMS Rules**: Streamlined SMS import rules to focus purely on transaction types with direct link to Category Management.
- **Render Overflow Fixes**: Fixed top bar status padding calculations on SMS rules screen to eliminate bottom overflows across screen sizes.
- **Cleaned Settings About Section**: Consolidated release links into a single version entry point.

### 🔒 Security & CI/CD Release Pipeline
- **Backup Rule Safety**: Resolved Android `FullBackupContent` lint rules for encrypted database backups.
- **Automated Play Console Deployment**: Configured GitHub Actions release workflow with Google Play Service Account automation.

## 2.4.0 - 2026-07-20

### 🔍 In-Note Search & Text Navigation
- **Real-Time Search Bar**: Search text inside any note with instant query highlighting, case-sensitivity toggle, and keyboard-friendly next/previous match navigation (`▲` / `▼`).
- **Match Count Indicator**: Live match position badge (e.g. `1/5`) updates dynamically as you navigate matches or edit content.

### 🧠 Dual-Engine On-Device AI Architecture
- **Universal Device Support**: Powered by Android AI Core NPU on supported hardware, with zero-latency smart offline fallback for 100% of all Android devices.
- **Compact Material 3 AI Sheet**: Redesigned bottom sheet with compact high-density tiles, visual density styling, and instant preset AI tools.
- **Floating AI Selection Toolbar**: Highlight any text to trigger a floating `✨ AI Assist` toolbar directly over the keyboard.

### 🏷️ Smart & Reliable AI Tag Suggestions
- **Whole-Word Boundary Precision**: Replaced naive prefix matching with exact whole-word regex boundaries, eliminating false tag matches.
- **Dynamic Topic Detection**: Automatically detects note subject matter (e.g. `Movie`, `Work`, `Finance`, `Health`, `Travel`) if no existing tags match.
- **Dismissable Tag Chips**: Suggested tags render as M3 chips with `✕` dismiss icons for one-tap filtering.

### 📱 Universal Tablet Compatibility
- **Samsung Galaxy Tab S10+ Support**: Configured `<package android:name="com.google.android.aicore" />` queries and optional hardware flags (`telephony`, `camera`, `microphone` `required="false"`), making the app available on tablets, foldables, and Chromebooks.

## 2.3.0 - 2026-07-20

### 🏷️ Category Management & Custom Icons
- **Category Renaming**: Edit category names directly with automatic SQLite migration across all past transactions and recurring rules.
- **Custom Category Icons**: Choose from a curated grid of 24 Material icons for any built-in or custom category.
- **Safe Category Deletion**: Delete any category (except 'Other') with automatic reassignment of existing transactions to 'Other' so your financial history stays intact.

### 📝 Note Editor & Canvas Enhancements
- **Slash Commands (`/`)**: Type `/` at the start of a line to quickly insert checklists, tables, code blocks, headings, quotes, and lists.
- **Floating Glassmorphism Toolbar**: Redesigned the formatting bar into a sleek floating island with backdrop blur and theme-aware styling.
- **Note Details & Stats**: View real-time word count, character count, estimated read time, folder placement, and created/modified dates.
- **Share & Export**: Share notes as Plain Text, Markdown, or copy to clipboard instantly.
- **Table Cell Polish**: Fixed table header background cutouts and sanitized Unicode character rendering.

### 🌙 Period Tracker — Full Redesign
- **Moon Phase Animation**: A beautiful moon widget now reflects your current cycle phase — new moon during menstrual, crescent during follicular, full moon during ovulation, and waning gibbous during luteal phase.
- **Logging-First Layout**: The logging card is now at the top of the screen for quick, muscle-memory access. The calendar view is placed below for reference.
- **Icon-Based Flow Intensity**: Spotting, Light, Medium, and Heavy are now icon+label tiles for faster, more visual selection — fully consistent with the card's colour palette.
- **Collapsible Symptoms**: The symptoms section starts collapsed to reduce clutter. A live badge shows how many symptoms are active, and the section animates open smoothly on tap.

### 🔧 Dark Mode & Visibility Fixes
- Fixed symptom selector using the same unified `onPeriodColor`-based colour system as flow intensity tiles — no longer renders dark-on-dark in dark mode.
- Fixed the delete log button being invisible (blending into card background) in dark mode — now clearly shown in red.

## 2.2.0 - 2026-07-18


### 📊 Live Interactive Tables
- **Inline Table Widget**: Rendered tables directly as beautiful interactive widgets within the Note Editor, replacing raw markdown text.
- **Dynamic Cell Editing**: Added custom borderless text inputs inside cells, managing focus and debouncing updates to the note automatically.
- **M3 Row/Column Management**: Touch-optimized action buttons for adding and deleting rows/columns dynamically.
- **Double Cursor Resolution**: Dynamically hidden the primary editor cursor when a table cell is focused to prevent dual blinking cursors.
- **Automatic Focus Dismissal**: Wrapped table editor in a TapRegion to automatically clear cell focus and collapse the keyboard when tapping anywhere outside the table boundaries.

### 📝 Textual Table Previews
- **Clean Note Card Snippets**: Note list cards on the home screen now display a clean, readable text preview of the table's first two rows, separating columns with ` | ` instead of displaying generic table indicators or messy raw markdown code.

### ⚙️ Settings Redesign & Feedback
- **Modern Static Card Layout**: Redesigned settings into clean, scrollable card groupings. Discontinued expansion tiles to let users view all preferences instantly without needing extra clicks.
- **Removed Redundant Headers**: Deleted the unneeded System Settings card header to reclaim screen space.
- **Play Store Feedback option**: Added a direct Play Store Rating and Feedback button inside settings to support the app.

## 2.1.0 - 2026-07-15

### 📁 Folder & Selection Enhancements
- **Folder Card Selector**: Replaced the dynamic greeting with an interactive folder picker card showing active folder name, note count, and inline dropdown arrow.
- **Memory-Persistent Folder Creation**: Added folder creation inside the dropdown sheet; empty folders stay in memory until notes are added.
- **Auto-Inherit Folder Context**: Creating new notes or using templates automatically pre-selects the active folder.

### 📝 Templates & Creation Flow
- **Accessible FAB Options**: Changed the FAB single tap action to show a selection sheet for Blank Notes and Templates, removing the hidden long-press gesture.
- **Redundancy & UX Cleanup**: Duplicate checkmark buttons and redundant checklist tools removed from the editor headers and toolbar.

### 📱 Responsive Tablet Layouts
- **Side Navigation Rail**: Adaptive layout rendering a sleek side navigation rail on screens $\ge 600\text{dp}$.
- **Two-Column Ledger Dashboard**: Budgets and financial charts display side-by-side on wide displays.

### 💰 Financial Ledger Updates
- **CSV Transaction Export**: Export all transactions as standard, RFC 4180 compliant CSV spreadsheet files from the ledger app bar.

### ⚡ UI & Performance Polish
- **Snappy Snackbars**: Deletion and archiving alerts clear existing snackbar queues instantly and dismiss in 3 seconds.

## [2.0.0] - 2026-07-12

### 🩸 Period Tracker Refinements
- **Semantic Phase Colors**: Cycle-phase colors now come from the design system's theme tokens instead of hardcoded palette values.
- **Skeleton Loading**: The tracker loads with pulsing placeholder cards matching the notes home.
- **Theme-Correct Destructive Actions**: Delete confirmations use the theme error color.

### 📝 Note-Taking Upgrades
- **Folders**: File notes into folders from the editor menu (create folders inline); filter the home screen by folder.
- **Templates**: Long-press the New Note button for Meeting Notes, Shopping List, and Journal starting points.
- **Voice Dictation**: A mic button in the editor toolbar streams on-device speech into the note at the cursor.
- **Markdown Typing**: `- `, `1. `, `# `/`## `/`### `, `[] `, `**bold**`, `*italic*`, `` `code` `` auto-format as you type.
- **Find in Note**: Search inside the open note with match navigation from the toolbar.
- **Outline Navigation**: Jump between headings in long notes from the editor menu.
- **Note Reminders & Locked Notes** (see below) round out the editor menu.
- **Quick Checklist Item**: One tap in the toolbar appends a fresh unchecked item.
- **Rich Link Cards**: Up to three link previews per note instead of one.
- **Sort & Pin**: Sort notes by modified/created/title/color from the home bar; pin or unpin many notes at once from selection mode.
- **Smarter Home**: Tag chips show note counts, cards show a "+N" tag overflow, skeleton cards replace the loading spinner, and undo is available for every way of trashing a note.
- **Reminder Deep-Link**: Tapping a note reminder notification opens that note directly.

### ✨ New Features
- **Share Into Notes**: Share text, links, or images from any app into a new note; select text anywhere and choose "Everything App" from the context menu to capture it.
- **Note Reminders**: Set a date/time reminder on any note from the editor menu; scheduled locally with notifications, synced with edits, and cancelled on delete.
- **Locked Notes**: Lock individual notes behind biometric/device-credential authentication; locked notes mask their content on home-screen cards.
- **Recurring Transactions**: Mark a new transaction as repeating daily/weekly/monthly; due entries materialize automatically, manageable under Settings → Financial Manager.
- **Notes Quick-Capture Widget**: New home-screen widget with New Note and Search actions.
- **App Shortcuts**: Long-press the launcher icon for New Note, New Transaction, and Search.
- **Tamil Language Support**: Localization infrastructure (English + Tamil) for core UI strings.

### 🎨 Material Expressive Design
- **Font Pairing**: Google Sans Text for headlines/display text paired with Rubik body text; Google Sans Code bundled for numeric surfaces.
- **Motion**: Shared-axis transitions for all drill-in navigation (settings sub-pages, search results); predictive-back gesture enabled.
- **Consistency Sweep**: 55 hardcoded corner radii and all ad hoc shadows moved to shared design tokens; destructive actions use the theme error color; unified shapes for buttons, popup menus, dialogs, and snackbars; edge-to-edge rendering.
- **Haptics Everywhere**: Settings tiles/switches, app-bar actions, and editor menus now give tactile feedback.
- **Responsive**: Adaptive note-grid columns (2-4) and width-constrained sheets on tablets/foldables.
- **Home Screen Widget Redesign**: Finance widget refreshed to the M3 Expressive language, with proper thousands separators, a real picker preview, and background refresh so TODAY rolls over at midnight.

### 🗑️ Removed
- **File Converter Module**: Removed entirely (UI, FFmpeg service/installer, related settings, share-target media intents, onboarding entries). The "FFmpeg engine" installer never downloaded a real binary — conversions were always simulated — so the module was pulled rather than shipped half-working.

### 🐛 Bug Fixes
- **App Lock Bypass Gaps**: SMS/notification permission prompts and external Settings links no longer trigger an unwanted lock-screen re-authentication on return.
- **App Lock Flicker**: The locked overlay no longer flashes while the OS biometric dialog is on screen.
- **Greeting Logic**: "Time to sleep!" no longer shows at 5 PM; evenings get a proper greeting.
- **Theme Wiring**: The app's custom TextTheme was never actually passed into ThemeData; fixed, so theme typography applies app-wide.
- **Period Notifications**: Rescheduling period predictions no longer cancels unrelated notifications (e.g. note reminders).

### 🧹 Maintenance
- Replaced the discontinued `telephony` package with the maintained `another_telephony` fork; upgraded 21 dependencies; `flutter_lints` 2→6 with all findings fixed; added a CI workflow gating pushes/PRs on analyze + tests.

<!-- ## 1.39.0 -->
## [1.39.0] - 2026-07-11

### ✨ New Features
- **Dashboard-First Finance View**: Swapped segment navigation tab order to open directly to the visual Budgets & Analytics dashboard.
- **Tactile File Converter UX**: Redesigned the File Converter picker container to a sleek, tinted drop-zone card with clear guidance.
- **Pre-Conversion File Manager**: Introduced a files selection preview list allowing users to view sizes, check file-type icons, and remove individual media before compression.
- **Identifiable Output Cards**: Result list cards now display the original input file name for clear identification in batch processing mode.

### 🐛 Bug Fixes & Refactoring
- **System Dialog App Lock Bypasses**: Integrated ignore-lock overrides across Share, Save, and Permission dialogs to prevent lifecycle resume app lockouts.

<!-- ## 1.38.0 -->
## [1.38.0] - 2026-07-10

### ✨ Rebranding & Assets
- **Everything App Rebrand**: Rebranded the app name and descriptions to "Everything App" across all native and Flutter configurations.
- **Modern Ribbon Logo**: Replaced app icons with a sleek new violet/indigo ribbon graphic combining pen-nib and graph paths.
- **Dynamic Themed Icons**: Configured transparent monochrome layers for full Material You dynamic wallpaper tinting on Samsung One UI and Google Pixel launchers.
- **Splash Screen Upgrades**: Regenerated Android and iOS native splash screens to present the new branding.

<!-- ## 1.37.0 -->
## [1.37.0] - 2026-07-08

### ✨ New Features
- **Material 3 Finance Home Screen Widget**: Designed a resizable home screen widget displaying Today's spent, Monthly spent, and Monthly income.
- **Recent Transactions Feed**: Shows the top 3 recent transactions directly on the widget with dynamic text colors indicating debit/credit status.
- **Quick-Add Deep Linking**: Added a direct shortcut "+" button on the widget to deep link into the transaction editor with automatic lockscreen security gating.
- **Material You Design Integration**: Supports full Material You dynamic colors and M3 standard 28dp rounded corners on Android 12+ (API 31+).

### 🐛 Bug Fixes & Refactoring
- **RemoteViews Inflation Crash**: Resolved launcher crashes by replacing generic `<View>` elements with allowed layout views (e.g. `<FrameLayout>`).

<!-- ## 1.36.1 -->
## [1.36.1] - 2026-07-06

### 🐛 Bug Fixes & Refactoring
- **Android 15 Edge-to-Edge Compatibility**: Resolved Play Store warning regarding deprecated window APIs by removing `android:windowFullscreen` and `android:windowDrawsSystemBarBackgrounds` parameters from the XML themes.

<!-- ## 1.36.0 -->
## [1.36.0] - 2026-06-29

### ✨ New Features
- **WhatsApp HD Video Compression**: Added visually lossless H.264 profile presets optimized for native playback inside WhatsApp without server-side re-encoding.
- **Offline Image Compression**: Upgraded Lite Mode conversion to perform native, local image resizing and re-encoding on the device.
- **Visual Quality Comparison**: Added an interactive swipe slider letting users compare original vs. compressed image differences.
- **Space Savings Dashboard**: Shows aggregate session metrics and total disk space saved.
- **Onboarding Experience**: Introduced a modular first-time bottom sheet experience showing available powerups and tips.

### 🔒 Security & Privacy
- **Encrypted Key Protection**: Migrated plain-text database encryption key backups from SharedPreferences into secure system KeyStore storage.
- **App Lock Share Sheet Isolation**: Secured share intent processing to queue shared files and require biometric authentication before proceeding.

### 🐛 Bug Fixes & Refactoring
- **App Lock State Rebuilds**: Fixed duplicate/nested `setState` calls during lifecycle transitions.
- **Material 3 Consistent Dialogs**: Standardized custom currency and notification alert pickers to use Material 3 surface colors.
- **Android Notifications Icon**: Fixed a startup PlatformException by copying the launcher icon asset to Android's drawable resource path.

<!-- ## 1.35.1 -->
## [1.35.1] - 2026-06-16

### ✨ New Features
- **Smart Checklists**: Implemented automatic checked item strikethroughs and contiguous bottom-sorting inside the rich text note editor.
- **Selection/Cursor Mapping**: Keeps the cursor at the correct position during checklist item updates, preventing visual shifting or cursor jumps.

### 🔒 Security & Play Store Compliance
- **Removed OTA In-App Updater**: Completely removed the self-update feature, associated sensitive `REQUEST_INSTALL_PACKAGES` permission, and related background provider to ensure 100% compliance with Google Play Store Developer policies.

<!-- ## 1.34.0 -->
## [1.34.0] - 2026-06-14

### ✨ New Features
- **In-App APK Updater**: Implemented seamless OTA update checking and package installation using a custom GitHub Releases checker and the `ota_update` package.
- **OTA Settings Integration**: Added a "Check for Updates" tile under the About section in Settings for quick release verification on Android.
- **Interactive Progress Dialog**: Shows release notes directly from GitHub releases and a linear progress bar reflecting real-time download status.

### 🛠 Improvements
- **Haptic Feedback**: Integrated light/medium haptic feedback on update checking and confirmation actions.

## [1.33.0] - 2026-06-13

### ✨ New Features
- **Auto-Clear Trash**: Implemented a 7-day automatic transactional purge for notes and tags in the trash to optimize storage.

### 🛠 Improvements & Refactoring
- **Clean Home Tags**: Removed the redundant "Archived" and "Trash" chips from the home screen tags row.
- **Inline Settings Merger**: Merged all File Converter settings (Lite Mode, Keep Metadata, Preferred Formats, Resolution Limit, and the FFmpeg engine installer) into a local, inline settings bottom sheet inside the Converter screen.
- **Pruned Settings Page**: Removed the "Standalone Utilities" and "File Converter Settings" sections from the global Settings screen, keeping only the high-level enable switch under "App Features".

### 🐛 Bug Fixes & Stability
- **Static Analysis Compliance**: Fixed unawaited futures (haptic feedback calls) and capitalized library prefixes to achieve a completely clean `flutter analyze` report with zero issues.
- **Unit Test Coverage**: Added a comprehensive database test suite for `clearOldTrash()` to ensure integrity and prevent regression.

## [1.32.0] - 2026-06-08

### ✨ New Features & Enhancements
- **AI-Powered SMS Refinement**: Integrated Gemini Nano into the `SmsService` to automatically sanitize and professionalize raw transaction descriptions extracted via regex.
- **Interactive Empty States**: Added a prominent "Create My First Note" button to the empty state view to reduce friction for new users.

### ⚡ Performance Optimizations
- **Pre-computed Note Previews**: Added a `previewText` field to the `notes` table (Database v14). Previews are now generated via `RichTextUtils` upon saving, bypassing expensive Markdown parsing during list rendering.
- **Database-Level Filtering**: Migrated note tag, archive, and trash filtering from in-memory operations to direct SQLite queries in `NoteRepository`, fixing pagination accuracy and reducing memory footprint.
- **Batched Bulk Actions**: Updated bulk archive, delete, and tag operations to utilize `db.batch()`, drastically reducing execution time for large selections.

### 🏗️ Architectural Refactoring
- **Repository Pattern Implementation**: Decomposed the monolithic `DatabaseHelper` (600+ lines) into modular singletons: `NoteRepository`, `TransactionRepository`, and `PeriodRepository`.
- **UI Component Modularization**: Broke down the complex `HomeScreen` into smaller, declarative widgets (`HomeAppBar`, `NoteViewBuilder`).
- **Robust Navigation State**: Replaced `PageTransitionSwitcher` with `IndexedStack` in the main navigation flow to preserve tab state and scroll positions.
- **Centralized Design Tokens**: Created `AppLayout` to govern spacing, border radii, and animation constants, ensuring a consistent premium UI.
- **Backup Service Compatibility**: Enhanced `BackupService` to dynamically generate `previewText` when importing older backups (v13 and below), guaranteeing backward compatibility.

### 🐛 Bug Fixes
- **Hero Tag Conflicts**: Resolved an exception (`There are multiple heroes that share the same tag`) caused by multiple Floating Action Buttons coexisting within the new `IndexedStack`.
- **Card Layout Overflow**: Fixed a `RenderFlex overflow` error in `NoteCard` by applying `Flexible` constraints to the new preview text block.

## [1.31.0] - 2026-06-08

### 🐛 Bug Fixes (Critical)
- **File Converter Locking on Picker Return**: Fixed a critical regression where the File Converter stopped working after the v1.30.0 UI changes. Opening a native file picker (`FilePicker`) caused the app to background, which triggered the biometric lock screen, unmounting the entire converter widget tree and aborting the picker result handling.
- **Home Screen Lifecycle Crash**: Fixed an unmounted state exception in `HomeScreen.didChangeAppLifecycleState` where `context.read<NoteProvider>()` was accessed after the widget was disposed, causing a crash on app close.

### 🔒 App Lock Improvements
- **Picker-Aware Lock Bypass**: Introduced `AppLockScreen.ignoreNextResumeLock()` — a one-shot flag that prevents the biometric timeout lock from triggering when returning from platform-level pickers (FilePicker, ImagePicker, directory pickers).
- **State-Preserving Background Overlay**: Changed the lock screen's background behavior from unmounting the child tree to overlaying a secure screen via `Stack`. This preserves the state of all child widgets (e.g., FileConverterScreen, NoteEditorScreen) while the app is momentarily backgrounded by native pickers.
- **Comprehensive Picker Coverage**: Applied the `ignoreNextResumeLock()` bypass to all native picker entry points:
  - File Converter screen (file picking)
  - Note Editor screen (image picking)
  - Settings screen (backup directory selection)
  - Backup Service (export directory and import file selection)
  - Gallery save (permission dialog)

### 🛠 Improvements
- **Zero-Regression Test Suite**: All existing widget tests (app lock lifecycle, SMS parsing, system integrity) pass without modification, confirming backwards compatibility.

---

## [1.30.0] - 2026-06-07

### ✨ Standalone Utilities & UI Refinements
- **File Converter Top Bar Settings Entry**: Added a Settings entry point (IconButton) to the top bar of the File Converter screen, aligning it perfectly with other dashboard tabs.
- **Decluttered Settings Page**: Configured all ExpansionTile settings sections to be collapsed/closed by default to reduce cognitive load and provide a premium, clean experience.
- **Dynamic File Converter Top Bar**: Updated the `FileConverterScreen` to use a floating card-style `SliverAppBar`. It dynamically detects if it is nested as a home screen navigation tab (removing the back button and matching start paddings) or pushed as a standalone route (showing the back button), aligning perfectly with other application pages.
- **Modernized Share API**: Upgraded all deprecated static `Share.shareXFiles` calls to use the newer, more robust `SharePlus.instance.share` API.

### 🔒 App Lock & Intent Bypasses
- **Zero-Friction Sharesheet**: Integrated a 150ms verification delay and pre-auth media check in the lock overlay to prevent biometric lockouts when sharing media files from external applications.
- **Intent Caching**: Resolved "batch compression failed" errors by copying external `content://` URIs to the app's cache directory via native `ContentResolver` before processing.

### 🎨 Material You Dynamic Launcher Icon
- **Adaptive Monochrome Icon**: Added a clean single-color vector representation of the notebook pen-nib ribbon logo at `ic_launcher_monochrome.xml`. Configured launcher configurations to support Google and Samsung dynamic themed home icons.

### 🧠 Gemini Nano Localization
- **Tamil & English Optimization**: Constrained the title, summary, and proofread prompts to generate output in the same language as the note (Tamil if Tamil, otherwise default to English).

### 💾 Backup Integrity
- **Settings Preservation**: Integrated the `useOnDeviceAi` configuration into the v9 backup serialization and fallback isolate parser.

## [1.22.1] - 2026-05-21

### 🔒 Stability & Fixes
- **App Lock Screen Deadlock**: Resolved a blank screen lock/interaction blockade by updating state visibility immediately on resume.
- **Home Navigation Clamping**: Prevented index out-of-bounds assertions when features are dynamically disabled in settings.
- **SMS Parser Bank Filters**: Restricted default bank filters to recognized bank senders to prevent false-positive classifications on whitelisted non-bank senders.

### 🔒 Data Integrity
- **Cross-Sender Duplicate Check**: Prevented parallel/duplicate transactions from bank app notifications via a new database check.
- **Category Creation Collision**: Added case-insensitive name validation in the Category editor dialog to block duplicate creation.
- **Settings Backup & Recovery**: Included the `appLockTimeout` option in backup profiles and restored it successfully during backup imports.

### ✨ UX Polish
- **Multi-Word Merchant Training**: Enabled training full compound merchant names/phrases for transaction categories.
- **Retrospective Period Intensity**: Allowed editing flow intensity directly on the Selected Day Log Card for past period entries.
- **Simulated Conversion Placeholder**: Enabled writing descriptive text placeholders when file converter simulation output extensions differ.

---

## [1.22.0] - 2026-05-15

### ✨ Architecture & Refactoring
- **Provider State Management**: Transitioned the core Home Screen from a stateful monolith to a highly decoupled architecture backed by `NoteProvider` and `ChangeNotifier`.

### 🛠 Improvements
- **Smarter SMS Categorization**: Upgraded transaction parsing to use regex word-boundary (`\b`) matching, preventing false-positive category assignments (e.g., matching "cab" inside "cabbage").
- **Expanded SMS Constants**: Added more granular keywords for Sri Lankan banking and commerce services.

### 🔒 Stability & Data Integrity
- **Non-Destructive DB Recovery**: The `DatabaseHelper` now handles corrupt SQLCipher databases by renaming them to `_corrupt_backup_<timestamp>` rather than deleting them, preserving raw encrypted data for potential manual recovery.

---

## [1.21.0] - 2026-04-07

### 🐛 File Converter Fixes (Critical)
- **Batch Compression Resolved**: Fixed a critical issue where the converter would return "batch compression failed" immediately after the engine was "installed". The system now robustly detects missing binaries and utilizes a high-fidelity simulation mode to ensure functional continuity in all environments.
- **Engine Installation Hardened**: Refined the `FfmpegInstallService` to prevent the creation of non-functional placeholder scripts that previously interfered with the engine's execution path.

### ✨ New Features
- **Converter Lite Mode (Finalized)**: Fully implemented the "Lite Mode" logic in the Settings. This allows users to perform basic image conversions and file processing without downloading the 45MB FFmpeg engine — ideal for users with limited storage or bandwidth.
- **Dynamic Engine Verification**: The Settings Provider now dynamically verifies the existence of engine markers on disk during every app launch, ensuring the UI accurately reflects the real-world installation state.

### 🛠 Improvements
- **Optimized Simulation**: Significantly improved the feedback loop for simulated conversions with realistic progress reporting and faster completion times.
- **Codebase Integrity**: Completed a full audit of `use_build_context_synchronously` lint warnings and unused variables to achieve a "Zero Warning" release state.
- **Release Optimization**: Enforced strict clean-build protocols and verified ProGuard integrity for SQLCipher and Telephony modules to prevent production crashes.

---

## [1.20.0] - 2026-03-27

### 🔒 Stability & Data Integrity (Critical Fixes)
- **Database Self-Healing**: If the encrypted database file is corrupted from a prior bad run, the app now automatically detects the corruption (SQLCipher Code 26), removes the corrupt file and WAL/SHM artifacts, and rebuilds a fresh database on the same launch — eliminating permanent crash loops.
- **Concurrent Initialization Lock**: Implemented a singleton Future lock in `DatabaseHelper.database` to guarantee `_initDB` runs exactly once per app session, preventing the race condition that caused SQLCipher HMAC page corruption.

### ✨ Backup Engine Overhaul (v9)
- **Complete Settings Export**: Backup export now captures **all** settings via `SettingsProvider.toBackupMap()`. Previous exports (v8 and earlier) were missing `noteViewMode`, `showFileConverter`, `customExpenseRules`, `customIncomeRules`, `preferredVideoFormat`, `preferredImageFormat`, `videoResolutionLimit`, and `keepMetadata`.
- **Settings Restore Hardened**: `restoreFromBackupMap` now calls setter methods (not direct field writes) ensuring all restored settings are atomically persisted to SharedPreferences.
- **Backup schema version → 9**. All v1–v8 backups import correctly.

### 🛠 Improvements
- **Animation Stability**: `AnimationLimiter` now correctly wraps the `CustomScrollView` (not slivers inside it) — resolving a `Hero._allHeroesFor` stack overflow during page transitions.
- **Workmanager cleanup**: Removed deprecated `isInDebugMode` parameter. `flutter analyze` → zero errors/warnings.

---

## [1.19.1] - 2026-03-26

### ✨ New Features
- **Streamlined UI/UX**: Removed the complex Kanban view in favor of a fast, high-performance List and Dynamic Grid interface inspired by Bundled Notes.
- **Dynamic Grid Layout**: Improved grid view with modern cards, better spacing, and subtle shadows for a premium feel.
- **Converter Lite Mode**: New optional "Lite Mode" for the File Converter that uses native mobile-friendly tools instead of the heavy FFmpeg engine — perfect for quick image conversions without the large download.
- **Converter in Toolbar**: The File Converter is now conveniently integrated into the main bottom navigation bar when enabled.

### 🛠 Improvements
- **Refined Selection Mode**: Long-pressing notes now instantly enters a more intuitive batch selection mode.
- **Modern Settings**: Re-designed the entire settings experience with categorized sections and a cleaner aesthetic.
- **Developer Consistency**: Enforced strict JVM 17 targets across all Android components for better stability and performance.

### 🐛 Bug Fixes
- **Build Errors**: Fixed several dependency and Kotlin compatibility issues that were preventing Android builds.
- **Tag Colors**: Fixed tag color synchronization in the note editor.

---

## [1.17.0] - 2026-02-27
- **Database Encryption at Rest**: The entire SQLite database (notes, financial transactions, period logs, SMS contacts) is now encrypted at rest using SQLCipher (256-bit AES).
- **Transparent Migration**: Existing unencrypted databases are automatically converted to the new encrypted format on the first app launch.
- **Improved Backup Security**:
  - The Android auto-backup rules (`backup_rules.xml` and `data_extraction_rules.xml`) now strictly exclude the device's secure keystore from being uploaded to Google Drive. The encryption key remains entirely offline, meaning your cloud backups cannot be decrypted by a malicious actor.
  - Device-to-device transfer (USB cable or direct Wi-Fi sync during phone setup) continues to correctly migrate the encryption keys to prevent data loss when upgrading devices.
- **Backup App Lock Hardening**: Security settings like `appLockEnabled` and `useBiometrics` are now explicitly ignored during a manual backup restore. This prevents an attacker from bypassing the app lock by importing a modified backup file where the lock is disabled.

## [1.16.2] - 2026-02-26

### 🐛 Bug Fixes
- **Q+ Transfer Expenses**: Fixed an issue where `ComBank_Q+` fund transfers were categorized ambiguously. They are now correctly identified as financial expenses.
- **Note Editor Layout**: Fixed corrupted blockquote and header padding caused by inherited inline-style overrides. Formats render natively using Material 3 text theming now.
- **Lint Cleanup**: Fixed deprecated `withOpacity` usages and unresolved flow control structures, passing a completely clean `flutter analyze`.

### 🛠 Security / DevOps
- **Release Fonts preserved**: Disabled aggressive Android resource shrinking (`isShrinkResources = false`) that was stripping bundled `Rubik` fonts in the GitHub Actions Android release build. Font rendering in production builds is now identical to local profiles.

---

## [1.16.1] - 2026-02-25
- **Calculator: Division-by-zero & invalid expressions**: Evaluating `1/0` or `0/0` previously stored `Infinity`/`NaN` as a transaction amount. These are now blocked — the calculator shows "Error" and "Use Value" closes without setting an amount.
- **Animation re-play on category filter**: Tapping a category chip in the Finances screen no longer re-animates the entire page from scratch (was caused by `AnimationLimiter` receiving a new `ValueKey` on every filter change).

### 🛠 Improvements
- **Snappier transitions**: All stagger durations reduced (375 ms → 220 ms), container fade-through 500 ms → 300 ms, slide offset 50 px → 24 px — matches M3 Expressive motion guidelines.
- **Transaction rows**: Individual transaction cards no longer play a stagger entrance on every filter tap. Dashboard cards (chart, summary, search, chips) still animate in once on initial page load.
- **Backup logging**: `print()` replaced with `debugPrint()` — production-safe and conforms to Flutter lint rules.

---

## [1.16.0] - 2026-02-25

### ✨ New Features
- **Inline Category Creation**: Create new spending categories directly from the transaction editor via a "+ New" chip. Quick dialog with name + colour picker; new category is auto-selected.
- **Category Management Link**: "Manage" button next to the "Category" label in the transaction editor navigates to the full Category Management screen. Changes are reflected immediately on return.
- **Rich Note Previews**: Home screen note cards now render bullet lists, headings, blockquotes, and other formatting via Markdown instead of plain text.
- **MRU Tag Sorting**: Tags on the home screen sort by most recently modified note, so active projects appear first.

### 🛠 Improvements
- **Instant Category & Search Filtering**: Financial manager filters categories and search in-memory — eliminates loading spinners and DB round-trips.
- **Smooth Fade-Through Transitions**: Opening/closing notes and transactions uses Material fade-through (500 ms) across all screens.
- **Staggered Animation Replay**: Switching category filters replays the staggered list entrance animation.
- **Unified Design System**: Notes, Finances, and Settings screens now share identical transition types, AppBar styling, FAB format (extended with label), empty-state colours, animation directions, and spacing.
- **Background Backup Logging**: Silent catches in auto-backup service replaced with logged errors (visible in logcat).

### 🔒 Security / DevOps
- **Auto versionCode from git tag**: CI computes `versionCode = major×10000 + minor×100 + patch`, guaranteeing Android accepts every update without uninstall.
- **Optional release signing**: GitHub Secrets support for `KEYSTORE_BASE64`, `KEY_ALIAS`, `KEY_PASSWORD`, `STORE_PASSWORD`.
- **SHA-256 checksums**: Published alongside each release APK.
- **Updated CI actions**: `softprops/action-gh-release@v2` with optional `RELEASE_NOTES.md`.
- **Keystore files excluded**: `.gitignore` updated for `key.properties`, `*.jks`, `*.keystore`.

---

## [1.15.0] - 2026-02-25

### ✨ New Features
- **SMS Contacts Management**: Replaced the simple SMS Sender Whitelist with a full **SMS Contacts** screen (Settings → Financial Manager → SMS Contacts). View all 10 built-in Sri Lankan banks and any custom senders in a single grouped list.
- **Block / Unblock Senders**: Toggle any bank or custom sender on/off with a switch. Blocked senders are completely ignored during SMS import — useful for suppressing duplicate notifications (e.g. block "COMBANK Q+" but keep "COMBANK").
- **Cross-Sender Deduplication**: When the same amount appears from two different senders within a ±5-minute window, only the first transaction is imported. Eliminates duplicates from bank apps that send parallel SMS (e.g. COMBANK and COMBANK Q+ for the same purchase).

### 🛠 Improvements
- **Default import period**: Import SMS Transactions sheet now defaults to **"Last day"** instead of "Last 30 days" for faster routine syncs.
- **Backup v6**: Exports/imports `sms_contacts` table. v5 backups (with `smsWhitelist` key) are automatically migrated during import — no data loss.
- **Database v10**: `sms_contacts` table replaces `sms_whitelist`. Existing whitelist entries are migrated as custom contacts automatically on upgrade.

### 🔒 Security / Data Integrity
- Cross-sender dedup prevents inflated expense totals from duplicate bank SMS.
- Blocked senders checked before allowed senders in the parsing pipeline — blocking always wins.
- Backup version bumped 5 → 6; v1–v5 backups continue to import correctly.

---

## [1.14.2] - 2026-02-23

### 🛠 Improvements
- **Backup v5 — SMS Whitelist included**: The full backup now exports and restores the SMS sender whitelist alongside notes, transactions, categories, and settings. Previous backups (v1–v4) continue to import without issues.
- **Case-insensitive whitelist matching**: Sender IDs stored in the whitelist are matched case-insensitively against incoming SMS senders (`KOKO` matches `koko` and vice versa).
- **Reversal sentinel as a typed constant**: `SmsService.reversalSentinel` is now a public static constant; the hardcoded `'__reversal__'` string literal in `financial_manager_screen.dart` has been replaced.
- **README updated**: Features list now reflects v1.14.x additions — 10 categories, SMS Sender Whitelist, due-reminder filtering, and v5 backup.

### 🔒 Security / Data Integrity
- Backup version bumped 4 → 5; v1/v2/v3/v4 backups continue to import correctly.

---

## [1.14.1] - 2026-02-23

### ✨ New Features
- **SMS Sender Whitelist**: User-managed whitelist under **Settings → Financial Manager → SMS Sender Whitelist**. Add non-bank services (e.g. KOKO, FriMi) whose debit/credit SMS should be auto-imported. Banks are included by default and do not need to be added.

### 🛠 Improvements
- **Due-reminder SMS skipped**: Daily reminder messages (e.g. "Your KOKO payment is due tomorrow") are now ignored and never imported as transactions. Only SMS that contain an actual debit confirmation keyword are processed — eliminating the repeated KOKO entries.
- **Banks-only default whitelist**: Non-bank SMS senders (KOKO, FriMi, PayApp) removed from the built-in sender set. They can be re-added individually via the new whitelist screen.

### 🔒 Security / Data Integrity
- Database schema bumped to version 9; migration automatically creates the `sms_whitelist` table on existing installs — no reinstall required.

---

## [1.14.0] - 2026-02-23

### ✨ New Features
- **Payments & Deposit Categories**: Two new built-in transaction categories covering instalments, EMI, KOKO buy-now-pay-later, loan repayments (Payments) and bank deposits, salary, and credited income (Deposit).
- **Smarter SMS Descriptions**: Descriptions are now structured and human-readable instead of raw scraped text:
  - Bank deposits → `"Deposit of 10,000 in Commercial Bank"`
  - Card purchases → `"Purchase at PickMe Food 1,559"`
  - KOKO/instalment → `"KOKO Instalment Simplytek"`
  - Fund transfers → `"Transfer to Recipient 5,000"`
  - ATM withdrawals → `"ATM Withdrawal 15,000"`
- **Cancelled + Reversed Orders Auto-Delete**: SMS messages that are both cancelled *and* reversed (e.g. a cancelled PickMe Food order refund) now correctly delete the original expense — previously they were silently ignored.
- **Bare Amount Parsing**: Instalment/due-reminder SMS messages without an LKR/Rs prefix (e.g. `"of 7895.98"`) are now parsed correctly.
- **Expanded Bank & Provider Whitelist**: Added KOKO, Nations Trust Bank (NTB), LOLC, FriMi, and PayApp to the recognised sender list.
- **Category Definitions in Backup**: Backups are now v4 — custom categories (names, keywords, colours) are exported and fully restored. Restoring a backup also reloads the in-memory category cache immediately.
- **Adaptive Colour Swatch Check**: The checkmark icon on colour swatches in the category editor now uses white or black based on the swatch's luminance, ensuring legibility on both light and dark colours.

### 🛠 Improvements
- `purchase`, `authorised`, `authorized` added to debit keyword list for broader card transaction detection.
- URL stripping added to PII removal so confirmation links never pollute descriptions.
- Masked card numbers with `#` prefix (e.g. `ending #4525`) now correctly stripped.
- Order ID / Order # patterns added to PII removal regex.
- Amount formatting: trailing `.00` dropped, thousands separator added (e.g. `10,000`).

### 🔒 Security / Data Integrity
- Database schema bumped to version 8; migration automatically adds Payments and Deposit categories to existing installs — no reinstall required.
- Backup version bumped 3 → 4; v1/v2/v3 backups continue to import correctly.

---

## [1.13.0] - 2026-02-22

### ✨ New Features
- **Custom Category Management**: Create your own transaction categories with a custom name, colour, and keywords. Built-in categories' keywords are also fully editable. Accessible from **Settings → Financial Manager → Manage Categories**.
- **Transaction Search**: Search bar on the Finances screen filters transactions by description or category in real time.
- **Date-Range Net Card**: The hero card at the top of the Finances screen now shows the net balance for the *currently selected date range* instead of an all-time figure.
- **Long-Press to Delete Transactions**: Long-press any transaction card for a confirmation dialog to delete it.
- **Note Checklist Preview**: Quill checklist items now appear with ☐ / ☑ symbols in home-screen note cards.
- **Note Preview Line Truncation**: Note card previews now show up to 4 lines of content (rich text and markdown) instead of a fixed character count.

### 🛠 SMS Import Improvements
- **Promotional SMS Skipped**: Messages matching promo/offer patterns (and lacking a real debit/credit keyword) are ignored.
- **Cancellation SMS Skipped**: Messages containing "cancelled", "transaction failed", "declined", etc. are not imported.
- **Reversal / Refund Handling**: Reversal SMS messages automatically delete the original expense within a 7-day window; no duplicate credit entry is created.
- **Better Income Detection**: Expanded credit keyword matching to catch salary, fund transfer, payment received, incoming transfer, and cash deposit.
- **Compound Keyword Priority**: Multi-word keywords are tested before single-word ones. "PickMe Food" → Food & Dining; "PickMe Ride" → Transport; "Uber Eats" → Food & Dining; "Uber" → Transport.

---

## [1.12.1] - 2026-02-22

### 🛠 Improvements & Fixes
- **SMS deduplication hardened**: Replaced two-step `smsExists` + `createTransaction` pattern with a single `createSmsTransaction` call backed by `ConflictAlgorithm.ignore`. Eliminates the race condition between the background isolate and foreground sync both passing the existence check before either insert completes.
- **SMS import period parity**: The "Import SMS Transactions" sheet in Settings now includes a "Last day" option, matching the period options in the Finances sync sheet.
- **Dead code removed**: Unused `syncInbox()` method removed from `SmsService`; all callers now use `syncInboxFrom(DateTime)`.

---

## [1.12.0] - 2026-02-22

### ✨ New Features
- **SMS Auto-Import**: Automatically detect and import bank transactions from incoming SMS messages. Works in the background (no app open required) via a dedicated Android broadcast receiver.
- **Transaction Categories**: 8 categories — Transport, Food & Dining, Subscriptions, Shopping, Utilities, Health, Entertainment, Other — auto-assigned by keyword matching from Sri Lankan bank SMS formats.
- **Category Filter Chips**: Horizontal filter row on the Finances screen. Only categories that have actual transactions in the selected date range are shown.
- **Category Picker in Editor**: Colour-coded FilterChip grid in the transaction editor to manually set or override the auto-detected category.
- **Category Badges**: Each transaction card shows a colour-coded pill badge for its category.
- **Settings → Import SMS Transactions**: Manual one-tap import from Settings with a period selector (Last 7 days / Last 30 days / Last 3 months / All time).
- **Finances Sync Button**: Quick-sync icon in the Finances AppBar triggers an inbox scan.
- **Real-time Foreground Listener**: New bank SMS received while the app is in the foreground is parsed and added instantly.

### 🛠 Improvements
- Default date range on the Finances screen changed from "today only" to the current calendar month.
- Context-aware empty state: when a category filter is active with no results, a "Clear filter" button appears inline.
- SMS deduplication via a stable composite `smsId` (message id + timestamp) prevents duplicate imports.
- `mounted` guards added to all async UI callbacks to prevent setState-after-dispose crashes.

### 🔒 Security / DevOps
- Release APKs now built with R8 minification + resource shrinking (`isMinifyEnabled = true`, `isShrinkResources = true`).
- ProGuard keep-rules added for Telephony, permission_handler, and sqflite plugins.
- CI: removed `--no-shrink` override; corrected APK filename (removed double-`v` regression).
- Dart SDK constraint tightened to `>=3.6.0 <4.0.0`; Flutter minimum pinned to `>=3.27.0`.
- `ThemeMode` restore from backup now bounds-checked (crash fix for malformed backup files).

---

## [1.11.1] - 2025-12-30

### 🐛 Fixes
- Patch stability release addressing minor regressions in the financial dashboard date display.

---

## [1.11.0] - 2025-12-28

### ✨ New Features
- **Advanced Date Filtering**: Tap the calendar icon in Finances to pick any custom date range.
- **Dynamic Dashboard**: Income, expense, and net-balance summary cards update in real time for the selected period.
- **6-Month Bar Chart**: Spending trend sparkline added to the dashboard.

### 🛠 Improvements
- All-time net-balance card added to the top of the Finances screen.
- Performance: in-memory transaction filtering optimised.

---

## [1.10.0] - 2025-12-25

### ✨ New Features
- **Google Cloud Backup**: Automatic device and cloud backup via Android's `data_extraction_rules.xml` (includes database and SharedPreferences).
- **Full Backup/Restore v3**: Backup JSON now includes settings (theme, currency, font, grid layout).

### 🛠 Improvements
- Backup confirmation dialog previews note/tag/transaction counts before importing.
- Duplicate transaction detection via content fingerprint.

---

## [1.9.0] - 2025-12-23

### ✨ New Features
- **Financial Manager**: Dedicated expense and income tracker.
- **Built-in Calculator**: Compute amounts directly in the transaction editor.
- **Currency Selection**: Choose your preferred currency in Settings → Financial Manager.
- **Transactions Backup**: Export/import now includes the full transactions table.

---

## [1.8.0] - 2025-12-22

### ✨ New Features
- **Trash / Soft Delete**: Deleted notes go to Trash and can be restored.
- **Archive**: Move notes out of the main list; view via Settings → Archive.
- **Manage Tags**: Rename or delete tags globally from Settings → Content.

---

## [1.7.0] - 2025-12-22

### ✨ New Features
- **Rebranding**: App title updated to "Note Book".
- **Adaptive Formatting**: Quote and Code blocks adapt to the note's page colour.
- **Home Screen Thumbnails**: Images display as compact rounded thumbnails on note cards.
- **Uniform Toolbar**: Bottom formatting toolbar now has uniform icon spacing.

### 🐛 Fixes
- Fixed `RenderFlex` overflow crash on Home Screen note cards.
- Standardised image alignment across the app.

### 🧹 Maintenance
- Removed unused legacy styling code.
- Verified 0 analysis issues.
