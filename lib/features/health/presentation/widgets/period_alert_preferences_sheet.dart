import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/services/app_haptics.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../settings/providers/settings_provider.dart';

/// Shared bottom sheet for configuring Health & Cycle reminder cadence and alert time.
class PeriodAlertPreferencesSheet {
  static Future<void> show(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBottomSheet.show<void>(
      context: context,
      title: l10n?.reminderSettings ?? 'Cycle Alert Preferences',
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final colorScheme = Theme.of(context).colorScheme;
          final sheetL10n = AppLocalizations.of(context);
          final parts = settings.periodNotifyTime.split(':');
          final hour = (parts.length == 2 ? int.tryParse(parts[0]) : null) ?? 9;
          final minute = (parts.length == 2 ? int.tryParse(parts[1]) : null) ?? 0;
          final timeOfDay = TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(Icons.schedule_rounded, color: colorScheme.primary),
                  title: Text(sheetL10n?.reminderSettings ?? 'Reminder Time'),
                  subtitle: Text(
                    '${sheetL10n?.localDailyAlertDelivery ?? 'Daily local notification delivery'} (${timeOfDay.format(context)})',
                  ),
                  trailing: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: FilledButton.tonal(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: timeOfDay,
                        );
                        if (picked != null) {
                          AppHaptics.selectionClick();
                          final hh = picked.hour.toString().padLeft(2, '0');
                          final mm = picked.minute.toString().padLeft(2, '0');
                          await settings.setPeriodNotifyTime('$hh:$mm');
                        }
                      },
                      child: Text(timeOfDay.format(context)),
                    ),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  title: const Text('2 Days Before Predicted Period'),
                  value: settings.periodNotify2DaysBefore,
                  onChanged: (val) {
                    AppHaptics.selectionClick();
                    settings.setPeriodNotify2DaysBefore(val);
                  },
                ),
                SwitchListTile.adaptive(
                  title: const Text('1 Day Before Predicted Period'),
                  value: settings.periodNotify1DayBefore,
                  onChanged: (val) {
                    AppHaptics.selectionClick();
                    settings.setPeriodNotify1DayBefore(val);
                  },
                ),
                SwitchListTile.adaptive(
                  title: const Text('1 Day Late Follow-up'),
                  value: settings.periodNotify1DayLate,
                  onChanged: (val) {
                    AppHaptics.selectionClick();
                    settings.setPeriodNotify1DayLate(val);
                  },
                ),
                const SizedBox(height: AppLayout.spaceS),
              ],
            ),
          );
        },
      ),
    );
  }
}
