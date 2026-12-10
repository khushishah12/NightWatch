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
    );
  }
}
