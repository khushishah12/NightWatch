import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';

/// Versioned top-level telemetry and safety payload matching NightWatch's
/// canonical ingestion schema (`schema_version: "1.0"`).
class MonitoringPayloadModel {
  const MonitoringPayloadModel({
    this.schemaVersion = AppConstants.monitoringPayloadSchemaVersion,
    required this.messageId,
    required this.userId,
    required this.deviceId,
    required this.generatedAt,
    this.timezone = AppConstants.defaultTimezone,
    required this.monitoringStatus,
    this.sensorReadings = const [],
    this.activitySummaries = const [],
    this.safetyEvents = const [],
    this.checkIns = const [],
    required this.deviceStatus,
  });

  factory MonitoringPayloadModel.create({
    String schemaVersion = AppConstants.monitoringPayloadSchemaVersion,
    String? messageId,
    required String userId,
    required String deviceId,
    DateTime? generatedAt,
    String timezone = AppConstants.defaultTimezone,
    required MonitoringState monitoringStatus,
    List<SensorReadingModel> sensorReadings = const [],
    List<ActivitySummaryModel> activitySummaries = const [],
    List<SafetyEventModel> safetyEvents = const [],
    List<CheckInModel> checkIns = const [],
    required DeviceStatusModel deviceStatus,
  }) {
    return MonitoringPayloadModel(
      schemaVersion: ModelValidation.assertNonEmpty(
        schemaVersion,
        'schema_version',
      ),
      messageId: ModelValidation.ensureUniqueId(messageId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      deviceId: ModelValidation.assertNonEmpty(deviceId, 'device_id'),
      generatedAt: (generatedAt ?? DateTime.now()).toUtc(),
      timezone: ModelValidation.assertNonEmpty(timezone, 'timezone'),
      monitoringStatus: monitoringStatus,
      sensorReadings: List.unmodifiable(sensorReadings),
      activitySummaries: List.unmodifiable(activitySummaries),
      safetyEvents: List.unmodifiable(safetyEvents),
      checkIns: List.unmodifiable(checkIns),
      deviceStatus: deviceStatus,
    );
  }

  final String schemaVersion;
  final String messageId;
  final String userId;
  final String deviceId;
  final DateTime generatedAt;
  final String timezone;
  final MonitoringState monitoringStatus;
  final List<SensorReadingModel> sensorReadings;
  final List<ActivitySummaryModel> activitySummaries;
  final List<SafetyEventModel> safetyEvents;
  final List<CheckInModel> checkIns;
  final DeviceStatusModel deviceStatus;

  Map<String, dynamic> toJson() {
    return {
      'schema_version': schemaVersion,
      'message_id': messageId,
      'user_id': userId,
      'device_id': deviceId,
      'generated_at': DateTimeUtils.toUtcIsoString(generatedAt),
      'timezone': timezone,
      'monitoring_status': monitoringStatus.id,
      'sensor_readings': sensorReadings.map((e) => e.toJson()).toList(),
      'activity_summaries': activitySummaries.map((e) => e.toJson()).toList(),
      'safety_events': safetyEvents.map((e) => e.toJson()).toList(),
      'check_ins': checkIns.map((e) => e.toJson()).toList(),
      'device_status': deviceStatus.toJson(),
    };
  }

  factory MonitoringPayloadModel.fromJson(Map<String, dynamic> json) {
    final readingsRaw = json['sensor_readings'] as List<dynamic>? ?? const [];
    final summariesRaw =
        json['activity_summaries'] as List<dynamic>? ?? const [];
    final eventsRaw = json['safety_events'] as List<dynamic>? ?? const [];
    final checkInsRaw = json['check_ins'] as List<dynamic>? ?? const [];
    final deviceStatusRaw = ModelValidation.coerceMap(
      json['device_status'],
      fieldName: 'device_status',
    );

    return MonitoringPayloadModel(
      schemaVersion: ModelValidation.requireString(json, 'schema_version'),
      messageId: ModelValidation.requireString(json, 'message_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      deviceId: ModelValidation.requireString(json, 'device_id'),
      generatedAt: ModelValidation.requireDateTimeUtc(json, 'generated_at'),
      timezone:
          ModelValidation.optionalString(json, 'timezone') ??
          AppConstants.defaultTimezone,
      monitoringStatus: MonitoringState.fromId(
        ModelValidation.requireString(json, 'monitoring_status'),
      ),
      sensorReadings: readingsRaw
          .map(
            (item) => SensorReadingModel.fromJson(
              ModelValidation.coerceMap(item, fieldName: 'sensor_reading'),
            ),
          )
          .toList(growable: false),
      activitySummaries: summariesRaw
          .map(
            (item) => ActivitySummaryModel.fromJson(
              ModelValidation.coerceMap(item, fieldName: 'activity_summary'),
            ),
          )
          .toList(growable: false),
      safetyEvents: eventsRaw
          .map(
            (item) => SafetyEventModel.fromJson(
              ModelValidation.coerceMap(item, fieldName: 'safety_event'),
            ),
          )
          .toList(growable: false),
      checkIns: checkInsRaw
          .map(
            (item) => CheckInModel.fromJson(
              ModelValidation.coerceMap(item, fieldName: 'check_in'),
            ),
          )
          .toList(growable: false),
      deviceStatus: DeviceStatusModel.fromJson(deviceStatusRaw),
    );
  }
}
