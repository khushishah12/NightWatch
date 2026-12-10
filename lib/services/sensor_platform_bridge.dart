import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Normalized permission state surfaced to NightWatch UI & diagnostics.
enum SensorPermissionState {
  unknown('Unknown'),
  granted('Granted'),
  denied('Denied'),
  permanentlyDenied('Blocked in Settings'),
  restricted('Restricted');

  const SensorPermissionState(this.label);
  final String label;

  bool get isGranted => this == granted;
}

/// Hardware availability & battery exemption report from Android native APIs.
class NativeSensorCapabilities {
  const NativeSensorCapabilities({
    required this.accelerometerAvailable,
    required this.gyroscopeAvailable,
    required this.ignoringBatteryOptimizations,
    this.sdkInt,
  });

  final bool accelerometerAvailable;
  final bool gyroscopeAvailable;
  final bool ignoringBatteryOptimizations;
  final int? sdkInt;
}

/// Combined permission status snapshot.
class SensorPermissionBundle {
  const SensorPermissionBundle({
    required this.activityRecognition,
    required this.notification,
    required this.ignoringBatteryOptimizations,
  });

  final SensorPermissionState activityRecognition;
  final SensorPermissionState notification;
  final bool ignoringBatteryOptimizations;

  bool get isMotionPermissionGranted => activityRecognition.isGranted;
}

/// Abstraction over hardware sensor streams (`sensors_plus` in production).
abstract class SensorStreamSource {
  Stream<AccelerometerEvent> accelerometerStream(Duration samplingPeriod);
  Stream<GyroscopeEvent> gyroscopeStream(Duration samplingPeriod);
}

class SensorsPlusStreamSource implements SensorStreamSource {
  const SensorsPlusStreamSource();

  @override
  Stream<AccelerometerEvent> accelerometerStream(Duration samplingPeriod) {
    return accelerometerEventStream(samplingPeriod: samplingPeriod);
  }

  @override
  Stream<GyroscopeEvent> gyroscopeStream(Duration samplingPeriod) {
    return gyroscopeEventStream(samplingPeriod: samplingPeriod);
  }
}

/// Abstraction over Android native sensor capability queries, boot recovery flags,
/// and permission checks (`permission_handler` + `MethodChannel` in production).
abstract class SensorPlatformGateway {
  Future<NativeSensorCapabilities> queryCapabilities();
  Future<SensorPermissionBundle> checkPermissions();
  Future<SensorPermissionBundle> requestPermissions();
  Future<bool> requestIgnoreBatteryOptimizations();
  Future<bool> openAppNotificationOrPermissionSettings();
  Future<bool> consumePendingBootRecovery();
}

class AndroidSensorPlatformGateway implements SensorPlatformGateway {
  AndroidSensorPlatformGateway({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.nightwatch.nightwatch/sensors');

  final MethodChannel _channel;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  Future<NativeSensorCapabilities> queryCapabilities() async {
    if (!_isAndroid) {
      return const NativeSensorCapabilities(
        accelerometerAvailable: false,
        gyroscopeAvailable: false,
        ignoringBatteryOptimizations: true,
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'checkSensorAvailability',
      );
      final ignoringBattery =
          await _channel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          false;
      return NativeSensorCapabilities(
        accelerometerAvailable: result?['accelerometerAvailable'] as bool? ?? true,
        gyroscopeAvailable: result?['gyroscopeAvailable'] as bool? ?? false,
        ignoringBatteryOptimizations: ignoringBattery,
        sdkInt: result?['sdkInt'] as int?,
      );
    } on MissingPluginException {
      return const NativeSensorCapabilities(
        accelerometerAvailable: true,
        gyroscopeAvailable: true,
        ignoringBatteryOptimizations: false,
      );
    } on PlatformException {
      return const NativeSensorCapabilities(
        accelerometerAvailable: false,
        gyroscopeAvailable: false,
        ignoringBatteryOptimizations: false,
      );
    }
  }

  @override
  Future<SensorPermissionBundle> checkPermissions() async {
    if (!_isAndroid) {
      return const SensorPermissionBundle(
        activityRecognition: SensorPermissionState.restricted,
        notification: SensorPermissionState.restricted,
        ignoringBatteryOptimizations: true,
      );
    }

    try {
      final activity = await Permission.activityRecognition.status;
      final notif = await Permission.notification.status;
      final battery = await Permission.ignoreBatteryOptimizations.status;
      return SensorPermissionBundle(
        activityRecognition: _mapPermissionStatus(activity),
        notification: _mapPermissionStatus(notif),
        ignoringBatteryOptimizations: battery.isGranted,
      );
    } on MissingPluginException {
      return const SensorPermissionBundle(
        activityRecognition: SensorPermissionState.unknown,
        notification: SensorPermissionState.unknown,
        ignoringBatteryOptimizations: false,
      );
    }
  }

  @override
  Future<SensorPermissionBundle> requestPermissions() async {
    if (!_isAndroid) {
      return checkPermissions();
    }

    try {
      final statuses = await [
        Permission.activityRecognition,
        Permission.notification,
      ].request();
      final battery = await Permission.ignoreBatteryOptimizations.status;

      return SensorPermissionBundle(
        activityRecognition: _mapPermissionStatus(
          statuses[Permission.activityRecognition] ?? PermissionStatus.denied,
        ),
        notification: _mapPermissionStatus(
          statuses[Permission.notification] ?? PermissionStatus.denied,
        ),
        ignoringBatteryOptimizations: battery.isGranted,
      );
    } on MissingPluginException {
      return checkPermissions();
    }
  }

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'requestIgnoreBatteryOptimizations',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openAppNotificationOrPermissionSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> consumePendingBootRecovery() async {
    if (!_isAndroid) return false;
    try {
      final pending =
          await _channel.invokeMethod<bool>('getPendingBootRecovery') ?? false;
      if (pending) {
        await _channel.invokeMethod<bool>('clearPendingBootRecovery');
      }
      return pending;
    } catch (_) {
      return false;
    }
  }

  SensorPermissionState _mapPermissionStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return SensorPermissionState.granted;
    }
    if (status.isPermanentlyDenied) {
      return SensorPermissionState.permanentlyDenied;
    }
    if (status.isRestricted) {
      return SensorPermissionState.restricted;
    }
    return SensorPermissionState.denied;
  }
}
