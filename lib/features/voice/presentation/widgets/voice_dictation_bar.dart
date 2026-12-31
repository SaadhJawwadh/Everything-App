import 'package:flutter/material.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../data/voice_model_catalog.dart';
import '../../providers/voice_dictation_provider.dart';

/// Compact M3 Expressive floating bar rendered while offline TinyASR dictation
/// is active inside the Note Editor or Settings mic test.
class VoiceDictationBar extends StatelessWidget {
  final VoiceDictationStatus status;
  final double audioLevel;
  final String transcript;
  final String activeLanguage;
  final List<VoiceLanguageOption> installedLanguages;
  final Color? backgroundColor;
  final ValueChanged<String> onSelectLanguage;
  final VoidCallback onCancel;
  final VoidCallback onDone;

  const VoiceDictationBar({
    super.key,
    required this.status,
    required this.audioLevel,
    required this.transcript,
    required this.activeLanguage,
    required this.installedLanguages,
    this.backgroundColor,
    required this.onSelectLanguage,
    required this.onCancel,
    required this.onDone,
  });

  String _languagePillLabel() {
    if (activeLanguage == 'auto') return 'AUTO';
    final match = VoiceModelCatalog.languageByCode(activeLanguage);
    return match?.shortCode ?? activeLanguage.toUpperCase();
  }

  Future<void> _showLanguagePicker(BuildContext context) async {
    if (installedLanguages.length < 2) return;
    AppHaptics.selectionClick();
    final maxH = MediaQuery.sizeOf(context).height * 0.65;

    final chosen = await AppBottomSheet.show<String>(
      context: context,
      title: 'Dictation Language',
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: ListView(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          children: [
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.auto_awesome_rounded),
                title: const Text('Auto-detect spoken language'),
                trailing: activeLanguage == 'auto'
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, 'auto'),
              ),
            ),
            ...installedLanguages.map(
              (lang) => Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Text(
                    lang.shortCode,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  title: Text(lang.name),
                  subtitle: Text(lang.nativeName),
                  trailing: activeLanguage == lang.code
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, lang.code),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      onSelectLanguage(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reduceMotion = AppLayout.shouldReduceMotion(context);
    final bg = backgroundColor ?? colorScheme.surfaceContainerHighest;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppLayout.spaceL,
        vertical: AppLayout.spaceS,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.spaceM,
        vertical: AppLayout.spaceS,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppLayout.radiusXXL),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: AppLayout.softShadow(context),
      ),
      child: Row(
        children: [
          // Voice level / loading indicator
          SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: status == VoiceDictationStatus.loadingModel ||
                      status == VoiceDictationStatus.finalizing
                  ? ExpressiveShapeMorphIndicator(
                      size: 20,
                      color: colorScheme.primary,
                      semanticLabel: status == VoiceDictationStatus.loadingModel
                          ? 'Loading voice model'
                          : 'Finalizing transcript',
                    )
                  : (reduceMotion
                      ? Icon(
                          Icons.graphic_eq_rounded,
                          color: colorScheme.primary,
                          size: 22,
                        )
                      : _LevelBars(
                          level: audioLevel,
                          color: colorScheme.primary,
                        )),
            ),
          ),
          const SizedBox(width: AppLayout.spaceS),

          // Live preview text
          Expanded(
            child: Text(
              transcript.isNotEmpty
                  ? transcript
                  : switch (status) {
                      VoiceDictationStatus.loadingModel => 'Loading voice pack...',
                      VoiceDictationStatus.finalizing => 'Formatting...',
                      VoiceDictationStatus.error => 'Could not listen',
                      _ => 'Listening offline...',
                    },
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: transcript.isNotEmpty
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppLayout.spaceXS),

          // Language pill (tap to switch when 2+ languages installed)
          Semantics(
            button: installedLanguages.length >= 2,
            label: 'Voice language ${_languagePillLabel()}',
            child: InkWell(
              borderRadius: BorderRadius.circular(1000),
              onTap: installedLanguages.length >= 2
                  ? () => _showLanguagePicker(context)
                  : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: AppLayout.spaceS),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(1000),
                  ),
                  child: Text(
                    _languagePillLabel(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Cancel button
          IconButton(
            key: const ValueKey('voice_dictation_cancel_button'),
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Cancel dictation',
            onPressed: () {
              AppHaptics.selectionClick();
              onCancel();
            },
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: colorScheme.onSurfaceVariant,
            ),
          ),

          // Finish & insert button
          IconButton.filledTonal(
            key: const ValueKey('voice_dictation_done_button'),
            icon: const Icon(Icons.check_rounded),
            tooltip: 'Insert transcript',
            onPressed: () {
              AppHaptics.mediumImpact();
              onDone();
            },
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelBars extends StatelessWidget {
  final double level;
  final Color color;

  const _LevelBars({required this.level, required this.color});

  @override
  Widget build(BuildContext context) {
    final factors = [0.45, 0.85, 1.0, 0.72, 0.48];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: factors.map((f) {
        final h = (6.0 + (level * 20.0 * f)).clamp(5.0, 26.0);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: 3,
          height: h,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }).toList(),
    );
  }
}
