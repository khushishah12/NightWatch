import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nightwatch/core/configuration/app_config.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/services/notification_service.dart';

/// Abstraction over platform local alert presentation so unit tests stay isolated.
abstract class LocalAlertDisplayGateway {
  Future<void> showCaregiverAlertNotification({
    required int id,
    required String title,
    required String body,
  });
}

class AndroidLocalAlertDisplayGateway implements LocalAlertDisplayGateway {
  AndroidLocalAlertDisplayGateway({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  Future<void> showCaregiverAlertNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_isAndroid) return;
    try {
      if (!_initialized) {
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          ),
        );
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.createNotificationChannel(
          AndroidNotificationChannel(
            AppConfig.development.localNotificationChannelId,
            AppConfig.development.localNotificationChannelName,
            description: 'Local demo caregiver notifications for safety alerts.',
            importance: Importance.high,
          ),
        );
        _initialized = true;
      }

      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AppConfig.development.localNotificationChannelId,
            AppConfig.development.localNotificationChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {
      // Safe best-effort local notification; queue persistence already succeeded.
    }
  }
}

/// Manages local caregiver notification persistence and local Android demo alerts,
/// delegating payload generation & delivery cleanly to [NotificationService].
class CaregiverNotificationQueueService {
  CaregiverNotificationQueueService({
    required NotificationRepository notificationRepository,
    LocalAlertDisplayGateway? displayGateway,
    NotificationService? notificationService,
  }) : _notificationRepo = notificationRepository,
       _service =
           notificationService ??
           NotificationService(
             notificationRepository: notificationRepository,
             deliveryGateway: DisplayGatewayAdapter(
               displayGateway ?? AndroidLocalAlertDisplayGateway(),
             ),
           );

  final NotificationRepository _notificationRepo;
  final NotificationService _service;

  Future<NotificationModel> queueAlert({
    required SafetyEventModel event,
    required String caregiverUserId,
    required String elderlyDisplayName,
    String? titleOverride,
    String? bodyOverride,
  }) {
    return _service.dispatchLocalNotification(
      event: event,
      caregiverUserId: caregiverUserId,
      elderlyDisplayName: elderlyDisplayName,
      titleOverride: titleOverride,
      bodyOverride: bodyOverride,
    );
  }

  List<NotificationModel> getQueuedNotifications({
    String? userId,
    bool unreadOnly = false,
  }) {
    return _notificationRepo.getNotifications(
      userId: userId,
      unreadOnly: unreadOnly,
    );
  }

  Future<NotificationModel?> markRead(String notificationId) {
    return _notificationRepo.markAsRead(notificationId);
  }
}
