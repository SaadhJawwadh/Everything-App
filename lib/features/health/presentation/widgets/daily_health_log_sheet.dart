import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../core/ui/app_dialog.dart';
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
      title: 'Daily Wellness · ${DateFormat.MMMd().format(day)}',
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
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final confirmed = await AppDialog.showConfirm(
      context: context,
      title: 'Delete Daily Check-in',
      message: 'Remove the daily wellness entry for ${DateFormat.MMMd().format(widget.day)}?',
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

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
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
                  '$_energyLevel / 5',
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
          const SizedBox(height: AppLayout.spaceL),
          Row(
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
        ],
      ),
    );
  }
}
