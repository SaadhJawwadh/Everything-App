import 'dart:convert';
import '../../../../data/database_constants.dart';

/// Daily wellness check-in record backed by the `daily_health_logs` SQLite table.
class DailyHealthLog {
  final String dateKey;
  final String? flowIntensity;
  final String? mood;
  final int? energyLevel;
  final List<String> symptoms;
  final String notes;
  final DateTime? updatedAt;
  final DateTime? deletedAt;

  const DailyHealthLog({
    required this.dateKey,
    this.flowIntensity,
    this.mood,
    this.energyLevel,
    this.symptoms = const [],
    this.notes = '',
    this.updatedAt,
    this.deletedAt,
  });

  /// Formats any date into a canonical UTC `yyyy-MM-dd` primary key.
  static String formatDateKey(DateTime day) {
    final y = day.year.toString().padLeft(4, '0');
    final m = day.month.toString().padLeft(2, '0');
    final d = day.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }

  bool get isEmpty =>
      (flowIntensity == null || flowIntensity!.isEmpty || flowIntensity == 'None') &&
      (mood == null || mood!.isEmpty) &&
      energyLevel == null &&
      symptoms.isEmpty &&
      notes.trim().isEmpty;

  Map<String, dynamic> toMap() {
    return {
      DailyHealthLogFields.dateKey: dateKey,
      DailyHealthLogFields.flowIntensity: flowIntensity,
      DailyHealthLogFields.mood: mood,
      DailyHealthLogFields.energyLevel: energyLevel,
      DailyHealthLogFields.symptoms: jsonEncode(symptoms),
      DailyHealthLogFields.notes: notes,
      DailyHealthLogFields.updatedAt: (updatedAt ?? DateTime.now()).toIso8601String(),
      DailyHealthLogFields.deletedAt: deletedAt?.toIso8601String(),
    };
  }

  factory DailyHealthLog.fromMap(Map<String, dynamic> map) {
    List<String> symptomsList = [];
    final rawSymptoms = map[DailyHealthLogFields.symptoms];
    if (rawSymptoms is String && rawSymptoms.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSymptoms);
        if (decoded is List) {
          symptomsList = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    } else if (rawSymptoms is List) {
      symptomsList = rawSymptoms.map((e) => e.toString()).toList();
    }

    return DailyHealthLog(
      dateKey: map[DailyHealthLogFields.dateKey] as String,
      flowIntensity: map[DailyHealthLogFields.flowIntensity] as String?,
      mood: map[DailyHealthLogFields.mood] as String?,
      energyLevel: (map[DailyHealthLogFields.energyLevel] as num?)?.toInt(),
      symptoms: symptomsList,
      notes: map[DailyHealthLogFields.notes] as String? ?? '',
      updatedAt: map[DailyHealthLogFields.updatedAt] != null
          ? DateTime.tryParse(map[DailyHealthLogFields.updatedAt].toString())
          : null,
      deletedAt: map[DailyHealthLogFields.deletedAt] != null
          ? DateTime.tryParse(map[DailyHealthLogFields.deletedAt].toString())
          : null,
    );
  }

  DailyHealthLog copyWith({
    String? dateKey,
    String? flowIntensity,
    bool clearFlowIntensity = false,
    String? mood,
    bool clearMood = false,
    int? energyLevel,
    bool clearEnergyLevel = false,
    List<String>? symptoms,
    String? notes,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return DailyHealthLog(
      dateKey: dateKey ?? this.dateKey,
      flowIntensity: clearFlowIntensity ? null : (flowIntensity ?? this.flowIntensity),
      mood: clearMood ? null : (mood ?? this.mood),
      energyLevel: clearEnergyLevel ? null : (energyLevel ?? this.energyLevel),
      symptoms: symptoms ?? this.symptoms,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }
}
