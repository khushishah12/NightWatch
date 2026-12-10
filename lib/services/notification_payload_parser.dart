import 'dart:convert';

import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/notification_model.dart';

/// Parses and formats structured NightWatch notification payloads, including
/// direct JSON payloads and future AWS SNS Notification envelope wrappers.
class NotificationPayloadParser {
  const NotificationPayloadParser();

  /// Produces the canonical 9-field NightWatch notification payload JSON map.
  Map<String, dynamic> toStructuredPayload(NotificationModel notification) {
    return notification.toStructuredPayloadJson();
  }

  /// Encodes [notification] into formatted JSON matching the Phase 7 schema.
  String encodeStructuredPayload(NotificationModel notification) {
    return jsonEncode(toStructuredPayload(notification));
  }

  /// Parses a raw JSON payload string (either direct NightWatch JSON or an
  /// AWS SNS `Type: Notification` envelope wrapping JSON inside `Message`).
  NotificationModel parseRawJson(
    String rawJson, {
    bool? deliveredLocallyOverride,
  }) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) {
      throw const FormatException('Notification payload must be a JSON object.');
    }
    return parseMap(
      ModelValidation.coerceMap(decoded),
      deliveredLocallyOverride: deliveredLocallyOverride,
    );
  }

  /// Unwraps either direct NightWatch JSON maps or AWS SNS envelope maps into
  /// a validated [NotificationModel] without changing downstream caregiver UI.
  NotificationModel parseMap(
    Map<String, dynamic> payload, {
    bool? deliveredLocallyOverride,
  }) {
    final unwrapped = _unwrapSnsEnvelopeIfPresent(payload);
    final model = NotificationModel.fromJson(unwrapped);
    if (deliveredLocallyOverride != null) {
      return model.copyWith(deliveredLocally: deliveredLocallyOverride);
    }
    return model;
  }

  Map<String, dynamic> _unwrapSnsEnvelopeIfPresent(
    Map<String, dynamic> payload,
  ) {
    final messageField = payload['Message'];
    final looksLikeSns =
        payload.containsKey('MessageId') ||
        payload['Type'] == 'Notification' ||
        (messageField != null && !payload.containsKey('notification_id'));

    if (!looksLikeSns || messageField == null) {
      return payload;
    }

    if (messageField is Map) {
      return ModelValidation.coerceMap(messageField);
    }

    if (messageField is String) {
      final inner = jsonDecode(messageField);
      if (inner is Map) {
        final coerced = ModelValidation.coerceMap(inner);
        // Carry top-level SNS timestamp/subject fallback if omitted inside Message.
        coerced.putIfAbsent('timestamp', () => payload['Timestamp']);
        if (payload['Subject'] is String && !coerced.containsKey('title')) {
          coerced['title'] = payload['Subject'];
        }
        return coerced;
      }
    }

    throw const FormatException(
      'SNS envelope Message could not be parsed as NightWatch notification JSON.',
    );
  }
}
