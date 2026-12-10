import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Structured safety or welfare incident event ready for local persistence and future cloud ingestion.
class SafetyEventModel {
  const SafetyEventModel({
    required this.eventId,
    required this.userId,
    required this.eventType,
    required this.severity,
    required this.timestamp,
    required this.description,
    required this.detectionSource,
    this.acknowledged = false,
    this.resolved = false,
    required this.dataSource,
    this.requiresCaregiverAttention = false,
    this.deduplicationKey,
    this.relatedEventId,
    this.welfareCheckResponse,
    this.welfareCheckRespondedAt,
    this.acknowledgedAt,
    this.resolvedAt,
  });

  factory SafetyEventModel.create({
    String? eventId,
    required String userId,
    required SafetyEventType eventType,
    required SafetyEventSeverity severity,
    DateTime? timestamp,
    required String description,
    required String detectionSource,
    bool acknowledged = false,
    bool resolved = false,
    required DataSource dataSource,
    bool requiresCaregiverAttention = false,
    String? deduplicationKey,
    String? relatedEventId,
    String? welfareCheckResponse,
    DateTime? welfareCheckRespondedAt,
    DateTime? acknowledgedAt,
    DateTime? resolvedAt,
  }) {
    return SafetyEventModel(
      eventId: ModelValidation.ensureUniqueId(eventId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      eventType: eventType,
      severity: severity,
      timestamp: (timestamp ?? DateTime.now()).toUtc(),
      description: ModelValidation.assertNonEmpty(description, 'description'),
      detectionSource: ModelValidation.assertNonEmpty(
        detectionSource,
        'detection_source',
      ),
      acknowledged: acknowledged,
      resolved: resolved,
      dataSource: dataSource,
      requiresCaregiverAttention: requiresCaregiverAttention,
      deduplicationKey: deduplicationKey?.trim(),
      relatedEventId: relatedEventId?.trim(),
      welfareCheckResponse: welfareCheckResponse?.trim(),
      welfareCheckRespondedAt: welfareCheckRespondedAt?.toUtc(),
      acknowledgedAt: acknowledgedAt?.toUtc(),
      resolvedAt: resolvedAt?.toUtc(),
    );
  }

  final String eventId;
  final String userId;
  final SafetyEventType eventType;
  final SafetyEventSeverity severity;
  final DateTime timestamp;
  final String description;
  final String detectionSource;
  final bool acknowledged;
  final bool resolved;
  final DataSource dataSource;
  final bool requiresCaregiverAttention;
  final String? deduplicationKey;
  final String? relatedEventId;
  final String? welfareCheckResponse;
  final DateTime? welfareCheckRespondedAt;
  final DateTime? acknowledgedAt;
  final DateTime? resolvedAt;

  SafetyEventModel copyWith({
    String? eventId,
    String? userId,
    SafetyEventType? eventType,
    SafetyEventSeverity? severity,
    DateTime? timestamp,
    String? description,
    String? detectionSource,
    bool? acknowledged,
    bool? resolved,
    DataSource? dataSource,
    bool? requiresCaregiverAttention,
    String? deduplicationKey,
    String? relatedEventId,
    String? welfareCheckResponse,
    DateTime? welfareCheckRespondedAt,
    DateTime? acknowledgedAt,
    DateTime? resolvedAt,
  }) {
    return SafetyEventModel(
      eventId: eventId ?? this.eventId,
      userId: userId ?? this.userId,
      eventType: eventType ?? this.eventType,
      severity: severity ?? this.severity,
      timestamp: timestamp ?? this.timestamp,
      description: description ?? this.description,
      detectionSource: detectionSource ?? this.detectionSource,
      acknowledged: acknowledged ?? this.acknowledged,
      resolved: resolved ?? this.resolved,
      dataSource: dataSource ?? this.dataSource,
      requiresCaregiverAttention:
          requiresCaregiverAttention ?? this.requiresCaregiverAttention,
      deduplicationKey: deduplicationKey ?? this.deduplicationKey,
      relatedEventId: relatedEventId ?? this.relatedEventId,
      welfareCheckResponse: welfareCheckResponse ?? this.welfareCheckResponse,
      welfareCheckRespondedAt:
          welfareCheckRespondedAt ?? this.welfareCheckRespondedAt,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'event_id': eventId,
      'user_id': userId,
      'event_type': eventType.id,
      'severity': severity.id,
      'timestamp': DateTimeUtils.toUtcIsoString(timestamp),
      'description': description,
      'detection_source': detectionSource,
      'acknowledged': acknowledged,
      'resolved': resolved,
      'data_source': dataSource.id,
      'requires_caregiver_attention': requiresCaregiverAttention,
      if (deduplicationKey != null) 'deduplication_key': deduplicationKey,
      if (relatedEventId != null) 'related_event_id': relatedEventId,
      if (welfareCheckResponse != null)
        'welfare_check_response': welfareCheckResponse,
      if (welfareCheckRespondedAt != null)
        'welfare_check_responded_at': DateTimeUtils.toUtcIsoString(
          welfareCheckRespondedAt!,
        ),
      if (acknowledgedAt != null)
        'acknowledged_at': DateTimeUtils.toUtcIsoString(acknowledgedAt!),
      if (resolvedAt != null)
        'resolved_at': DateTimeUtils.toUtcIsoString(resolvedAt!),
    };
  }

  factory SafetyEventModel.fromJson(Map<String, dynamic> json) {
    return SafetyEventModel(
      eventId: ModelValidation.requireString(json, 'event_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      eventType: SafetyEventType.fromId(
        ModelValidation.requireString(json, 'event_type'),
      ),
      severity: SafetyEventSeverity.fromId(
        ModelValidation.requireString(json, 'severity'),
      ),
      timestamp: ModelValidation.requireDateTimeUtc(json, 'timestamp'),
      description: ModelValidation.requireString(json, 'description'),
      detectionSource: ModelValidation.requireString(json, 'detection_source'),
      acknowledged: ModelValidation.requireBool(
        json,
        'acknowledged',
        defaultValue: false,
      ),
      resolved: ModelValidation.requireBool(
        json,
        'resolved',
        defaultValue: false,
      ),
      dataSource: DataSource.fromId(
        ModelValidation.requireString(json, 'data_source'),
      ),
      requiresCaregiverAttention: ModelValidation.requireBool(
        json,
        'requires_caregiver_attention',
        defaultValue: false,
      ),
      deduplicationKey: ModelValidation.optionalString(json, 'deduplication_key'),
      relatedEventId: ModelValidation.optionalString(json, 'related_event_id'),
      welfareCheckResponse: ModelValidation.optionalString(
        json,
        'welfare_check_response',
      ),
      welfareCheckRespondedAt: ModelValidation.optionalDateTimeUtc(
        json,
        'welfare_check_responded_at',
      ),
      acknowledgedAt: ModelValidation.optionalDateTimeUtc(
        json,
        'acknowledged_at',
      ),
      resolvedAt: ModelValidation.optionalDateTimeUtc(json, 'resolved_at'),
    );
  }
}
