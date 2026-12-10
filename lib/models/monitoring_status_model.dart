import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Current monitoring capability and runtime state on an elderly user's device.
class MonitoringStatusModel {
  const MonitoringStatusModel({
    required this.statusId,
    required this.userId,
    required this.deviceId,
    required this.status,
    this.accelerometerAvailable = true,
    this.gyroscopeAvailable = true,
    this.permissionsGranted = true,
    this.pauseReason,
    required this.updatedAt,
  });

  factory MonitoringStatusModel.create({
    String? statusId,
    required String userId,
    required String deviceId,
    required MonitoringState status,
    bool accelerometerAvailable = true,
    bool gyroscopeAvailable = true,
    bool permissionsGranted = true,
    String? pauseReason,
    DateTime? updatedAt,
  }) {
    return MonitoringStatusModel(
      statusId: ModelValidation.ensureUniqueId(statusId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      deviceId: ModelValidation.assertNonEmpty(deviceId, 'device_id'),
      status: status,
      accelerometerAvailable: accelerometerAvailable,
      gyroscopeAvailable: gyroscopeAvailable,
      permissionsGranted: permissionsGranted,
      pauseReason: pauseReason?.trim(),
      updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
    );
  }

  final String statusId;
  final String userId;
  final String deviceId;
  final MonitoringState status;
  final bool accelerometerAvailable;
  final bool gyroscopeAvailable;
  final bool permissionsGranted;
  final String? pauseReason;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() {
    return {
      'status_id': statusId,
      'user_id': userId,
      'device_id': deviceId,
      'status': status.id,
      'accelerometer_available': accelerometerAvailable,
      'gyroscope_available': gyroscopeAvailable,
      'permissions_granted': permissionsGranted,
      'pause_reason': pauseReason,
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory MonitoringStatusModel.fromJson(Map<String, dynamic> json) {
    return MonitoringStatusModel(
      statusId: ModelValidation.requireString(json, 'status_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      deviceId: ModelValidation.requireString(json, 'device_id'),
      status: MonitoringState.fromId(
        ModelValidation.requireString(json, 'status'),
      ),
      accelerometerAvailable: ModelValidation.requireBool(
        json,
        'accelerometer_available',
        defaultValue: true,
      ),
      gyroscopeAvailable: ModelValidation.requireBool(
        json,
        'gyroscope_available',
        defaultValue: true,
      ),
      permissionsGranted: ModelValidation.requireBool(
        json,
        'permissions_granted',
        defaultValue: true,
      ),
      pauseReason: ModelValidation.optionalString(json, 'pause_reason'),
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}
