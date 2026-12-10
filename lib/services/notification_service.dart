import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nightwatch/core/configuration/app_config.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/notification_payload_parser.dart';

/// Delivery boundary keeping notification payload generation completely decoupled
/// from local or future remote (AWS SNS) delivery channels.
abstract class NotificationDeliveryGateway {
  Future<void> deliverLocally(NotificationModel notification);
}

/// Delivers NightWatch alerts strictly to this device's local notification shade.
///
/// Does not invoke AWS SNS or claim delivery to remote devices.
class LocalFlutterNotificationGateway implements NotificationDeliveryGateway {
  LocalFlutterNotificationGateway({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  Future<void> deliverLocally(NotificationModel notification) async {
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
            description: 'Local NightWatch caregiver notifications.',
            importance: Importance.high,
          ),
        );
        _initialized = true;
      }

      await _plugin.show(
        id: notification.notificationId.hashCode & 0x7fffffff,
        title: notification.isSimulated
            ? '[Simulated] ${notification.title}'
            : notification.title,
        body: notification.body,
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
      // Safe best-effort local notification; inbox persistence still succeeds.
    }
  }
}

/// Adapts Phase 6 [LocalAlertDisplayGateway] into [NotificationDeliveryGateway]
/// so existing test fakes continue working seamlessly.
class DisplayGatewayAdapter implements NotificationDeliveryGateway {
  const DisplayGatewayAdapter(this._legacyGateway);

  final LocalAlertDisplayGateway _legacyGateway;

  @override
  Future<void> deliverLocally(NotificationModel notification) {
    return _legacyGateway.showCaregiverAlertNotification(
      id: notification.notificationId.hashCode & 0x7fffffff,
      title: notification.title,
      body: notification.body,
    );
  }
}

/// Coordinates NightWatch caregiver notification generation, structured JSON
/// serialization, local inbox storage, and local notification delivery.
class NotificationService {
  NotificationService({
    required NotificationRepository notificationRepository,
    NotificationPayloadParser payloadParser = const NotificationPayloadParser(),
    NotificationDeliveryGateway? deliveryGateway,
  }) : _notificationRepo = notificationRepository,
       _parser = payloadParser,
       _deliveryGateway =
           deliveryGateway ?? LocalFlutterNotificationGateway();

  final NotificationRepository _notificationRepo;
  final NotificationPayloadParser _parser;
  final NotificationDeliveryGateway _deliveryGateway;

  static const Set<SafetyEventType> notifiableEventTypes = {
    SafetyEventType.possibleFallLikeEvent,
    SafetyEventType.unusualInactivity,
    SafetyEventType.unansweredWelfarePrompt,
    SafetyEventType.emergencySos,
    SafetyEventType.deviceOffline,
    SafetyEventType.monitoringUnavailable,
  };

  /// Pure notification payload generation (decoupled from any delivery mechanism).
  NotificationModel generateNotificationForEvent({
    required SafetyEventModel event,
    required String caregiverUserId,
    required String elderlyDisplayName,
    String? titleOverride,
    String? bodyOverride,
    bool? isSimulatedOverride,
  }) {
    final isSimulated =
        isSimulatedOverride ?? (event.dataSource == DataSource.simulated);
    final defaultTitle = _defaultTitleFor(event.eventType, elderlyDisplayName);
    final rawTitle = titleOverride ?? defaultTitle;
    final title = isSimulated && !rawTitle.startsWith('[Simulated]')
        ? '$rawTitle (Simulated)'
        : rawTitle;
    final body = bodyOverride ?? event.description;

    return NotificationModel.create(
      userId: caregiverUserId,
      relatedEventId: event.eventId,
      elderlyUserId: event.userId,
      caregiverUserId: caregiverUserId,
      eventType: event.eventType,
      title: title,
      body: body,
      severity: event.severity,
      channel: isSimulated
          ? 'local_simulation'
          : AppConfig.development.localNotificationChannelId,
      createdAt: event.timestamp,
      deliveredLocally: true,
      isSimulated: isSimulated,
    );
  }

  /// Generates, persists locally in the in-app inbox, and delivers locally.
  Future<NotificationModel> dispatchLocalNotification({
    required SafetyEventModel event,
    required String caregiverUserId,
    required String elderlyDisplayName,
    String? titleOverride,
    String? bodyOverride,
    bool? isSimulatedOverride,
  }) async {
    final model = generateNotificationForEvent(
      event: event,
      caregiverUserId: caregiverUserId,
      elderlyDisplayName: elderlyDisplayName,
      titleOverride: titleOverride,
      bodyOverride: bodyOverride,
      isSimulatedOverride: isSimulatedOverride,
    );
    await _notificationRepo.saveNotification(model);
    await _deliveryGateway.deliverLocally(model);
    return model;
  }

  /// Parses an incoming JSON payload (direct or future AWS SNS format) and
  /// stores it in the local inbox identically to locally generated alerts.
  Future<NotificationModel> ingestStructuredPayload(
    Map<String, dynamic> payload,
  ) async {
    final model = _parser.parseMap(payload);
    await _notificationRepo.saveNotification(model);
    await _deliveryGateway.deliverLocally(model);
    return model;
  }

  Map<String, dynamic> buildStructuredJson(NotificationModel notification) {
    return _parser.toStructuredPayload(notification);
  }

  List<NotificationModel> getInboxNotifications({
    String? caregiverUserId,
    bool unreadOnly = false,
  }) {
    return _notificationRepo.getNotifications(
      userId: caregiverUserId,
      unreadOnly: unreadOnly,
    );
  }

  Future<NotificationModel?> markRead(String notificationId) {
    return _notificationRepo.markAsRead(notificationId);
  }

  Future<void> markAllRead({String? caregiverUserId}) {
    return _notificationRepo.markAllAsRead(userId: caregiverUserId);
  }

  String _defaultTitleFor(SafetyEventType type, String elderlyDisplayName) {
    return switch (type) {
      SafetyEventType.possibleFallLikeEvent =>
        'Possible fall-like event — $elderlyDisplayName',
      SafetyEventType.unusualInactivity =>
        'Unusual inactivity — $elderlyDisplayName',
      SafetyEventType.unansweredWelfarePrompt =>
        'Welfare check unanswered — $elderlyDisplayName',
      SafetyEventType.emergencySos => 'Emergency SOS — $elderlyDisplayName',
      SafetyEventType.deviceOffline => 'Device offline — $elderlyDisplayName',
      SafetyEventType.monitoringUnavailable =>
        'Monitoring unavailable — $elderlyDisplayName',
      _ => '${type.displayLabel} — $elderlyDisplayName',
    };
  }
}
