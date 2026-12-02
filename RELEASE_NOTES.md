
### 🌟 What's New
- **Hardened Security & P2P Sync**: Upgraded AES-256-CBC encryption to Encrypt-then-MAC (HMAC-SHA256), tightened SQLCipher/SQLite concurrency and crash-safe WAL snapshots, and improved P2P peer discovery and merge resilience.
- **Upgraded Home Widgets & 8 Languages**: Improved Android Material You widget responsiveness, instant quick-add reliability, Android 16 AppFunctions integration, and complete 8-locale parity across all widgets and app metadata.
- **Universal Shortcuts & iOS Readiness**: Added `Ctrl/Cmd + K` (Search) and `Ctrl/Cmd + E` (New Expense) keyboard shortcuts, iPad-safe share anchors, and full iOS WidgetKit / AppIntents / Shortcuts readiness.

### 🚀 Improvements
- **Polished M3 Expressive UI & Accessibility**: Improved `AppSnackBar` contrast on inverse surfaces, preserved `IconTheme` colors in `ExpressiveFloatingToolbar`, added RTL sinusoidal track painting to `ExpressiveWavySlider`, added `Semantics` to `ExpressiveWavyLinearProgress`, and enforced 48×48dp touch targets in `ClarityMosaicStrip`.
- **Settings & Onboarding Polish**: Expanded `SettingsSearchIndex`, fixed Security Settings module-lock controls, added QR pairing progress feedback and 5-provider refresh during onboarding, and restored `PopScope` back navigation.

### 🐛 Fixes
- **Reliability, Finance & Note Editor Fixes**: Preserved recurring rule propagation and dual-account routing, clamped Unicode search highlight indices, guarded `SmsService` cleanly across platforms, and fixed notification currency symbol resolution.

