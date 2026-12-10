import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Windowed smartphone activity summary for future rule and cloud ingestion.
class ActivitySummaryModel {
  const ActivitySummaryModel({
    required this.summaryId,
    required this.userId,
    required this.windowStart,
    required this.windowEnd,
    required this.activityLevel,
    required this.movementScore,
    required this.stationaryDurationSeconds,
    required this.activeDurationSeconds,
    required this.classificationConfidence,
    required this.dataSource,
  });

  factory ActivitySummaryModel.create({
    String? summaryId,
    required String userId,
    required DateTime windowStart,
    required DateTime windowEnd,
    required ActivityLevel activityLevel,
    required double movementScore,
    required int stationaryDurationSeconds,
    required int activeDurationSeconds,
    required double classificationConfidence,
    required DataSource dataSource,
  }) {
    final startUtc = windowStart.toUtc();
    final endUtc = windowEnd.toUtc();
    if (endUtc.isBefore(startUtc)) {
      throw ArgumentError('windowEnd must not precede windowStart.');
    }
    if (!movementScore.isFinite || movementScore < 0) {
      throw ArgumentError.value(
        movementScore,
        'movement_score',
        'must be non-negative and finite',
      );
    }
    if (stationaryDurationSeconds < 0 || activeDurationSeconds < 0) {
      throw ArgumentError('Duration seconds must be non-negative.');
    }
    if (!classificationConfidence.isFinite ||
        classificationConfidence < 0.0 ||
        classificationConfidence > 1.0) {
      throw RangeError(
        'classification_confidence must be between 0.0 and 1.0.',
      );
    }
    return ActivitySummaryModel(
      summaryId: ModelValidation.ensureUniqueId(summaryId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      windowStart: startUtc,
      windowEnd: endUtc,
      activityLevel: activityLevel,
      movementScore: movementScore,
      stationaryDurationSeconds: stationaryDurationSeconds,
      activeDurationSeconds: activeDurationSeconds,
      classificationConfidence: classificationConfidence,
      dataSource: dataSource,
    );
  }

  final String summaryId;
  final String userId;
  final DateTime windowStart;
  final DateTime windowEnd;
  final ActivityLevel activityLevel;
  final double movementScore;
  final int stationaryDurationSeconds;
  final int activeDurationSeconds;
  final double classificationConfidence;
  final DataSource dataSource;

  Map<String, dynamic> toJson() {
    return {
      'summary_id': summaryId,
      'user_id': userId,
      'window_start': DateTimeUtils.toUtcIsoString(windowStart),
      'window_end': DateTimeUtils.toUtcIsoString(windowEnd),
      'activity_level': activityLevel.id,
      'movement_score': movementScore,
      'stationary_duration_seconds': stationaryDurationSeconds,
      'active_duration_seconds': activeDurationSeconds,
      'classification_confidence': classificationConfidence,
      'data_source': dataSource.id,
    };
  }

  factory ActivitySummaryModel.fromJson(Map<String, dynamic> json) {
    final start = ModelValidation.requireDateTimeUtc(json, 'window_start');
    final end = ModelValidation.requireDateTimeUtc(json, 'window_end');
    if (end.isBefore(start)) {
      throw const FormatException(
        'window_end must not be earlier than window_start.',
      );
    }
    return ActivitySummaryModel(
      summaryId: ModelValidation.requireString(json, 'summary_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      windowStart: start,
      windowEnd: end,
      activityLevel: ActivityLevel.fromId(
        ModelValidation.requireString(json, 'activity_level'),
      ),
      movementScore: ModelValidation.requireDouble(
        json,
        'movement_score',
        min: 0.0,
      ),
      stationaryDurationSeconds: ModelValidation.requireInt(
        json,
        'stationary_duration_seconds',
        min: 0,
      ),
      activeDurationSeconds: ModelValidation.requireInt(
        json,
        'active_duration_seconds',
        min: 0,
      ),
      classificationConfidence: ModelValidation.requireDouble(
        json,
        'classification_confidence',
        min: 0.0,
        max: 1.0,
      ),
      dataSource: DataSource.fromId(
        ModelValidation.requireString(json, 'data_source'),
      ),
    );
  }
}
