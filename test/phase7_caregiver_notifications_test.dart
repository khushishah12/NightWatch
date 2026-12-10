import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/models/connection_models.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/connection_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/notification_payload_parser.dart';
import 'package:nightwatch/services/notification_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationDeliveryGateway implements NotificationDeliveryGateway {
  final List<NotificationModel> delivered = [];

  @override
  Future<void> deliverLocally(NotificationModel notification) async {
    delivered.add(notification);
  }
}

class _FakeAlertDisplayGateway implements LocalAlertDisplayGateway {
  final List<String> titles = [];

  @override
  Future<void> showCaregiverAlertNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    titles.add(title);
  }
}

class _TestSensorStreamSource implements SensorStreamSource {
  final accelController = StreamController<AccelerometerEvent>.broadcast();
  final gyroController = StreamController<GyroscopeEvent>.broadcast();

  @override
  Stream<AccelerometerEvent> accelerometerStream(Duration samplingPeriod) =>
      accelController.stream;

  @override
  Stream<GyroscopeEvent> gyroscopeStream(Duration samplingPeriod) =>
      gyroController.stream;
}

class _TestPlatformGateway implements SensorPlatformGateway {
  @override
  Future<SensorPermissionBundle> checkPermissions() async =>
      const SensorPermissionBundle(
        activityRecognition: SensorPermissionState.granted,
        notification: SensorPermissionState.granted,
        ignoringBatteryOptimizations: true,
      );

  @override
  Future<bool> consumePendingBootRecovery() async => false;

  @override
  Future<bool> openAppNotificationOrPermissionSettings() async => true;

  @override
  Future<NativeSensorCapabilities> queryCapabilities() async =>
      const NativeSensorCapabilities(
        accelerometerAvailable: true,
        gyroscopeAvailable: true,
        ignoringBatteryOptimizations: true,
      );

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async => true;

  @override
  Future<SensorPermissionBundle> requestPermissions() => checkPermissions();
}

class _TestBackgroundGateway implements BackgroundMonitoringGateway {
  @override
  Future<BackgroundMonitoringResult> startForegroundMonitoring({
    required bool activityRecognitionGranted,
    required String statusSubtitle,
  }) async => const BackgroundMonitoringResult(active: true);

  @override
  Future<void> stopForegroundMonitoring() async {}
}

void main() {
  late Directory hiveDir;
  late LocalDatabaseService database;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;
  late LocalConnectionRepository connectionRepo;
  late LocalNotificationRepository notificationRepo;
  late SafetyEventRepository eventRepo;
  late _FakeNotificationDeliveryGateway deliveryGateway;
  late NotificationService notificationService;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_p7_hive_');
    Hive.init(hiveDir.path);

    settingsBox = await Hive.openBox<dynamic>(AppConstants.settingsBoxName);
    sessionBox = await Hive.openBox<dynamic>(AppConstants.sessionBoxName);
    database = LocalDatabaseService.fromHiveBoxes(
      profilesBox: await Hive.openBox<dynamic>(AppConstants.profilesBoxName),
      sensorReadingsBox: await Hive.openBox<dynamic>(
        AppConstants.sensorReadingsBoxName,
      ),
      activitySummariesBox: await Hive.openBox<dynamic>(
        AppConstants.activitySummariesBoxName,
      ),
      safetyEventsBox: await Hive.openBox<dynamic>(
        AppConstants.safetyEventsBoxName,
      ),
      notificationsBox: await Hive.openBox<dynamic>(
        AppConstants.notificationsBoxName,
      ),
      checkInsBox: await Hive.openBox<dynamic>(AppConstants.checkInsBoxName),
      syncQueueBox: await Hive.openBox<dynamic>(AppConstants.syncQueueBoxName),
      statusBox: await Hive.openBox<dynamic>(AppConstants.statusBoxName),
    );
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (hiveDir.existsSync()) await hiveDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await database.clearAll();
    await settingsBox.clear();
    await sessionBox.clear();
    connectionRepo = LocalConnectionRepository(database: database);
    notificationRepo = LocalNotificationRepository(database: database);
    eventRepo = SafetyEventRepository(database: database);
    deliveryGateway = _FakeNotificationDeliveryGateway();
    notificationService = NotificationService(
      notificationRepository: notificationRepo,
      deliveryGateway: deliveryGateway,
    );
  });

  group('Phase 7 Local Connection Repository & Consent Workflows', () {
    test(
      'supports code generation, request approval, rejection, consent revocation, and multiple elderly profiles',
      () async {
        // Elderly 1 generates code
        final code1 = await connectionRepo.generateConnectionCode(
          elderlyUserId: 'elderly_001',
          elderlyName: 'Arthur Miller',
          elderlyRelationship: 'Father',
        );
        expect(code1.code, startsWith('NW-'));
        expect(
          connectionRepo.getActiveConnectionCode(elderlyUserId: 'elderly_001')?.code,
          code1.code,
        );

        // Elderly 2 generates code
        final code2 = await connectionRepo.generateConnectionCode(
          elderlyUserId: 'elderly_002',
          elderlyName: 'Evelyn Carter',
          elderlyRelationship: 'Aunt',
        );

        // Caregiver submits requests for both codes + a third one that will be rejected
        final req1 = await connectionRepo.requestAccessByCode(
          code: code1.code,
          caregiverUserId: 'caregiver_001',
          caregiverName: 'Sarah Miller',
          caregiverRelationship: 'Daughter',
        );
        final req2 = await connectionRepo.requestAccessByCode(
          code: code2.code,
          caregiverUserId: 'caregiver_001',
          caregiverName: 'Sarah Miller',
          caregiverRelationship: 'Niece',
        );
        final reqReject = await connectionRepo.requestAccessByCode(
          code: code1.code,
          caregiverUserId: 'caregiver_999',
          caregiverName: 'Unknown Caller',
          caregiverRelationship: 'Acquaintance',
        );

        expect(
          connectionRepo.getIncomingRequestsForElderly('elderly_001'),
          hasLength(2),
        );

        // Approve both elderly profiles (Arthur & Evelyn)
        final approved1 = await connectionRepo.approveRequest(
          req1.connectionId,
          isPrimary: true,
          shareCheckIns: true,
          shareActivitySummaries: false,
        );
        final approved2 = await connectionRepo.approveRequest(req2.connectionId);
        expect(approved1?.status, ConnectionLinkStatus.approved);
        expect(approved1?.shareActivitySummaries, isFalse);
        expect(approved2?.status, ConnectionLinkStatus.approved);

        // Reject Unknown Caller
        final rejected = await connectionRepo.rejectRequest(
          reqReject.connectionId,
        );
        expect(rejected?.status, ConnectionLinkStatus.rejected);

        // Multiple elderly profiles approved for caregiver_001
        final approvedForCaregiver = connectionRepo
            .getApprovedElderlyForCaregiver('caregiver_001');
        expect(approvedForCaregiver, hasLength(2));
        expect(
          approvedForCaregiver.map((e) => e.elderlyName),
          containsAll(['Arthur Miller', 'Evelyn Carter']),
        );

        // Revoke consent for Evelyn -> disappears from approved list
        final revoked = await connectionRepo.revokeConsent(req2.connectionId);
        expect(revoked?.status, ConnectionLinkStatus.revoked);
        final afterRevoke = connectionRepo.getApprovedElderlyForCaregiver(
          'caregiver_001',
        );
        expect(afterRevoke, hasLength(1));
        expect(afterRevoke.single.elderlyName, 'Arthur Miller');
      },
    );
  });

  group('Phase 7 NotificationService, Parser (Direct + SNS Envelope), & Inbox', () {
    test(
      'generates structured 9-key JSON notifications for all 6 event types and separates generation from delivery',
      () async {
        const parser = NotificationPayloadParser();
        final types = [
          (SafetyEventType.possibleFallLikeEvent, SafetyEventSeverity.high),
          (SafetyEventType.unusualInactivity, SafetyEventSeverity.medium),
          (SafetyEventType.unansweredWelfarePrompt, SafetyEventSeverity.high),
          (SafetyEventType.emergencySos, SafetyEventSeverity.critical),
          (SafetyEventType.deviceOffline, SafetyEventSeverity.low),
          (SafetyEventType.monitoringUnavailable, SafetyEventSeverity.info),
        ];

        for (final (type, severity) in types) {
          final event = SafetyEventModel.create(
            userId: 'elderly_001',
            eventType: type,
            severity: severity,
            description: 'Event ${type.id} triggered locally.',
            detectionSource: 'safety_engine',
            dataSource: DataSource.realSensor,
          );

          // Pure payload generation (no delivery invoked yet)
          final countBeforeGen = deliveryGateway.delivered.length;
          final generatedOnly = notificationService.generateNotificationForEvent(
            event: event,
            caregiverUserId: 'caregiver_001',
            elderlyDisplayName: 'Arthur Miller',
          );
          expect(deliveryGateway.delivered, hasLength(countBeforeGen));

          final payload = parser.toStructuredPayload(generatedOnly);
          expect(
            payload.keys,
            containsAll([
              'notification_id',
              'event_id',
              'elderly_user_id',
              'caregiver_user_id',
              'event_type',
              'severity',
              'title',
              'message',
              'timestamp',
            ]),
          );
          expect(payload['event_type'], type.id);
          expect(payload['severity'], severity.uppercaseId);
          expect(payload['elderly_user_id'], 'elderly_001');
          expect(payload['caregiver_user_id'], 'caregiver_001');

          // Dispatch locally -> persists in inbox and calls local gateway
          await notificationService.dispatchLocalNotification(
            event: event,
            caregiverUserId: 'caregiver_001',
            elderlyDisplayName: 'Arthur Miller',
          );
        }

        expect(deliveryGateway.delivered, hasLength(6));
        expect(
          notificationService.getInboxNotifications(unreadOnly: true),
          hasLength(6),
        );
      },
    );

    test(
      'parses both canonical direct JSON and future AWS SNS notification envelopes cleanly',
      () {
        const parser = NotificationPayloadParser();
        final canonicalMap = {
          'notification_id': 'notif_001',
          'event_id': 'event_001',
          'elderly_user_id': 'elderly_001',
          'caregiver_user_id': 'caregiver_001',
          'event_type': 'UNANSWERED_WELFARE_PROMPT',
          'severity': 'HIGH',
          'title': 'Welfare check unanswered',
          'message': 'The elderly person has not responded.',
          'timestamp': '2026-12-10T15:00:00.000Z',
        };

        final directModel = parser.parseRawJson(jsonEncode(canonicalMap));
        expect(directModel.notificationId, 'notif_001');
        expect(directModel.relatedEventId, 'event_001');
        expect(directModel.eventType, SafetyEventType.unansweredWelfarePrompt);
        expect(directModel.severity, SafetyEventSeverity.high);
        expect(directModel.body, 'The elderly person has not responded.');

        // Future AWS SNS envelope wrapping canonical JSON string inside "Message"
        final snsEnvelope = {
          'Type': 'Notification',
          'MessageId': 'aws-sns-msg-12345',
          'TopicArn': 'arn:aws:sns:ap-south-1:123456789012:nightwatch-alerts',
          'Subject': 'NightWatch Safety Alert',
          'Message': jsonEncode(canonicalMap),
          'Timestamp': '2026-12-10T15:00:01.000Z',
        };

        final snsParsed = parser.parseRawJson(jsonEncode(snsEnvelope));
        expect(snsParsed.notificationId, directModel.notificationId);
        expect(snsParsed.eventType, SafetyEventType.unansweredWelfarePrompt);
        expect(snsParsed.severity, SafetyEventSeverity.high);
        expect(snsParsed.title, 'Welfare check unanswered');
      },
    );

    test(
      'acknowledges and resolves persisted incidents while preserving simulated distinction',
      () async {
        final simulatedEvent = SafetyEventModel.create(
          userId: 'elderly_001',
          eventType: SafetyEventType.emergencySos,
          severity: SafetyEventSeverity.critical,
          description: '[SIMULATED] Test SOS alert.',
          detectionSource: 'developer_notification_simulator',
          dataSource: DataSource.simulated,
          requiresCaregiverAttention: true,
        );
        await eventRepo.saveEvent(simulatedEvent);

        final notif = await notificationService.dispatchLocalNotification(
          event: simulatedEvent,
          caregiverUserId: 'caregiver_001',
          elderlyDisplayName: 'Arthur Miller',
          isSimulatedOverride: true,
        );
        expect(notif.isSimulated, isTrue);
        expect(notif.title, contains('(Simulated)'));

        await eventRepo.acknowledgeEvent(simulatedEvent.eventId);
        await eventRepo.resolveEvent(simulatedEvent.eventId);
        final resolved = eventRepo.getById(simulatedEvent.eventId)!;
        expect(resolved.acknowledged, isTrue);
        expect(resolved.acknowledgedAt, isNotNull);
        expect(resolved.resolved, isTrue);
        expect(resolved.resolvedAt, isNotNull);
      },
    );
  });

  group('Phase 7 Caregiver Dashboard, Connections, Simulation & Incident UI', () {
    testWidgets(
      'Caregiver simulates SOS in Dev screen, inspects Inbox badge, acknowledges & resolves incident',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(
          preferences: prefs,
          settingsBox: settingsBox,
          sessionBox: sessionBox,
        );
        final widgetDb = LocalDatabaseService.inMemory();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStorageServiceProvider.overrideWithValue(storage),
              localDatabaseServiceProvider.overrideWithValue(widgetDb),
              notificationDeliveryGatewayProvider.overrideWithValue(
                deliveryGateway,
              ),
              localAlertDisplayGatewayProvider.overrideWithValue(
                _FakeAlertDisplayGateway(),
              ),
              sensorStreamSourceProvider.overrideWithValue(
                _TestSensorStreamSource(),
              ),
              sensorPlatformGatewayProvider.overrideWithValue(
                _TestPlatformGateway(),
              ),
              backgroundMonitoringGatewayProvider.overrideWithValue(
                _TestBackgroundGateway(),
              ),
            ],
            child: const NightWatchApp(),
          ),
        );
        await tester.pump();

        final element = tester.element(find.byType(Scaffold).first);
        final container = ProviderScope.containerOf(element);
        await tester.runAsync(() async {
          await container.read(authProvider.notifier).signIn(
                phoneNumber: '5558421930',
                password: 'secret123',
                rememberMe: false,
              );
          await container
              .read(selectedRoleProvider.notifier)
              .selectRole(UserRole.family);
          await container
              .read(connectionRepositoryProvider)
              .seedDemoDefaultsIfNeeded();
          container.read(localConnectionProvider.notifier).refresh();
        });

        // 1. Caregiver dashboard shows multiple connected elderly individuals
        container.read(appRouterProvider).go(RoutePaths.caregiverDashboard);
        await tester.pumpAndSettle();
        expect(find.text('Arthur Miller'), findsWidgets);
        expect(find.text('Eleanor Vance'), findsWidgets);

        // 2. Navigate to Developer screen and trigger Simulate SOS
        container.read(appRouterProvider).go(RoutePaths.developerDataExport);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(find.text('Simulate SOS'), 200);
        await tester.ensureVisible(find.text('Simulate SOS'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Simulate SOS'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Simulated local notification (EMERGENCY_SOS)'),
          findsOneWidget,
        );
        expect(deliveryGateway.delivered, hasLength(1));
        expect(deliveryGateway.delivered.single.isSimulated, isTrue);

        // 3. Open Caregiver Alerts & Notification Inbox
        container.read(appRouterProvider).go(RoutePaths.caregiverAlerts);
        await tester.pumpAndSettle();
        expect(find.textContaining('In-App Notification Inbox'), findsOneWidget);
        expect(find.text('Simulated'), findsWidgets);

        // 4. Open Incident Details via notification item and acknowledge + inspect structured JSON
        await tester.tap(find.text('Unread').first);
        await tester.pumpAndSettle();
        expect(find.text('Incident Details'), findsOneWidget);
        expect(find.text('Structured Notification Payload'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Mark Acknowledged'),
          200,
        );
        await tester.ensureVisible(find.text('Mark Acknowledged'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mark Acknowledged'));
        await tester.pumpAndSettle();
        expect(find.text('Acknowledged'), findsOneWidget);

        await tester.tap(find.text('Mark Resolved'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yes, Mark Resolved'));
        await tester.pumpAndSettle();
        expect(find.text('Resolved'), findsWidgets);
      },
    );
  });
}
