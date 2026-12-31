import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_chip.dart';
import '../../../../core/ui/expressive_shape_morph_indicator.dart';
import '../../../settings/providers/settings_provider.dart';
import '../../providers/voice_dictation_provider.dart';
import '../../services/voice_expense_parser.dart';

/// Bounded modal sheet that listens offline via TinyASR and live-parses spoken
/// phrases into a [VoiceExpenseDraft] for quick transaction entry.
class VoiceExpenseSheet extends StatefulWidget {
  final String currencySymbol;

  const VoiceExpenseSheet({
    super.key,
    required this.currencySymbol,
  });

  static Future<VoiceExpenseDraft?> show(
    BuildContext context, {
    required String currencySymbol,
  }) {
    return AppBottomSheet.show<VoiceExpenseDraft>(
      context: context,
      title: 'Voice Quick-Add',
      child: VoiceExpenseSheet(currencySymbol: currencySymbol),
    );
  }

  @override
  State<VoiceExpenseSheet> createState() => _VoiceExpenseSheetState();
}

class _VoiceExpenseSheetState extends State<VoiceExpenseSheet> {
  VoiceDictationProvider? _voice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      final voice = context.read<VoiceDictationProvider>();
      _voice = voice;
      voice.startDictation(
        settings: settings,
        contextDescription: 'spent paid received salary groceries lunch coffee uber rent',
      );
    });
  }

  @override
  void dispose() {
    final voice = _voice;
    if (voice != null && voice.isDictating) {
      voice.cancelDictation();
    }
    super.dispose();
  }

  Future<void> _apply(VoiceDictationProvider voice) async {
    AppHaptics.mediumImpact();
    final finalText = voice.isDictating
        ? await voice.stopAndFinalize()
        : voice.fullText.trim();
    if (!mounted) return;
    final draft = VoiceExpenseParser.parse(finalText);
    Navigator.pop(context, draft);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final maxH = MediaQuery.sizeOf(context).height * 0.65;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(AppLayout.spaceL),
        child: Consumer<VoiceDictationProvider>(
          builder: (context, voice, _) {
            final draft = VoiceExpenseParser.parse(voice.fullText);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: voice.status == VoiceDictationStatus.loadingModel ||
                              voice.status == VoiceDictationStatus.finalizing
                          ? ExpressiveShapeMorphIndicator(
                              size: 28,
                              color: colorScheme.onPrimaryContainer,
                              semanticLabel: 'Preparing offline voice',
                            )
                          : Icon(
                              Icons.mic_rounded,
                              size: 32,
                              color: colorScheme.onPrimaryContainer,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: AppLayout.spaceM),
                Text(
                  voice.status == VoiceDictationStatus.error
                      ? (voice.errorMessage ?? 'Could not listen')
                      : 'Try saying "Spent 1,500 on lunch at Perera"',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: voice.status == VoiceDictationStatus.error
                        ? colorScheme.error
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppLayout.spaceL),
                Container(
                  constraints: const BoxConstraints(minHeight: 72),
                  padding: AppLayout.paddingAllL,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppLayout.radiusL),
                  ),
                  child: Text(
                    voice.fullText.isNotEmpty
                        ? voice.fullText
                        : 'Listening offline...',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: voice.fullText.isNotEmpty
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (voice.fullText.isNotEmpty) ...[
                  const SizedBox(height: AppLayout.spaceM),
                  Wrap(
                    spacing: AppLayout.spaceS,
                    runSpacing: AppLayout.spaceS,
                    children: [
                      AppChip(
                        label: draft.isExpense ? 'Expense' : 'Income',
                        isSelected: true,
                      ),
                      if (draft.hasValidAmount)
                        AppChip(
                          label:
                              '${widget.currencySymbol} ${draft.amount!.toStringAsFixed(draft.amount! % 1 == 0 ? 0 : 2)}',
                          isSelected: true,
                        ),
                      if (draft.predictedCategory.isNotEmpty)
                        AppChip(
                          label: draft.predictedCategory,
                          isSelected: false,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppLayout.spaceXL),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          AppHaptics.selectionClick();
                          voice.cancelDictation();
                          Navigator.pop(context);
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppLayout.spaceM),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: voice.fullText.trim().isEmpty
                            ? null
                            : () => _apply(voice),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Fill Fields'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
