import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Persisted local caregiver/elderly notification entry.
class NotificationModel {
  const NotificationModel({
    required this.notificationId,
    required this.userId,
    this.relatedEventId,
    required this.title,
    required this.body,
    required this.severity,
    this.channel = 'local_alert',
    required this.createdAt,
    this.read = false,
    this.deliveredLocally = true,
  });

  factory NotificationModel.create({
    String? notificationId,
    required String userId,
    String? relatedEventId,
    required String title,
    required String body,
    required SafetyEventSeverity severity,
    String channel = 'local_alert',
    DateTime? createdAt,
    bool read = false,
    bool deliveredLocally = true,
  }) {
    return NotificationModel(
      notificationId: ModelValidation.ensureUniqueId(notificationId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      relatedEventId: relatedEventId?.trim(),
      title: ModelValidation.assertNonEmpty(title, 'title'),
      body: ModelValidation.assertNonEmpty(body, 'body'),
      severity: severity,
      channel: ModelValidation.assertNonEmpty(channel, 'channel'),
      createdAt: (createdAt ?? DateTime.now()).toUtc(),
      read: read,
      deliveredLocally: deliveredLocally,
    );
  }

  final String notificationId;
  final String userId;
  final String? relatedEventId;
  final String title;
  final String body;
  final SafetyEventSeverity severity;
  final String channel;
  final DateTime createdAt;
  final bool read;
  final bool deliveredLocally;

  NotificationModel copyWith({
    bool? read,
    bool? deliveredLocally,
  }) {
    return NotificationModel(
      notificationId: notificationId,
      userId: userId,
      relatedEventId: relatedEventId,
      title: title,
      body: body,
      severity: severity,
      channel: channel,
      createdAt: createdAt,
      read: read ?? this.read,
      deliveredLocally: deliveredLocally ?? this.deliveredLocally,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'notification_id': notificationId,
      'user_id': userId,
      'related_event_id': relatedEventId,
      'title': title,
      'body': body,
      'severity': severity.id,
      'channel': channel,
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
      'read': read,
      'delivered_locally': deliveredLocally,
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      notificationId: ModelValidation.requireString(json, 'notification_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      relatedEventId: ModelValidation.optionalString(json, 'related_event_id'),
      title: ModelValidation.requireString(json, 'title'),
      body: ModelValidation.requireString(json, 'body'),
      severity: SafetyEventSeverity.fromId(
        ModelValidation.requireString(json, 'severity'),
      ),
      channel:
          ModelValidation.optionalString(json, 'channel') ?? 'local_alert',
      createdAt: ModelValidation.requireDateTimeUtc(json, 'created_at'),
      read: ModelValidation.requireBool(json, 'read', defaultValue: false),
      deliveredLocally: ModelValidation.requireBool(
        json,
        'delivered_locally',
        defaultValue: true,
      ),
    );
  }
}
