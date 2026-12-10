import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Structured 3-axis smartphone sensor reading (accelerometer or gyroscope).
class SensorReadingModel {
  const SensorReadingModel({
    required this.recordId,
    required this.userId,
    required this.deviceId,
    required this.sensorType,
    required this.timestamp,
    required this.x,
    required this.y,
    required this.z,
    required this.unit,
    required this.dataSource,
  });

  factory SensorReadingModel.create({
    String? recordId,
    required String userId,
    required String deviceId,
    required SensorType sensorType,
    DateTime? timestamp,
    required double x,
    required double y,
    required double z,
    String? unit,
    required DataSource dataSource,
  }) {
    if (!x.isFinite || !y.isFinite || !z.isFinite) {
      throw ArgumentError('Sensor axis values (x, y, z) must be finite numbers.');
    }
    return SensorReadingModel(
      recordId: ModelValidation.ensureUniqueId(recordId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      deviceId: ModelValidation.assertNonEmpty(deviceId, 'device_id'),
      sensorType: sensorType,
      timestamp: (timestamp ?? DateTime.now()).toUtc(),
      x: x,
      y: y,
      z: z,
      unit: (unit == null || unit.trim().isEmpty)
          ? sensorType.defaultUnit
          : unit.trim(),
      dataSource: dataSource,
    );
  }

  final String recordId;
  final String userId;
  final String deviceId;
  final SensorType sensorType;
  final DateTime timestamp;
  final double x;
  final double y;
  final double z;
  final String unit;
  final DataSource dataSource;

  bool get isSimulated => dataSource == DataSource.simulated;

  SensorReadingModel copyWith({
    String? recordId,
    String? userId,
    String? deviceId,
    SensorType? sensorType,
    DateTime? timestamp,
    double? x,
    double? y,
    double? z,
    String? unit,
    DataSource? dataSource,
  }) {
    return SensorReadingModel(
      recordId: recordId ?? this.recordId,
      userId: userId ?? this.userId,
      deviceId: deviceId ?? this.deviceId,
      sensorType: sensorType ?? this.sensorType,
      timestamp: timestamp ?? this.timestamp,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      unit: unit ?? this.unit,
      dataSource: dataSource ?? this.dataSource,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'record_id': recordId,
      'user_id': userId,
      'device_id': deviceId,
      'sensor_type': sensorType.id,
      'timestamp': DateTimeUtils.toUtcIsoString(timestamp),
      'x': x,
      'y': y,
      'z': z,
      'unit': unit,
      'data_source': dataSource.id,
    };
  }

  factory SensorReadingModel.fromJson(Map<String, dynamic> json) {
    final sensorType = SensorType.fromId(
      ModelValidation.requireString(json, 'sensor_type'),
    );
    return SensorReadingModel(
      recordId: ModelValidation.requireString(json, 'record_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      deviceId: ModelValidation.requireString(json, 'device_id'),
      sensorType: sensorType,
      timestamp: ModelValidation.requireDateTimeUtc(json, 'timestamp'),
      x: ModelValidation.requireDouble(json, 'x'),
      y: ModelValidation.requireDouble(json, 'y'),
      z: ModelValidation.requireDouble(json, 'z'),
      unit:
          ModelValidation.optionalString(json, 'unit') ?? sensorType.defaultUnit,
      dataSource: DataSource.fromId(
        ModelValidation.requireString(json, 'data_source'),
      ),
    );
  }
}
