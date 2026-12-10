import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Persisted caregiver/elderly notification entry compatible with both
/// NightWatch Phase 3 storage JSON and Phase 7 structured SNS-ready payloads.
class NotificationModel {
  const NotificationModel({
    required this.notificationId,
    required this.userId,
    this.relatedEventId,
    this.elderlyUserId,
    this.caregiverUserId,
    this.eventType,
    required this.title,
    required this.body,
    required this.severity,
    this.channel = 'local_alert',
    required this.createdAt,
    this.read = false,
    this.deliveredLocally = true,
    this.isSimulated = false,
  });

  factory NotificationModel.create({
    String? notificationId,
    required String userId,
    String? relatedEventId,
    String? elderlyUserId,
    String? caregiverUserId,
    SafetyEventType? eventType,
    required String title,
    required String body,
    required SafetyEventSeverity severity,
    String channel = 'local_alert',
    DateTime? createdAt,
    bool read = false,
    bool deliveredLocally = true,
    bool isSimulated = false,
  }) {
    return NotificationModel(
      notificationId: ModelValidation.ensureUniqueId(notificationId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      relatedEventId: relatedEventId?.trim(),
      elderlyUserId: elderlyUserId?.trim(),
      caregiverUserId: caregiverUserId?.trim() ?? userId.trim(),
      eventType: eventType,
      title: ModelValidation.assertNonEmpty(title, 'title'),
      body: ModelValidation.assertNonEmpty(body, 'body'),
      severity: severity,
      channel: ModelValidation.assertNonEmpty(channel, 'channel'),
      createdAt: (createdAt ?? DateTime.now()).toUtc(),
      read: read,
      deliveredLocally: deliveredLocally,
      isSimulated: isSimulated,
    );
  }

  final String notificationId;
  final String userId;
  final String? relatedEventId;
  final String? elderlyUserId;
  final String? caregiverUserId;
  final SafetyEventType? eventType;
  final String title;
  final String body;
  final SafetyEventSeverity severity;
  final String channel;
  final DateTime createdAt;
  final bool read;
  final bool deliveredLocally;
  final bool isSimulated;

  /// Canonical alias getters aligned with the Phase 7 notification payload spec.
  String get eventId => relatedEventId ?? notificationId;
  String get resolvedElderlyUserId => elderlyUserId ?? 'elderly_001';
  String get resolvedCaregiverUserId => caregiverUserId ?? userId;
  String get message => body;
  DateTime get timestamp => createdAt;

  NotificationModel copyWith({
    bool? read,
    bool? deliveredLocally,
    bool? isSimulated,
  }) {
    return NotificationModel(
      notificationId: notificationId,
      userId: userId,
      relatedEventId: relatedEventId,
      elderlyUserId: elderlyUserId,
      caregiverUserId: caregiverUserId,
      eventType: eventType,
      title: title,
      body: body,
      severity: severity,
      channel: channel,
      createdAt: createdAt,
      read: read ?? this.read,
      deliveredLocally: deliveredLocally ?? this.deliveredLocally,
      isSimulated: isSimulated ?? this.isSimulated,
    );
  }

  /// Structured SNS-ready notification JSON schema specified in Phase 7.
  Map<String, dynamic> toStructuredPayloadJson() {
    return {
      'notification_id': notificationId,
      'event_id': eventId,
      'elderly_user_id': resolvedElderlyUserId,
      'caregiver_user_id': resolvedCaregiverUserId,
      'event_type': eventType?.id ?? 'SAFETY_NOTIFICATION',
      'severity': severity.uppercaseId,
      'title': title,
      'message': body,
      'timestamp': DateTimeUtils.toUtcIsoString(createdAt),
    };
  }

  /// Storage JSON combining structured payload keys and local inbox state.
  Map<String, dynamic> toJson() {
    return {
      'notification_id': notificationId,
      'user_id': userId,
      'related_event_id': relatedEventId,
      'event_id': eventId,
      'elderly_user_id': resolvedElderlyUserId,
      'caregiver_user_id': resolvedCaregiverUserId,
      'event_type': eventType?.id,
      'title': title,
      'body': body,
      'message': body,
      'severity': severity.id,
      'channel': channel,
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
      'timestamp': DateTimeUtils.toUtcIsoString(createdAt),
      'read': read,
      'delivered_locally': deliveredLocally,
      'is_simulated': isSimulated,
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final caregiverId =
        ModelValidation.optionalString(json, 'caregiver_user_id') ??
        ModelValidation.optionalString(json, 'user_id') ??
        'caregiver_001';
    final eventIdVal =
        ModelValidation.optionalString(json, 'event_id') ??
        ModelValidation.optionalString(json, 'related_event_id');
    final rawEventType = ModelValidation.optionalString(json, 'event_type');
    SafetyEventType? parsedType;
    if (rawEventType != null && rawEventType.toUpperCase() != 'SAFETY_NOTIFICATION') {
      try {
        parsedType = SafetyEventType.fromId(rawEventType);
      } catch (_) {
        parsedType = null;
      }
    }

    final messageText =
        ModelValidation.optionalString(json, 'message') ??
        ModelValidation.requireString(json, 'body');

    final timestampRaw = json['timestamp'] ?? json['created_at'];
    final parsedTimestamp = timestampRaw is String
        ? DateTimeUtils.parseUtcIsoString(timestampRaw)
        : ModelValidation.requireDateTimeUtc(json, 'created_at');

    return NotificationModel(
      notificationId: ModelValidation.requireString(json, 'notification_id'),
      userId: ModelValidation.optionalString(json, 'user_id') ?? caregiverId,
      relatedEventId: eventIdVal,
      elderlyUserId: ModelValidation.optionalString(json, 'elderly_user_id'),
      caregiverUserId: caregiverId,
      eventType: parsedType,
      title: ModelValidation.requireString(json, 'title'),
      body: messageText,
      severity: SafetyEventSeverity.fromId(
        ModelValidation.requireString(json, 'severity'),
      ),
      channel:
          ModelValidation.optionalString(json, 'channel') ?? 'local_alert',
      createdAt: parsedTimestamp,
      read: ModelValidation.requireBool(json, 'read', defaultValue: false),
      deliveredLocally: ModelValidation.requireBool(
        json,
        'delivered_locally',
        defaultValue: true,
      ),
      isSimulated: ModelValidation.requireBool(
        json,
        'is_simulated',
        defaultValue: false,
      ),
    );
  }
}
