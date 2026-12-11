import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nightwatch/core/constants/app_constants.dart';

/// Result returned when starting or stopping Android foreground monitoring.
class BackgroundMonitoringResult {
  const BackgroundMonitoringResult({
    required this.active,
    this.errorMessage,
  });

  final bool active;
  final String? errorMessage;
}

/// Abstraction over persistent Android foreground monitoring notifications.
abstract class BackgroundMonitoringGateway {
  Future<BackgroundMonitoringResult> startForegroundMonitoring({
    required bool activityRecognitionGranted,
    required String statusSubtitle,
  });

  Future<void> stopForegroundMonitoring();
}

/// Uses [FlutterLocalNotificationsPlugin] on Android to run a sticky ongoing
/// foreground service notification while elderly safety sensors are collecting.
class AndroidBackgroundMonitoringService
    implements BackgroundMonitoringGateway {
  AndroidBackgroundMonitoringService({
    FlutterLocalNotificationsPlugin? plugin,
    MethodChannel? sensorChannel,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _sensorChannel =
           sensorChannel ??
           const MethodChannel('com.nightwatch.nightwatch/sensors');

  final FlutterLocalNotificationsPlugin _plugin;
  final MethodChannel _sensorChannel;
  bool _initialized = false;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  Future<AndroidFlutterLocalNotificationsPlugin?> _ensureInitialized() async {
    if (!_isAndroid) return null;
    if (!_initialized) {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: initSettings);
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          AppConstants.foregroundNotificationChannelId,
          AppConstants.foregroundNotificationChannelName,
          description:
              'Persistent status notification while NightWatch monitors safety sensors.',
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
        ),
      );
      _initialized = true;
      return androidPlugin;
    }
    return _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
  }

  @override
  Future<BackgroundMonitoringResult> startForegroundMonitoring({
    required bool activityRecognitionGranted,
    required String statusSubtitle,
  }) async {
    if (!_isAndroid) {
      return const BackgroundMonitoringResult(
        active: false,
        errorMessage: 'Android foreground service is only available on Android.',
      );
    }

    try {
      final androidPlugin = await _ensureInitialized();
      if (androidPlugin == null) {
        return const BackgroundMonitoringResult(
          active: false,
          errorMessage: 'Android notification implementation unavailable.',
        );
      }

      final details = AndroidNotificationDetails(
        AppConstants.foregroundNotificationChannelId,
        AppConstants.foregroundNotificationChannelName,
        channelDescription:
            'Persistent status notification while NightWatch monitors safety sensors.',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        showWhen: false,
        category: AndroidNotificationCategory.service,
      );

      final serviceTypes = activityRecognitionGranted
          ? {AndroidServiceForegroundType.foregroundServiceTypeHealth}
          : {AndroidServiceForegroundType.foregroundServiceTypeDataSync};

      await androidPlugin.startForegroundService(
        id: AppConstants.foregroundNotificationId,
        title: 'NightWatch Monitoring Active',
        body: statusSubtitle,
        notificationDetails: details,
        startType: AndroidServiceStartType.startSticky,
        foregroundServiceTypes: serviceTypes,
      );
      try {
        await _sensorChannel.invokeMethod<bool>('acquireSensorWakeLock');
      } catch (_) {}
      return const BackgroundMonitoringResult(active: true);
    } on PlatformException catch (e) {
      return BackgroundMonitoringResult(
        active: false,
        errorMessage: e.message ?? 'Unable to start Android foreground service.',
      );
    } on MissingPluginException {
      return const BackgroundMonitoringResult(
        active: false,
        errorMessage: 'Notification plugin not registered in current environment.',
      );
    } catch (e) {
      return BackgroundMonitoringResult(
        active: false,
        errorMessage: 'Foreground service error: $e',
      );
    }
  }

  @override
  Future<void> stopForegroundMonitoring() async {
    if (!_isAndroid) return;
    try {
      final androidPlugin = await _ensureInitialized();
      await androidPlugin?.stopForegroundService();
      await _sensorChannel.invokeMethod<bool>('releaseSensorWakeLock');
    } catch (_) {
      // Safe best-effort cleanup when stopping service.
    }
  }
}
