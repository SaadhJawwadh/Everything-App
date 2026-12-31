import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_card.dart';
import '../../../../core/ui/app_chip.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../core/ui/expressive_sliver_app_bar.dart';
import '../../../../core/ui/expressive_wavy_progress.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../screens/app_lock_screen.dart';
import '../../../../widgets/settings_widgets.dart';
import '../../../settings/providers/settings_provider.dart';
import '../../data/voice_model_catalog.dart';
import '../../providers/voice_dictation_provider.dart';
import '../../services/voice_system_bridge.dart';
import '../widgets/voice_dictation_bar.dart';

class VoiceSettingsScreen extends StatefulWidget {
  final String? highlightSettingId;

  const VoiceSettingsScreen({super.key, this.highlightSettingId});

  @override
  State<VoiceSettingsScreen> createState() => _VoiceSettingsScreenState();
}

class _VoiceSettingsScreenState extends State<VoiceSettingsScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _draftLanguages = {};
  bool _includeParagrapher = true;
  bool _includeAutoDetect = false;
  bool _showAllLanguages = false;
  String _searchQuery = '';
  bool _initializedDraft = false;
  SystemVoiceStatus _systemStatus = const SystemVoiceStatus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      final voice = context.read<VoiceDictationProvider>();
      voice.refreshStorageState(settings: settings);
      _seedDraft(settings);
      _refreshSystemStatus();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshSystemStatus();
    }
  }

  Future<void> _refreshSystemStatus() async {
    final status = await VoiceSystemBridge.getStatus();
    if (!mounted) return;
    setState(() => _systemStatus = status);
  }

  void _seedDraft(SettingsProvider settings) {
    if (_initializedDraft) return;
    _initializedDraft = true;
    setState(() {
      if (settings.selectedVoiceLanguages.isNotEmpty) {
        _draftLanguages.addAll(settings.selectedVoiceLanguages);
      } else {
        final appLocale = settings.currentLocale?.languageCode;
        final matched = appLocale != null
            ? VoiceModelCatalog.languageByCode(appLocale)
            : null;
        _draftLanguages.add(matched?.code ?? 'en');
      }
      _includeParagrapher = settings.voiceAutoParagraph;
      _includeAutoDetect =
          settings.voiceAutoDetectLanguage && _draftLanguages.length >= 2;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    if (mb < 1.0) {
      final kb = (bytes / 1024).round();
      return '$kb KB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }

  void _toggleLanguage(String code) {
    AppHaptics.selectionClick();
    setState(() {
      if (_draftLanguages.contains(code)) {
        _draftLanguages.remove(code);
        if (_draftLanguages.length < 2) {
          _includeAutoDetect = false;
        }
      } else {
        _draftLanguages.add(code);
        if (_draftLanguages.length >= 2) {
          _includeAutoDetect = true;
        }
      }
    });
  }

  Future<void> _onDownloadAndEnable(
    BuildContext context,
    SettingsProvider settings,
    VoiceDictationProvider voice,
  ) async {
    AppHaptics.mediumImpact();
    final ok = await voice.downloadForLanguages(
      languages: _draftLanguages,
      includeParagrapher: _includeParagrapher,
      includeAutoDetect: _includeAutoDetect && _draftLanguages.length >= 2,
      settings: settings,
    );
    if (!context.mounted) return;
    if (ok) {
      AppSnackBar.show(
        context,
        message: 'Offline Voice Input is ready to use.',
        icon: Icons.check_circle_rounded,
      );
    } else if (voice.downloadError != null) {
      AppSnackBar.show(
        context,
        message: voice.downloadError!,
        icon: Icons.error_outline_rounded,
      );
    }
  }

  Future<void> _toggleFloatingBubble(
    BuildContext context,
    SettingsProvider settings,
    VoiceDictationProvider voice,
    bool enabled,
  ) async {
    if (!enabled) {
      await VoiceSystemBridge.stopFloatingBubble();
      await settings.setVoiceFloatingBubbleEnabled(false);
      await voice.syncNativeConfig(settings: settings);
      await _refreshSystemStatus();
      return;
    }

    if (!voice.hasRequiredPacks) {
      AppSnackBar.show(
        context,
        message: 'Download at least one voice language pack first.',
        icon: Icons.download_outlined,
      );
      return;
    }

    var micGranted = await Permission.microphone.status.isGranted;
    if (!micGranted) {
      final req = await Permission.microphone.request();
      micGranted = req.isGranted;
    }
    if (!micGranted) {
      if (!context.mounted) return;
      AppSnackBar.show(
        context,
        message: 'Microphone permission is needed for the floating voice bubble.',
        icon: Icons.mic_off_outlined,
      );
      return;
    }

    final status = await VoiceSystemBridge.getStatus();
    if (!status.canDrawOverlays) {
      if (!context.mounted) return;
      final confirmed = await AppDialog.showConfirm(
        context: context,
        title: 'Allow Floating Voice Bubble?',
        message:
            'Shows a draggable offline mic button over other apps so you can dictate anywhere. It never reads your screen or passwords.',
        confirmLabel: 'Allow Overlay',
      );
      if (confirmed != true || !context.mounted) return;
      AppLockScreen.ignoreNextResumeLock();
      await VoiceSystemBridge.requestOverlayPermission();
      return;
    }

    await voice.syncNativeConfig(settings: settings);
    final started = await VoiceSystemBridge.startFloatingBubble();
    if (!context.mounted) return;
    if (started) {
      await settings.setVoiceFloatingBubbleEnabled(true);
      await voice.syncNativeConfig(settings: settings);
      if (!context.mounted) return;
      AppSnackBar.show(
        context,
        message: 'Floating voice bubble started.',
        icon: Icons.check_circle_rounded,
      );
    } else {
      AppSnackBar.show(
        context,
        message: 'Could not start floating bubble. Check overlay permission.',
        icon: Icons.error_outline_rounded,
      );
    }
    await _refreshSystemStatus();
  }

  Future<void> _confirmDeletePack(
    BuildContext context,
    SettingsProvider settings,
    VoiceDictationProvider voice,
    VoiceModelPack pack,
  ) async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete voice pack?',
      message:
          'Remove ${pack.id} from this device to free storage. You can download it again anytime.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    AppHaptics.mediumImpact();
    await voice.removePack(pack.id, settings: settings);
  }

  Future<void> _confirmDeleteAll(
    BuildContext context,
    SettingsProvider settings,
    VoiceDictationProvider voice,
  ) async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete all offline voice data?',
      message:
          'Removes all downloaded language packs (${_formatBytes(voice.diskUsageBytes)}) and turns off Offline Voice Input.',
      confirmLabel: 'Delete All',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    AppHaptics.heavyImpact();
    await voice.removeAllPacks(settings: settings);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = math.max(
      AppLayout.spaceXL,
      (screenWidth - AppLayout.maxContentWidth) / 2,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Consumer2<SettingsProvider, VoiceDictationProvider>(
        builder: (context, settings, voice, _) {
          if (!_initializedDraft) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _seedDraft(settings);
            });
          }

          final installedIds = voice.installedPackIds;
          final plan = VoiceModelCatalog.resolveDownloadPlan(
            selectedLanguages: _draftLanguages,
            installedPackIds: installedIds,
            includeParagrapher: _includeParagrapher,
            includeAutoDetect:
                _includeAutoDetect && _draftLanguages.length >= 2,
          );

          final selectedPackIds = _draftLanguages
              .map((c) => VoiceModelCatalog.languageByCode(c)?.packId)
              .whereType<String>()
              .toSet();

          final visibleLanguages = _searchQuery.trim().isNotEmpty
              ? VoiceModelCatalog.searchLanguages(_searchQuery)
              : (_showAllLanguages
                  ? VoiceModelCatalog.languages
                  : VoiceModelCatalog.featuredLanguages());

          final installedPacks = VoiceModelCatalog.packs
              .where((p) => installedIds.contains(p.id))
              .toList(growable: false);

          final installedLangCount = voice.installedLanguages(settings).length;
          final isActive = settings.isVoiceInputActive;

          final heroBg = isActive
              ? colorScheme.primaryContainer.withValues(alpha: isDark ? 0.22 : 0.52)
              : colorScheme.surfaceContainerHigh;
          final heroBorder = isActive
              ? colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.45)
              : colorScheme.outlineVariant.withValues(alpha: 0.35);

          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const BouncingScrollPhysics(),
            slivers: [
              ExpressiveSliverAppBar(
                titleText: l10n?.voiceOfflineTitle ?? 'Offline Voice Input',
                showBackButton: true,
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  AppLayout.spaceL,
                  horizontalPad,
                  AppLayout.bottomScrollClearance(context, hasFab: false),
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Hero Status Card
                    Container(
                      padding: AppLayout.paddingAllL,
                      decoration: BoxDecoration(
                        color: heroBg,
                        borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
                        border: Border.all(color: heroBorder, width: 1.2),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? colorScheme.primary
                                  : colorScheme.surfaceContainerHighest,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isActive
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              color: isActive
                                  ? colorScheme.onPrimary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: AppLayout.spaceL),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isActive
                                      ? 'Offline Voice Ready'
                                      : (voice.hasRequiredPacks
                                          ? 'Voice Packs Installed'
                                          : 'Optional Offline Module'),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: AppLayout.spaceXS),
                                Text(
                                  voice.hasRequiredPacks
                                      ? '$installedLangCount language${installedLangCount == 1 ? '' : 's'} · ${_formatBytes(voice.diskUsageBytes)} · On-device only'
                                      : 'Pick languages below to download TinyASR packs. Audio never leaves your device.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppLayout.spaceXL),

                    // Master Module Toggle
                    SettingsSection(
                      title: 'Module Status',
                      icon: Icons.toggle_on_outlined,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsSwitchTile(
                          icon: Icons.mic_none_rounded,
                          iconColor: colorScheme.primary,
                          title: l10n?.voiceEnableToggle ?? 'Enable Offline Voice Input',
                          subtitle: voice.hasRequiredPacks
                              ? 'Shows mic dictation in Notes and quick-fill in Finances'
                              : 'Download at least one language pack below first',
                          isHighlighted:
                              widget.highlightSettingId == 'offline_voice_input',
                          value: settings.voiceInputEnabled &&
                              voice.hasRequiredPacks,
                          onChanged: (enabled) async {
                            if (enabled && !voice.hasRequiredPacks) {
                              AppSnackBar.show(
                                context,
                                message:
                                    'Select your languages and download a pack below first.',
                                icon: Icons.download_outlined,
                              );
                              return;
                            }
                            await settings.setVoiceInputEnabled(enabled);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceXL),

                    // Step 1: Language-First Picker
                    SettingsSection(
                      title: l10n?.voicePickLanguages ??
                          'Step 1 · Choose Your Languages',
                      icon: Icons.translate_rounded,
                      accentColor: colorScheme.tertiary,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppLayout.spaceL,
                            AppLayout.spaceM,
                            AppLayout.spaceL,
                            AppLayout.spaceS,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(1000),
                            ),
                            child: TextField(
                              key: const ValueKey('voice_language_search_field'),
                              controller: _searchController,
                              onChanged: (v) => setState(() => _searchQuery = v),
                              decoration: InputDecoration(
                                filled: false,
                                fillColor: Colors.transparent,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                hintText: 'Search 70+ languages...',
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded),
                                        tooltip: 'Clear search',
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: AppLayout.spaceL,
                                  vertical: AppLayout.spaceM,
                                ),
                              ),
                            ),
                          ),
                        ),
                        ...visibleLanguages.map((lang) {
                          final isSelected = _draftLanguages.contains(lang.code);
                          final pack = VoiceModelCatalog.packById(lang.packId);
                          final isInstalled = installedIds.contains(lang.packId);
                          final isSharedSelected =
                              !isSelected && selectedPackIds.contains(lang.packId);

                          String badgeLabel;
                          if (isInstalled) {
                            badgeLabel = 'Installed';
                          } else if (isSharedSelected) {
                            badgeLabel = 'Shared';
                          } else if (pack != null) {
                            badgeLabel = '${pack.compressedMb.toStringAsFixed(0)} MB';
                          } else {
                            badgeLabel = '';
                          }

                          return Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              key: ValueKey('voice_lang_${lang.code}'),
                              value: isSelected,
                              onChanged: voice.isDownloading
                                  ? null
                                  : (_) => _toggleLanguage(lang.code),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: AppLayout.spaceL,
                                vertical: 2,
                              ),
                              title: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      lang.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyLarge?.copyWith(
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppLayout.spaceS),
                                  if (badgeLabel.isNotEmpty)
                                    AppChip(
                                      label: badgeLabel,
                                      isSelected: isInstalled || isSharedSelected,
                                      onTap: voice.isDownloading
                                          ? null
                                          : () => _toggleLanguage(lang.code),
                                    ),
                                ],
                              ),
                              subtitle: Text(
                                lang.nativeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          );
                        }),
                        if (_searchQuery.trim().isEmpty)
                          Material(
                            color: Colors.transparent,
                            child: ListTile(
                              leading: Icon(
                                _showAllLanguages
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                color: colorScheme.primary,
                              ),
                              title: Text(
                                _showAllLanguages
                                    ? 'Show featured languages only'
                                    : 'Show all ${VoiceModelCatalog.languages.length} languages',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colorScheme.primary,
                                ),
                              ),
                              onTap: () {
                                AppHaptics.selectionClick();
                                setState(
                                  () => _showAllLanguages = !_showAllLanguages,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceL),

                    // Optional Helper Models & Download Plan Summary Card
                    AppCard.tonal(
                      color: colorScheme.surfaceContainerHigh,
                      padding: AppLayout.paddingAllL,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Download Summary',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppLayout.spaceS),
                          Text(
                            _draftLanguages.isEmpty
                                ? 'Select at least one language above to preview your download size.'
                                : '${_draftLanguages.length} language${_draftLanguages.length == 1 ? '' : 's'} · '
                                    '${plan.packsToDownload.length} pack${plan.packsToDownload.length == 1 ? '' : 's'} to download · '
                                    '${plan.needsDownload ? _formatBytes(plan.totalDownloadBytes) : 'All selected packs installed'}',
                            key: const ValueKey('voice_download_summary_text'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppLayout.spaceM),
                          Material(
                            color: Colors.transparent,
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text('Smart Punctuation & Paragraphs'),
                              subtitle: const Text('tinypar formatter (~0.7 MB)'),
                              value: _includeParagrapher,
                              onChanged: voice.isDownloading
                                  ? null
                                  : (v) => setState(() => _includeParagrapher = v),
                            ),
                          ),
                          if (_draftLanguages.length >= 2)
                            Material(
                              color: Colors.transparent,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: const Text('Auto Language Detection'),
                                subtitle: const Text(
                                  'tinylid detects which selected language you speak (~3.9 MB)',
                                ),
                                value: _includeAutoDetect,
                                onChanged: voice.isDownloading
                                    ? null
                                    : (v) => setState(() => _includeAutoDetect = v),
                              ),
                            ),
                          const SizedBox(height: AppLayout.spaceM),
                          if (voice.isDownloading) ...[
                            Text(
                              voice.downloadingLabel ?? 'Downloading...',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: AppLayout.spaceS),
                            ExpressiveWavyLinearProgress(
                              value: voice.downloadProgress,
                              semanticLabel: 'Downloading offline voice packs',
                            ),
                            const SizedBox(height: AppLayout.spaceM),
                            OutlinedButton.icon(
                              onPressed: voice.cancelDownload,
                              icon: const Icon(Icons.close_rounded),
                              label: const Text('Cancel Download'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ] else ...[
                            FilledButton.icon(
                              key: const ValueKey('voice_download_enable_button'),
                              onPressed: _draftLanguages.isEmpty
                                  ? null
                                  : () => _onDownloadAndEnable(
                                        context,
                                        settings,
                                        voice,
                                      ),
                              icon: Icon(
                                plan.needsDownload
                                    ? Icons.download_rounded
                                    : Icons.check_rounded,
                              ),
                              label: Text(
                                plan.needsDownload
                                    ? 'Download & Enable (${_formatBytes(plan.totalDownloadBytes)})'
                                    : 'Save Languages & Enable',
                              ),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ],
                          if (voice.downloadError != null) ...[
                            const SizedBox(height: AppLayout.spaceS),
                            Text(
                              voice.downloadError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppLayout.spaceXL),

                    // Use Across Other Apps (Play-Store-Safe Voice Keyboard + Floating Bubble)
                    SettingsSection(
                      title: 'Use Across Other Apps',
                      icon: Icons.open_in_new_rounded,
                      accentColor: colorScheme.primary,
                      children: [
                        SettingsSwitchTile(
                          icon: Icons.auto_fix_high_rounded,
                          iconColor: colorScheme.primary,
                          title: 'Filler-Word Cleanup',
                          subtitle: 'Removes "um", "uh", and repeated words',
                          value: settings.voiceFillerCleanup,
                          onChanged: (enabled) async {
                            await settings.setVoiceFillerCleanup(enabled);
                            await voice.syncNativeConfig(settings: settings);
                          },
                        ),
                        SettingsTile(
                          icon: Icons.keyboard_voice_outlined,
                          iconColor: colorScheme.tertiary,
                          title: 'Voice Keyboard',
                          subtitle: _systemStatus.isImeSelected
                              ? 'Active system voice keyboard'
                              : (_systemStatus.isImeEnabled
                                  ? 'Enabled · Tap to switch in other apps'
                                  : 'Official Android voice keyboard'),
                          valueBadge: _systemStatus.isImeSelected
                              ? 'Active'
                              : (_systemStatus.isImeEnabled ? 'Enabled' : 'Setup'),
                          isHighlighted:
                              widget.highlightSettingId == 'system_voice_keyboard',
                          showArrow: true,
                          onTap: () async {
                            AppHaptics.selectionClick();
                            await voice.syncNativeConfig(settings: settings);
                            if (_systemStatus.isImeEnabled) {
                              await VoiceSystemBridge.showImePicker();
                            } else {
                              AppLockScreen.ignoreNextResumeLock();
                              await VoiceSystemBridge.openImeSettings();
                            }
                          },
                        ),
                        SettingsSwitchTile(
                          icon: Icons.bubble_chart_outlined,
                          iconColor: colorScheme.secondary,
                          title: 'Floating Voice Bubble',
                          subtitle: _systemStatus.isBubbleRunning
                              ? 'Running over other apps · Copy or save notes in 1 tap'
                              : 'Draggable mic button over other apps (also in Quick Settings)',
                          isHighlighted:
                              widget.highlightSettingId == 'floating_voice_bubble',
                          value: _systemStatus.isBubbleRunning,
                          onChanged: (enabled) => _toggleFloatingBubble(
                            context,
                            settings,
                            voice,
                            enabled,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppLayout.spaceXL),

                    // Installed Packs Storage Manager
                    if (installedPacks.isNotEmpty) ...[
                      SettingsSection(
                        title: 'Installed Packs (${_formatBytes(voice.diskUsageBytes)})',
                        icon: Icons.storage_rounded,
                        accentColor: colorScheme.secondary,
                        children: [
                          ...installedPacks.map((pack) {
                            final title = switch (pack.kind) {
                              VoicePackKind.asr => pack.languageCodes.join(', ').toUpperCase(),
                              VoicePackKind.vad => 'Voice Activity Detector (Silero)',
                              VoicePackKind.paragrapher => 'Paragraph Formatter (tinypar)',
                              VoicePackKind.lid => 'Language Detector (tinylid)',
                            };
                            return SettingsTile(
                              icon: pack.kind == VoicePackKind.asr
                                  ? Icons.record_voice_over_outlined
                                  : Icons.extension_outlined,
                              iconColor: colorScheme.secondary,
                              title: title,
                              subtitle: '${pack.localFileName} · ~${_formatBytes(pack.estimatedInstalledBytes)}',
                              trailing: IconButton(
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: colorScheme.error,
                                ),
                                tooltip: 'Delete pack',
                                onPressed: () => _confirmDeletePack(
                                  context,
                                  settings,
                                  voice,
                                  pack,
                                ),
                              ),
                            );
                          }),
                          SettingsTile(
                            icon: Icons.delete_sweep_outlined,
                            iconColor: colorScheme.error,
                            title: 'Delete All Voice Data',
                            subtitle: 'Free all offline voice storage on this device',
                            onTap: () => _confirmDeleteAll(
                              context,
                              settings,
                              voice,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppLayout.spaceXL),
                    ],

                    // Quick Offline Mic Test Card
                    if (isActive) ...[
                      AppCard(
                        padding: AppLayout.paddingAllL,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Test Offline Microphone',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: AppLayout.spaceS),
                            if (voice.isDictating)
                              VoiceDictationBar(
                                status: voice.status,
                                audioLevel: voice.audioLevel,
                                transcript: voice.fullText,
                                activeLanguage: voice.detectedLanguage ??
                                    settings.activeVoiceLanguage,
                                installedLanguages:
                                    voice.installedLanguages(settings),
                                onSelectLanguage: (code) async {
                                  await settings.setActiveVoiceLanguage(code);
                                },
                                onCancel: () => voice.cancelDictation(),
                                onDone: () => voice.stopAndFinalize(),
                              )
                            else ...[
                              if (voice.fullText.isNotEmpty) ...[
                                Container(
                                  padding: AppLayout.paddingAllM,
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(
                                      AppLayout.radiusM,
                                    ),
                                  ),
                                  child: Text(
                                    voice.fullText,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                                const SizedBox(height: AppLayout.spaceM),
                              ],
                              FilledButton.tonalIcon(
                                onPressed: () => voice.startDictation(
                                  settings: settings,
                                ),
                                icon: const Icon(Icons.mic_rounded),
                                label: const Text('Start Mic Test'),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: const StadiumBorder(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
