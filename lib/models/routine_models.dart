import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// User-selectable general activity preference used when configuring routines.
enum UsualActivityPreference {
  quietHome(
    'quiet_home',
    'Mostly at home / quiet routine',
    minExpectedScore: 4.0,
    maxExpectedScore: 22.0,
  ),
  lightMovement(
    'light_movement',
    'Light indoor movement & short walks',
    minExpectedScore: 8.0,
    maxExpectedScore: 38.0,
  ),
  activeRoutine(
    'active_routine',
    'Active daily walks & errands',
    minExpectedScore: 16.0,
    maxExpectedScore: 65.0,
  );

  const UsualActivityPreference(
    this.id,
    this.label, {
    required this.minExpectedScore,
    required this.maxExpectedScore,
  });

  final String id;
  final String label;
  final double minExpectedScore;
  final double maxExpectedScore;

  static UsualActivityPreference fromIdOrLabel(String? value) {
    final trimmed = value?.trim() ?? '';
    for (final pref in values) {
      if (pref.id == trimmed || pref.label == trimmed) return pref;
    }
    return UsualActivityPreference.lightMovement;
  }
}

/// Configurable routine schedule & thresholds for an elderly user.
class RoutineConfigModel {
  const RoutineConfigModel({
    this.wakeHour = 7,
    this.wakeMinute = 30,
    this.sleepHour = 22,
    this.sleepMinute = 0,
    this.morningCheckInHour = 9,
    this.morningCheckInMinute = 30,
    this.eveningCheckInHour = 20,
    this.eveningCheckInMinute = 0,
    this.checkInGraceMinutes = 90,
    this.usualActivityPreference = UsualActivityPreference.lightMovement,
    this.consecutiveWindowsBeforeDeviation = 3,
    this.activeDaysOfWeek = const [1, 2, 3, 4, 5, 6, 7],
  });

  final int wakeHour;
  final int wakeMinute;
  final int sleepHour;
  final int sleepMinute;
  final int morningCheckInHour;
  final int morningCheckInMinute;
  final int eveningCheckInHour;
  final int eveningCheckInMinute;
  final int checkInGraceMinutes;
  final UsualActivityPreference usualActivityPreference;
  final int consecutiveWindowsBeforeDeviation;
  /// ISO weekday numbers (1=Mon .. 7=Sun) where daytime routine checks apply.
  final List<int> activeDaysOfWeek;

  int get wakeTotalMinutes => wakeHour * 60 + wakeMinute;
  int get sleepTotalMinutes => sleepHour * 60 + sleepMinute;

  bool isWithinAwakeHours(DateTime localTime) {
    if (!activeDaysOfWeek.contains(localTime.weekday)) {
      return false;
    }
    final mins = localTime.hour * 60 + localTime.minute;
    if (wakeTotalMinutes < sleepTotalMinutes) {
      return mins >= wakeTotalMinutes && mins < sleepTotalMinutes;
    }
    return mins >= wakeTotalMinutes || mins < sleepTotalMinutes;
  }

  RoutineConfigModel copyWith({
    int? wakeHour,
    int? wakeMinute,
    int? sleepHour,
    int? sleepMinute,
    int? morningCheckInHour,
    int? morningCheckInMinute,
    int? eveningCheckInHour,
    int? eveningCheckInMinute,
    int? checkInGraceMinutes,
    UsualActivityPreference? usualActivityPreference,
    int? consecutiveWindowsBeforeDeviation,
    List<int>? activeDaysOfWeek,
  }) {
    final nextConsecutive =
        consecutiveWindowsBeforeDeviation ??
        this.consecutiveWindowsBeforeDeviation;
    if (nextConsecutive < 2) {
      throw RangeError.value(
        nextConsecutive,
        'consecutiveWindowsBeforeDeviation',
        'must be >= 2 to prevent single-period false alerts',
      );
    }

    return RoutineConfigModel(
      wakeHour: (wakeHour ?? this.wakeHour).clamp(0, 23),
      wakeMinute: (wakeMinute ?? this.wakeMinute).clamp(0, 59),
      sleepHour: (sleepHour ?? this.sleepHour).clamp(0, 23),
      sleepMinute: (sleepMinute ?? this.sleepMinute).clamp(0, 59),
      morningCheckInHour: (morningCheckInHour ?? this.morningCheckInHour).clamp(
        0,
        23,
      ),
      morningCheckInMinute:
          (morningCheckInMinute ?? this.morningCheckInMinute).clamp(0, 59),
      eveningCheckInHour: (eveningCheckInHour ?? this.eveningCheckInHour).clamp(
        0,
        23,
      ),
      eveningCheckInMinute:
          (eveningCheckInMinute ?? this.eveningCheckInMinute).clamp(0, 59),
      checkInGraceMinutes:
          (checkInGraceMinutes ?? this.checkInGraceMinutes).clamp(15, 360),
      usualActivityPreference:
          usualActivityPreference ?? this.usualActivityPreference,
      consecutiveWindowsBeforeDeviation: nextConsecutive,
      activeDaysOfWeek: activeDaysOfWeek ?? this.activeDaysOfWeek,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'wake_hour': wakeHour,
      'wake_minute': wakeMinute,
      'sleep_hour': sleepHour,
      'sleep_minute': sleepMinute,
      'morning_check_in_hour': morningCheckInHour,
      'morning_check_in_minute': morningCheckInMinute,
      'evening_check_in_hour': eveningCheckInHour,
      'evening_check_in_minute': eveningCheckInMinute,
      'check_in_grace_minutes': checkInGraceMinutes,
      'usual_activity_preference': usualActivityPreference.id,
      'consecutive_windows_before_deviation': consecutiveWindowsBeforeDeviation,
      'active_days_of_week': activeDaysOfWeek,
    };
  }

  factory RoutineConfigModel.fromJson(Map<String, dynamic> json) {
    final rawDays = json['active_days_of_week'];
    final parsedDays = <int>[];
    if (rawDays is List) {
      for (final d in rawDays) {
        if (d is num) {
          final v = d.toInt();
          if (v >= 1 && v <= 7 && !parsedDays.contains(v)) {
            parsedDays.add(v);
          }
        }
      }
      parsedDays.sort();
    }
    return RoutineConfigModel(
      wakeHour: ModelValidation.requireInt(
        json,
        'wake_hour',
        min: 0,
        max: 23,
        defaultValue: 7,
      ),
      wakeMinute: ModelValidation.requireInt(
        json,
        'wake_minute',
        min: 0,
        max: 59,
        defaultValue: 30,
      ),
      sleepHour: ModelValidation.requireInt(
        json,
        'sleep_hour',
        min: 0,
        max: 23,
        defaultValue: 22,
      ),
      sleepMinute: ModelValidation.requireInt(
        json,
        'sleep_minute',
        min: 0,
        max: 59,
        defaultValue: 0,
      ),
      morningCheckInHour: ModelValidation.requireInt(
        json,
        'morning_check_in_hour',
        min: 0,
        max: 23,
        defaultValue: 9,
      ),
      morningCheckInMinute: ModelValidation.requireInt(
        json,
        'morning_check_in_minute',
        min: 0,
        max: 59,
        defaultValue: 30,
      ),
      eveningCheckInHour: ModelValidation.requireInt(
        json,
        'evening_check_in_hour',
        min: 0,
        max: 23,
        defaultValue: 20,
      ),
      eveningCheckInMinute: ModelValidation.requireInt(
        json,
        'evening_check_in_minute',
        min: 0,
        max: 59,
        defaultValue: 0,
      ),
      checkInGraceMinutes: ModelValidation.requireInt(
        json,
        'check_in_grace_minutes',
        min: 15,
        max: 360,
        defaultValue: 90,
      ),
      usualActivityPreference: UsualActivityPreference.fromIdOrLabel(
        ModelValidation.optionalString(json, 'usual_activity_preference'),
      ),
      consecutiveWindowsBeforeDeviation: ModelValidation.requireInt(
        json,
        'consecutive_windows_before_deviation',
        min: 2,
        max: 20,
        defaultValue: 3,
      ),
      activeDaysOfWeek:
          parsedDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : parsedDays,
    );
  }
}

/// Routine baseline synthesized from user routine config and observed history.
class RoutineBaselineModel {
  const RoutineBaselineModel({
    required this.userId,
    required this.expectedDaytimeMinScore,
    required this.expectedDaytimeMaxScore,
    required this.expectedNighttimeMaxScore,
    required this.observationWindowCount,
    required this.hasObservedRealHistory,
    required this.generatedAt,
  });

  final String userId;
  final double expectedDaytimeMinScore;
  final double expectedDaytimeMaxScore;
  final double expectedNighttimeMaxScore;
  final int observationWindowCount;
  final bool hasObservedRealHistory;
  final DateTime generatedAt;

  String get sourceLabel => hasObservedRealHistory
      ? 'Configured routine + $observationWindowCount real sensor windows'
      : 'Configured routine baseline (awaiting real observations)';

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'expected_daytime_min_score': expectedDaytimeMinScore,
      'expected_daytime_max_score': expectedDaytimeMaxScore,
      'expected_nighttime_max_score': expectedNighttimeMaxScore,
      'observation_window_count': observationWindowCount,
      'has_observed_real_history': hasObservedRealHistory,
      'generated_at': DateTimeUtils.toUtcIsoString(generatedAt),
    };
  }
}

enum RoutineDeviationType {
  prolongedDaytimeInactivity('prolonged_daytime_inactivity'),
  unusualNighttimeActivity('unusual_nighttime_activity'),
  missedCheckInWindow('missed_check_in_window'),
  suddenMovementCluster('sudden_movement_cluster');

  const RoutineDeviationType(this.id);
  final String id;
}

/// Candidate indicator produced when multiple consecutive windows or check-in
/// expectations diverge from baseline. Phase 5 keeps these candidate-only
/// (escalation logic is handled in Phase 6).
class RoutineDeviationCandidate {
  const RoutineDeviationCandidate({
    required this.candidateId,
    required this.userId,
    required this.deviationType,
    required this.detectedAt,
    required this.consecutiveUnusualWindows,
    required this.summaryWindowIds,
    required this.title,
    required this.description,
    required this.confidence,
    required this.dataSource,
  });

  final String candidateId;
  final String userId;
  final RoutineDeviationType deviationType;
  final DateTime detectedAt;
  final int consecutiveUnusualWindows;
  final List<String> summaryWindowIds;
  final String title;
  final String description;
  final double confidence;
  final DataSource dataSource;

  Map<String, dynamic> toJson() {
    return {
      'candidate_id': candidateId,
      'user_id': userId,
      'deviation_type': deviationType.id,
      'detected_at': DateTimeUtils.toUtcIsoString(detectedAt),
      'consecutive_unusual_windows': consecutiveUnusualWindows,
      'summary_window_ids': summaryWindowIds,
      'title': title,
      'description': description,
      'confidence': confidence,
      'data_source': dataSource.id,
    };
  }
}
