import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Device hardware, OS, battery, and connectivity metadata attached to monitoring payloads.
class DeviceStatusModel {
  const DeviceStatusModel({
    required this.deviceId,
    this.platform = 'android',
    this.osVersion,
    this.appVersion = '1.0.0+1',
    this.batteryLevel,
    this.isCharging,
    this.networkStatus = 'unknown',
    required this.lastHeartbeatAt,
  });

  factory DeviceStatusModel.create({
    required String deviceId,
    String platform = 'android',
    String? osVersion,
    String appVersion = '1.0.0+1',
    int? batteryLevel,
    bool? isCharging,
    String networkStatus = 'online',
    DateTime? lastHeartbeatAt,
  }) {
    if (batteryLevel != null && (batteryLevel < 0 || batteryLevel > 100)) {
      throw RangeError.range(batteryLevel, 0, 100, 'batteryLevel');
    }
    return DeviceStatusModel(
      deviceId: ModelValidation.assertNonEmpty(deviceId, 'device_id'),
      platform: ModelValidation.assertNonEmpty(platform, 'platform'),
      osVersion: osVersion?.trim(),
      appVersion: ModelValidation.assertNonEmpty(appVersion, 'app_version'),
      batteryLevel: batteryLevel,
      isCharging: isCharging,
      networkStatus: ModelValidation.assertNonEmpty(
        networkStatus,
        'network_status',
      ),
      lastHeartbeatAt: (lastHeartbeatAt ?? DateTime.now()).toUtc(),
    );
  }

  final String deviceId;
  final String platform;
  final String? osVersion;
  final String appVersion;
  final int? batteryLevel;
  final bool? isCharging;
  final String networkStatus;
  final DateTime lastHeartbeatAt;

  Map<String, dynamic> toJson() {
    return {
      'device_id': deviceId,
      'platform': platform,
      'os_version': osVersion,
      'app_version': appVersion,
      'battery_level': batteryLevel,
      'is_charging': isCharging,
      'network_status': networkStatus,
      'last_heartbeat_at': DateTimeUtils.toUtcIsoString(lastHeartbeatAt),
    };
  }

  factory DeviceStatusModel.fromJson(Map<String, dynamic> json) {
    return DeviceStatusModel(
      deviceId: ModelValidation.requireString(json, 'device_id'),
      platform: ModelValidation.optionalString(json, 'platform') ?? 'android',
      osVersion: ModelValidation.optionalString(json, 'os_version'),
      appVersion:
          ModelValidation.optionalString(json, 'app_version') ?? '1.0.0+1',
      batteryLevel: ModelValidation.optionalInt(
        json,
        'battery_level',
        min: 0,
        max: 100,
      ),
      isCharging: ModelValidation.optionalBool(json, 'is_charging'),
      networkStatus:
          ModelValidation.optionalString(json, 'network_status') ?? 'unknown',
      lastHeartbeatAt: ModelValidation.requireDateTimeUtc(
        json,
        'last_heartbeat_at',
      ),
    );
  }
}
