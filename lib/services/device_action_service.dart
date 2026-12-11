import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Platform boundary for Android full-screen alarm ringtones, device calls,
/// and runtime location coordinates.
abstract class DeviceActionGateway {
  Future<bool> startAlarmRingtone();
  Future<bool> stopAlarmRingtone();
  Future<bool> makePhoneCall(String phoneNumber);
  Future<bool> requestPhoneCallPermission();
  Future<bool> requestLocationPermission();
  Future<({bool granted, double? latitude, double? longitude})>
      getCurrentLocation();
}

/// Android `MethodChannel` + `permission_handler` implementation.
class AndroidDeviceActionGateway implements DeviceActionGateway {
  AndroidDeviceActionGateway({
    MethodChannel? voiceChannel,
    MethodChannel? sensorChannel,
  }) : _voiceChannel =
           voiceChannel ?? const MethodChannel('com.nightwatch.nightwatch/voice'),
       _sensorChannel =
           sensorChannel ??
           const MethodChannel('com.nightwatch.nightwatch/sensors');

  final MethodChannel _voiceChannel;
  final MethodChannel _sensorChannel;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  Future<bool> startAlarmRingtone() async {
    if (!_isAndroid) return false;
    try {
      return await _voiceChannel.invokeMethod<bool>('startAlarmRingtone') ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> stopAlarmRingtone() async {
    if (!_isAndroid) return false;
    try {
      return await _voiceChannel.invokeMethod<bool>('stopAlarmRingtone') ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPhoneCallPermission() async {
    if (!_isAndroid) return false;
    try {
      final status = await Permission.phone.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> makePhoneCall(String phoneNumber) async {
    final trimmed = phoneNumber.trim();
    if (trimmed.isEmpty) return false;
    if (!_isAndroid) return true;
    try {
      final phoneStatus = await Permission.phone.status;
      if (!phoneStatus.isGranted) {
        await Permission.phone.request();
      }
      return await _voiceChannel.invokeMethod<bool>('makePhoneCall', {
            'phoneNumber': trimmed,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestLocationPermission() async {
    if (!_isAndroid) return false;
    try {
      final status = await Permission.locationWhenInUse.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<({bool granted, double? latitude, double? longitude})>
      getCurrentLocation() async {
    if (!_isAndroid) {
      return (granted: false, latitude: null, longitude: null);
    }
    try {
      final raw = await _sensorChannel.invokeMapMethod<String, dynamic>(
        'getCurrentLocation',
      );
      final granted = raw?['granted'] == true;
      final lat = (raw?['latitude'] as num?)?.toDouble();
      final lon = (raw?['longitude'] as num?)?.toDouble();
      return (granted: granted, latitude: lat, longitude: lon);
    } catch (_) {
      return (granted: false, latitude: null, longitude: null);
    }
  }
}
