import 'package:flutter/material.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_dialog.dart';
import '../../../../core/ui/app_snack_bar.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/models/daily_health_log_model.dart';
import '../../providers/period_tracker_provider.dart';

/// Modal bottom sheet for logging or editing a daily wellness journal check-in.
class DailyHealthLogSheet extends StatefulWidget {
  final DateTime day;
  final DailyHealthLog? existingLog;
  final PeriodTrackerProvider provider;

  const DailyHealthLogSheet({
    super.key,
    required this.day,
    this.existingLog,
    required this.provider,
  });

  static Future<bool?> show({
    required BuildContext context,
    required DateTime day,
    DailyHealthLog? existingLog,
    required PeriodTrackerProvider provider,
  }) {
    return AppBottomSheet.show<bool>(
      context: context,
      title: 'Daily Wellness · ${AppFormatters.formatShortDate(context, day)}',
      isScrollControlled: true,
      child: DailyHealthLogSheet(
        day: day,
        existingLog: existingLog,
        provider: provider,
      ),
    );
  }

  @override
  State<DailyHealthLogSheet> createState() => _DailyHealthLogSheetState();
}

class _DailyHealthLogSheetState extends State<DailyHealthLogSheet> {
  static const List<String> _flows = ['None', 'Spotting', 'Light', 'Medium', 'Heavy'];
  static const List<String> _moods = [
    'Calm',
    'Happy',
    'Sensitive',
    'Tired',
    'Stressed',
    'Anxious',
    'Energized',
  ];
  static const List<String> _symptoms = [
    'Cramps',
    'Bloating',
    'Headache',
    'Fatigue',
    'Acne',
    'Backache',
    'Nausea',
    'Insomnia',
    'Cravings',
  ];

  late String _flow;
  String? _mood;
  int? _energyLevel;
  late List<String> _selectedSymptoms;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingLog;
    _flow = existing?.flowIntensity ?? 'None';
    _mood = existing?.mood;
    _energyLevel = existing?.energyLevel;
    _selectedSymptoms = List<String>.from(existing?.symptoms ?? const []);
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  static IconData _symptomIcon(String symptom) {
    switch (symptom) {
      case 'Cramps':
        return Icons.healing_rounded;
      case 'Bloating':
        return Icons.bubble_chart_outlined;
      case 'Headache':
        return Icons.psychology_alt_outlined;
      case 'Fatigue':
        return Icons.battery_2_bar_rounded;
      case 'Acne':
        return Icons.face_retouching_natural_rounded;
      case 'Mood Swings':
        return Icons.mood_outlined;
      case 'Nausea':
        return Icons.sick_outlined;
      case 'Backache':
        return Icons.accessibility_new_rounded;
      default:
        return Icons.spa_outlined;
    }
  }

  String _energyDescription(AppLocalizations? l10n, int level) {
    switch (level) {
      case 1:
        return l10n?.energyDrained ?? 'Drained';
      case 2:
        return l10n?.energyLow ?? 'Low';
      case 3:
        return l10n?.energyBalanced ?? 'Balanced';
      case 4:
        return l10n?.energyGood ?? 'Good';
      case 5:
        return l10n?.energyVibrant ?? 'Vibrant';
      default:
        return '';
    }
  }

  Future<void> _save() async {
    AppHaptics.mediumImpact();
    final dateKey = DailyHealthLog.formatDateKey(widget.day);
    final log = DailyHealthLog(
      dateKey: dateKey,
      flowIntensity: _flow == 'None' ? null : _flow,
      mood: _mood,
      energyLevel: _energyLevel,
      symptoms: _selectedSymptoms,
      notes: _notesController.text.trim(),
    );
    await widget.provider.saveDailyHealthLog(log);
    if (mounted) {
      final messenger = ScaffoldMessenger.of(context);
      final snackBar = AppSnackBar.build(
        context,
        message: 'Saved wellness check-in',
        type: SnackBarType.success,
        duration: const Duration(seconds: 2),
      );
      Navigator.pop(context, true);
      messenger.clearSnackBars();
      messenger.showSnackBar(snackBar);
    }
  }

  Future<void> _delete() async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete Daily Check-in',
      message: 'Remove the daily wellness entry for ${AppFormatters.formatShortDate(context, widget.day)}?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed == true) {
      AppHaptics.mediumImpact();
      await widget.provider.deleteDailyHealthLog(DailyHealthLog.formatDateKey(widget.day));
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: AppBottomSheet.keyboardInsetOf(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Flow',
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppLayout.spaceS),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _flows.map((f) {
                      final selected = _flow == f;
                      return ChoiceChip(
                        label: Text(f),
                        selected: selected,
                        shape: const StadiumBorder(),
                        onSelected: (_) {
                          AppHaptics.selectionClick();
                          setState(() => _flow = f);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppLayout.spaceL),
                  Text(
                    'Mood',
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppLayout.spaceS),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _moods.map((m) {
                      final selected = _mood == m;
                      return ChoiceChip(
                        label: Text(m),
                        selected: selected,
                        shape: const StadiumBorder(),
                        onSelected: (val) {
                          AppHaptics.selectionClick();
                          setState(() => _mood = val ? m : null);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppLayout.spaceL),
                  Row(
                    children: [
                      Text(
                        'Energy Level',
                        style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      if (_energyLevel != null)
                        Text(
                          '${_energyDescription(l10n, _energyLevel!)} · $_energyLevel / 5',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppLayout.spaceS),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 1, label: Text('1')),
                      ButtonSegment(value: 2, label: Text('2')),
                      ButtonSegment(value: 3, label: Text('3')),
                      ButtonSegment(value: 4, label: Text('4')),
                      ButtonSegment(value: 5, label: Text('5')),
                    ],
                    selected: _energyLevel != null ? {_energyLevel!} : const {},
                    emptySelectionAllowed: true,
                    onSelectionChanged: (set) {
                      AppHaptics.selectionClick();
                      setState(() => _energyLevel = set.isEmpty ? null : set.first);
                    },
                  ),
                  const SizedBox(height: AppLayout.spaceL),
                  Text(
                    'Symptoms',
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppLayout.spaceS),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _symptoms.map((s) {
                      final selected = _selectedSymptoms.contains(s);
                      return FilterChip(
                        showCheckmark: false,
                        avatar: Icon(
                          _symptomIcon(s),
                          size: 16,
                          color: selected ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant,
                        ),
                        label: Text(s),
                        selected: selected,
                        shape: const StadiumBorder(),
                        onSelected: (val) {
                          AppHaptics.selectionClick();
                          setState(() {
                            if (val) {
                              _selectedSymptoms.add(s);
                            } else {
                              _selectedSymptoms.remove(s);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppLayout.spaceL),
                  TextField(
                    controller: _notesController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Daily Notes',
                      hintText: 'Sleep, hydration, cramps, or energy notes...',
                      filled: true,
                      fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppLayout.radiusL),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppLayout.spaceM),
                ],
              ),
            ),
          ),
          // Pinned persistent Save/Delete footer bar
          Container(
            padding: const EdgeInsets.only(top: AppLayout.spaceS),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
              ),
            ),
            child: Row(
              children: [
                if (widget.existingLog != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _delete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        minimumSize: const Size.fromHeight(48),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete'),
                    ),
                  ),
                  const SizedBox(width: AppLayout.spaceM),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Save Check-in'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
