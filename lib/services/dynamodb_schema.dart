import 'package:nightwatch/core/configuration/dynamodb_config.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/caregiver_profile_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/connection_models.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/elderly_profile_model.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/user_model.dart';

/// Canonical DynamoDB partition/sort keys, GSI attributes, and lossless
/// item serialization/deserialization for all NightWatch models.
///
/// Design uses two purpose-scoped tables:
/// 1. `nightwatch_records` (core entities, daily records, caregiver GSIs)
/// 2. `nightwatch_sensor_readings` (bounded per-reading items with 30-day TTL)
class DynamoDbSchemaMapper {
  const DynamoDbSchemaMapper({
    this.retention = const DynamoDbRetentionPolicy(),
  });

  final DynamoDbRetentionPolicy retention;

  /// Canonical UTC calendar key (`YYYY-MM-DD`) derived from any [DateTime].
  static String utcDateKey(DateTime timestamp) {
    final u = timestamp.toUtc();
    final m = u.month.toString().padLeft(2, '0');
    final d = u.day.toString().padLeft(2, '0');
    return '${u.year}-$m-$d';
  }

  /// Formats an explicit calendar date (`date.year`-`date.month`-`date.day`)
  /// without shifting midnight local time across UTC date lines.
  static String calendarDateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  /// Returns the distinct UTC `YYYY-MM-DD` keys overlapping a local calendar day
  /// so queries across timezones (e.g. IST +05:30) never drop midnight boundaries.
  static List<String> utcDateKeysForLocalDate(DateTime localDate) {
    final startLocal = DateTime(localDate.year, localDate.month, localDate.day);
    final endLocal = startLocal.add(const Duration(hours: 23, minutes: 59, seconds: 59));
    final firstKey = utcDateKey(startLocal);
    final secondKey = utcDateKey(endLocal);
    if (firstKey == secondKey) return [firstKey];
    return [firstKey, secondKey];
  }

  // ---------------------------------------------------------------------------
  // Key Builders (nightwatch_records & nightwatch_sensor_readings)
  // ---------------------------------------------------------------------------

  static String userPk(String userId) => 'USER#$userId';
  static String userDatePk(String userId, String dateKey) =>
      'USER#$userId#DATE#$dateKey';
  static String caregiverPk(String caregiverUserId) =>
      'CAREGIVER#$caregiverUserId';
  static String sensorDatePk(String userId, String dateKey) =>
      'SENSOR#$userId#DATE#$dateKey';
  static String sensorTypeDateGsiPk(
    String userId,
    SensorType type,
    String dateKey,
  ) => 'SENSOR#$userId#TYPE#${type.id}#DATE#$dateKey';
  static String userTimelineGsiPk(String userId, String entityType) =>
      'USER#$userId#TYPE#$entityType';

  static const String skUserAccount = 'PROFILE#ACCOUNT';
  static const String skElderlyProfile = 'PROFILE#ELDERLY';
  static const String skCaregiverProfile = 'PROFILE#CAREGIVER';

  static String connectionSk(String caregiverUserId, String connectionId) =>
      'CONN#$caregiverUserId#$connectionId';
  static String connectionCodeSk(String code) => 'CONNCODE#$code';
  static String activitySk(DateTime windowStart, String summaryId) =>
      'ACTIVITY#${DateTimeUtils.toUtcIsoString(windowStart)}#$summaryId';
  static String safetyEventSk(DateTime timestamp, String eventId) =>
      'EVENT#${DateTimeUtils.toUtcIsoString(timestamp)}#$eventId';
  static String checkInSk(DateTime timestamp, String checkInId) =>
      'CHECKIN#${DateTimeUtils.toUtcIsoString(timestamp)}#$checkInId';
  static String deviceStatusSk(String deviceId) => 'STATUS#DEVICE#$deviceId';
  static String monitoringStatusSk(String deviceId) =>
      'STATUS#MONITORING#$deviceId';
  static String notificationSk(DateTime createdAt, String notificationId) =>
      'NOTIF#${DateTimeUtils.toUtcIsoString(createdAt)}#$notificationId';
  static String syncBatchSk(DateTime generatedAt, String messageId) =>
      'PAYLOAD#${DateTimeUtils.toUtcIsoString(generatedAt)}#$messageId';
  static String sensorReadingSk(
    DateTime timestamp,
    SensorType type,
    String recordId,
  ) => 'TS#${DateTimeUtils.toUtcIsoString(timestamp)}#${type.id}#$recordId';

  // ---------------------------------------------------------------------------
  // 1. User & Profile Records
  // ---------------------------------------------------------------------------

  Map<String, dynamic> userToItem(UserModel user) {
    return {
      ...user.toJson(),
      'pk': userPk(user.id),
      'sk': skUserAccount,
      'entity_type': 'USER_ACCOUNT',
      'gsi2pk': userTimelineGsiPk(user.id, 'USER_ACCOUNT'),
      'gsi2sk': DateTimeUtils.toUtcIsoString(user.updatedAt ?? user.createdAt),
    };
  }

  UserModel userFromItem(Map<String, dynamic> item) => UserModel.fromJson(item);

  Map<String, dynamic> elderlyProfileToItem(ElderlyProfileModel profile) {
    return {
      ...profile.toJson(),
      'pk': userPk(profile.userId),
      'sk': skElderlyProfile,
      'entity_type': 'ELDERLY_PROFILE',
      'gsi2pk': userTimelineGsiPk(profile.userId, 'ELDERLY_PROFILE'),
      'gsi2sk': DateTimeUtils.toUtcIsoString(profile.updatedAt),
    };
  }

  ElderlyProfileModel elderlyProfileFromItem(Map<String, dynamic> item) =>
      ElderlyProfileModel.fromJson(item);

  Map<String, dynamic> caregiverProfileToItem(CaregiverProfileModel profile) {
    return {
      ...profile.toJson(),
      'pk': userPk(profile.userId),
      'sk': skCaregiverProfile,
      'entity_type': 'CAREGIVER_PROFILE',
      'gsi1pk': caregiverPk(profile.userId),
      'gsi1sk': skCaregiverProfile,
      'gsi2pk': userTimelineGsiPk(profile.userId, 'CAREGIVER_PROFILE'),
      'gsi2sk': DateTimeUtils.toUtcIsoString(profile.updatedAt),
    };
  }

  CaregiverProfileModel caregiverProfileFromItem(Map<String, dynamic> item) =>
      CaregiverProfileModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // 2. Elderly–Caregiver Connections & Consent
  // ---------------------------------------------------------------------------

  Map<String, dynamic> connectionToItem(FamilyConnectionModel conn) {
    return {
      ...conn.toJson(),
      'pk': userPk(conn.elderlyUserId),
      'sk': connectionSk(conn.caregiverUserId, conn.connectionId),
      'entity_type': 'FAMILY_CONNECTION',
      'gsi1pk': caregiverPk(conn.caregiverUserId),
      'gsi1sk': 'CONN#${conn.status.id}#${conn.elderlyUserId}#${conn.connectionId}',
      'gsi2pk': userTimelineGsiPk(conn.elderlyUserId, 'FAMILY_CONNECTION'),
      'gsi2sk': '${DateTimeUtils.toUtcIsoString(conn.updatedAt)}#${conn.connectionId}',
    };
  }

  FamilyConnectionModel connectionFromItem(Map<String, dynamic> item) =>
      FamilyConnectionModel.fromJson(item);

  Map<String, dynamic> connectionCodeToItem(ConnectionCodeModel codeModel) {
    return {
      ...codeModel.toJson(),
      'pk': userPk(codeModel.elderlyUserId),
      'sk': connectionCodeSk(codeModel.code),
      'entity_type': 'CONNECTION_CODE',
      'ttl_epoch': codeModel.expiresAt.toUtc().millisecondsSinceEpoch ~/ 1000,
    };
  }

  // ---------------------------------------------------------------------------
  // 3. Sensor Readings (nightwatch_sensor_readings table)
  // ---------------------------------------------------------------------------

  Map<String, dynamic> sensorReadingToItem(SensorReadingModel reading) {
    final dateKey = utcDateKey(reading.timestamp);
    final tsIso = DateTimeUtils.toUtcIsoString(reading.timestamp);
    final ttl = retention.ttlEpochForDays(
      retention.sensorReadingsTtlDays,
      reading.timestamp,
    );
    return {
      ...reading.toJson(),
      'pk': sensorDatePk(reading.userId, dateKey),
      'sk': sensorReadingSk(reading.timestamp, reading.sensorType, reading.recordId),
      'entity_type': 'SENSOR_READING',
      'date_key': dateKey,
      'gsi1pk': sensorTypeDateGsiPk(reading.userId, reading.sensorType, dateKey),
      'gsi1sk': 'TS#$tsIso#${reading.recordId}',
      'ttl_epoch': ?ttl,
    };
  }

  SensorReadingModel sensorReadingFromItem(Map<String, dynamic> item) =>
      SensorReadingModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // 4. Activity Summaries (date-partitioned for single-day Queries + GSI2 timeline)
  // ---------------------------------------------------------------------------

  Map<String, dynamic> activitySummaryToItem(ActivitySummaryModel summary) {
    final dateKey = utcDateKey(summary.windowStart);
    final tsIso = DateTimeUtils.toUtcIsoString(summary.windowStart);
    final ttl = retention.ttlEpochForDays(
      retention.activitySummariesTtlDays,
      summary.windowStart,
    );
    return {
      ...summary.toJson(),
      'pk': userDatePk(summary.userId, dateKey),
      'sk': activitySk(summary.windowStart, summary.summaryId),
      'entity_type': 'ACTIVITY_SUMMARY',
      'date_key': dateKey,
      'gsi2pk': userTimelineGsiPk(summary.userId, 'ACTIVITY_SUMMARY'),
      'gsi2sk': '$tsIso#${summary.summaryId}',
      'ttl_epoch': ?ttl,
    };
  }

  ActivitySummaryModel activitySummaryFromItem(Map<String, dynamic> item) =>
      ActivitySummaryModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // 5. Safety Events (date-partitioned + GSI2 timeline)
  // ---------------------------------------------------------------------------

  Map<String, dynamic> safetyEventToItem(
    SafetyEventModel event, {
    String? caregiverUserId,
  }) {
    final dateKey = utcDateKey(event.timestamp);
    final tsIso = DateTimeUtils.toUtcIsoString(event.timestamp);
    return {
      ...event.toJson(),
      'pk': userDatePk(event.userId, dateKey),
      'sk': safetyEventSk(event.timestamp, event.eventId),
      'entity_type': 'SAFETY_EVENT',
      'date_key': dateKey,
      if (caregiverUserId != null && caregiverUserId.trim().isNotEmpty) ...{
        'caregiver_user_id': caregiverUserId.trim(),
        'gsi1pk': caregiverPk(caregiverUserId.trim()),
        'gsi1sk': 'EVENT#${event.resolved ? '1' : '0'}#${event.severity.id}#$tsIso#${event.eventId}',
      },
      'gsi2pk': userTimelineGsiPk(event.userId, 'SAFETY_EVENT'),
      'gsi2sk': '$tsIso#${event.eventId}',
    };
  }

  SafetyEventModel safetyEventFromItem(Map<String, dynamic> item) =>
      SafetyEventModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // 6. Welfare Check-ins
  // ---------------------------------------------------------------------------

  Map<String, dynamic> checkInToItem(CheckInModel checkIn) {
    final dateKey = utcDateKey(checkIn.timestamp);
    final tsIso = DateTimeUtils.toUtcIsoString(checkIn.timestamp);
    final ttl = retention.ttlEpochForDays(
      retention.checkInsTtlDays,
      checkIn.timestamp,
    );
    return {
      ...checkIn.toJson(),
      'pk': userDatePk(checkIn.userId, dateKey),
      'sk': checkInSk(checkIn.timestamp, checkIn.checkInId),
      'entity_type': 'CHECK_IN',
      'date_key': dateKey,
      'gsi2pk': userTimelineGsiPk(checkIn.userId, 'CHECK_IN'),
      'gsi2sk': '$tsIso#${checkIn.checkInId}',
      'ttl_epoch': ?ttl,
    };
  }

  CheckInModel checkInFromItem(Map<String, dynamic> item) =>
      CheckInModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // 7. Device & Monitoring Status
  // ---------------------------------------------------------------------------

  Map<String, dynamic> deviceStatusToItem({
    required String userId,
    required DeviceStatusModel deviceStatus,
    DateTime? lastSyncedAt,
  }) {
    final now = deviceStatus.lastHeartbeatAt.toUtc();
    final ttl = retention.ttlEpochForDays(retention.monitoringStatusTtlDays, now);
    return {
      ...deviceStatus.toJson(),
      'user_id': userId,
      if (lastSyncedAt != null)
        'last_synced_at': DateTimeUtils.toUtcIsoString(lastSyncedAt),
      'pk': userPk(userId),
      'sk': deviceStatusSk(deviceStatus.deviceId),
      'entity_type': 'DEVICE_STATUS',
      'gsi2pk': userTimelineGsiPk(userId, 'DEVICE_STATUS'),
      'gsi2sk': DateTimeUtils.toUtcIsoString(now),
      'ttl_epoch': ?ttl,
    };
  }

  DeviceStatusModel deviceStatusFromItem(Map<String, dynamic> item) =>
      DeviceStatusModel.fromJson(item);

  Map<String, dynamic> monitoringStatusToItem(MonitoringStatusModel status) {
    final ttl = retention.ttlEpochForDays(
      retention.monitoringStatusTtlDays,
      status.updatedAt,
    );
    return {
      ...status.toJson(),
      'pk': userPk(status.userId),
      'sk': monitoringStatusSk(status.deviceId),
      'entity_type': 'MONITORING_STATUS',
      'gsi2pk': userTimelineGsiPk(status.userId, 'MONITORING_STATUS'),
      'gsi2sk': DateTimeUtils.toUtcIsoString(status.updatedAt),
      'ttl_epoch': ?ttl,
    };
  }

  MonitoringStatusModel monitoringStatusFromItem(Map<String, dynamic> item) =>
      MonitoringStatusModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // 8. Notifications & Incident Ack / Resolution
  // ---------------------------------------------------------------------------

  Map<String, dynamic> notificationToItem(NotificationModel notification) {
    final caregiverId = notification.resolvedCaregiverUserId;
    final elderlyId = notification.resolvedElderlyUserId;
    final tsIso = DateTimeUtils.toUtcIsoString(notification.createdAt);
    final dateKey = utcDateKey(notification.createdAt);

    return {
      ...notification.toJson(),
      'pk': caregiverPk(caregiverId),
      'sk': notificationSk(notification.createdAt, notification.notificationId),
      'entity_type': 'NOTIFICATION',
      'date_key': dateKey,
      'gsi1pk': caregiverPk(caregiverId),
      'gsi1sk': 'NOTIF#${notification.read ? '1' : '0'}#$tsIso#${notification.notificationId}',
      'gsi2pk': userTimelineGsiPk(elderlyId, 'NOTIFICATION'),
      'gsi2sk': '$tsIso#${notification.notificationId}',
    };
  }

  NotificationModel notificationFromItem(Map<String, dynamic> item) =>
      NotificationModel.fromJson(item);

  // ---------------------------------------------------------------------------
  // Sync Payload Batch Audit Receipt
  // ---------------------------------------------------------------------------

  Map<String, dynamic> monitoringPayloadSummaryToItem(
    MonitoringPayloadModel payload,
  ) {
    final dateKey = utcDateKey(payload.generatedAt);
    return {
      'schema_version': payload.schemaVersion,
      'message_id': payload.messageId,
      'user_id': payload.userId,
      'device_id': payload.deviceId,
      'generated_at': DateTimeUtils.toUtcIsoString(payload.generatedAt),
      'timezone': payload.timezone,
      'monitoring_status': payload.monitoringStatus.id,
      'sensor_reading_count': payload.sensorReadings.length,
      'activity_summary_count': payload.activitySummaries.length,
      'safety_event_count': payload.safetyEvents.length,
      'check_in_count': payload.checkIns.length,
      'pk': userDatePk(payload.userId, dateKey),
      'sk': syncBatchSk(payload.generatedAt, payload.messageId),
      'entity_type': 'PAYLOAD_BATCH_RECEIPT',
      'date_key': dateKey,
    };
  }
}
