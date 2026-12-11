import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/reminder_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/durable_ingestion_queue_service.dart';
import 'package:nightwatch/services/notification_service.dart';
import 'package:nightwatch/services/reminder_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVoiceGateway implements VoiceAssistantGateway {
  final List<(String text, AppLanguage lang)> spoken = [];
  String nextTranscript = '';
  bool micGranted = true;

  @override
  Future<String> listenForReply(AppLanguage language) async => nextTranscript;

  @override
  Future<bool> requestMicrophonePermission() async => micGranted;

  @override
  Future<bool> speak(String text, AppLanguage language) async {
    spoken.add((text, language));
    return true;
  }

  @override
  Future<void> stop() async {}
}

class _FakeDeliveryGateway implements NotificationDeliveryGateway {
  final List<NotificationModel> delivered = [];

  @override
  Future<void> deliverLocally(NotificationModel notification) async {
    delivered.add(notification);
  }
}

class _FakeAlertDisplayGateway implements LocalAlertDisplayGateway {
  @override
  Future<void> showCaregiverAlertNotification({
    required int id,
    required String title,
    required String body,
  }) async {}
}

class _ToggleConnectivityProbe implements NetworkConnectivityProbe {
  bool online = false;

  @override
  Future<bool> isOnline() async => online;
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

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_p8_hive_');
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
  });

  group('Phase 8 Multilingual EN/HI/GU Voice Assistant & Reminders', () {
    test(
      'VoiceAssistantService speaks confirmed language and classifies English, Hindi, and Gujarati replies',
      () async {
        final fakeVoice = _FakeVoiceGateway();
        final assistant = VoiceAssistantService(gateway: fakeVoice);

        // English
        fakeVoice.nextTranscript = 'I am fine and okay';
        final enRes = await assistant.askAndListenWelfareCheck(
          AppLanguage.english,
        );
        expect(enRes.intent, VoiceReplyIntent.okay);
        expect(fakeVoice.spoken.last.$1, 'Just checking in! Are you okay?');
        expect(fakeVoice.spoken.last.$2, AppLanguage.english);

        // Hindi
        fakeVoice.nextTranscript = 'हाँ मैं ठीक हूँ';
        final hiRes = await assistant.askAndListenWelfareCheck(
          AppLanguage.hindi,
        );
        expect(hiRes.intent, VoiceReplyIntent.okay);
        expect(fakeVoice.spoken.last.$1, contains('क्या आप ठीक हैं'));
        expect(fakeVoice.spoken.last.$2, AppLanguage.hindi);

        expect(
          assistant.classifySpokenReply('मुझे मदद चाहिए', AppLanguage.hindi),
          VoiceReplyIntent.needsHelp,
        );
        expect(
          assistant.classifySpokenReply('परिवार को कॉल करो', AppLanguage.hindi),
          VoiceReplyIntent.callFamily,
        );

        // Gujarati
        fakeVoice.nextTranscript = 'હા હું ઠીક છું';
        final guRes = await assistant.askAndListenWelfareCheck(
          AppLanguage.gujarati,
        );
        expect(guRes.intent, VoiceReplyIntent.okay);
        expect(fakeVoice.spoken.last.$1, contains('શું તમે ઠીક છો'));
        expect(fakeVoice.spoken.last.$2, AppLanguage.gujarati);

        expect(
          assistant.classifySpokenReply('મને મદદ જોઈએ છે', AppLanguage.gujarati),
          VoiceReplyIntent.needsHelp,
        );
        expect(
          assistant.classifySpokenReply('પરિવારને કૉલ કરો', AppLanguage.gujarati),
          VoiceReplyIntent.callFamily,
        );
      },
    );

    test(
      'ReminderService stores primary-contact medicine reminders, speaks them when due, and acknowledges',
      () async {
        final fakeVoice = _FakeVoiceGateway();
        final fakeDelivery = _FakeDeliveryGateway();
        final reminderRepo = ReminderRepository(database: database);
        final service = ReminderService(
          reminderRepository: reminderRepo,
          deliveryGateway: fakeDelivery,
          voiceAssistant: VoiceAssistantService(gateway: fakeVoice),
        );

        final rem = await service.addReminder(
          elderlyUserId: 'elderly_new',
          title: 'Morning BP Tablet',
          category: ReminderCategory.medicine,
          notes: '1 tablet after breakfast',
          hour: 9,
          minute: 30,
          createdByContactName: 'Priya Kulkarni',
        );
        expect(reminderRepo.getReminders(elderlyUserId: 'elderly_new'), hasLength(1));

        // Check before scheduled time -> does not fire
        final early = await service.checkAndDeliverDueReminders(
          elderlyUserId: 'elderly_new',
          language: AppLanguage.hindi,
          now: DateTime(2026, 12, 11, 8, 45),
        );
        expect(early, isEmpty);

        // Check at 9:32 -> fires once, speaks in Hindi, delivers local notification
        final fired = await service.checkAndDeliverDueReminders(
          elderlyUserId: 'elderly_new',
          language: AppLanguage.hindi,
          now: DateTime(2026, 12, 11, 9, 32),
        );
        expect(fired, hasLength(1));
        expect(fakeDelivery.delivered, hasLength(1));
        expect(fakeVoice.spoken.single.$2, AppLanguage.hindi);
        expect(fakeVoice.spoken.single.$1, contains('Morning BP Tablet'));

        // Does not duplicate within same day
        final secondCheck = await service.checkAndDeliverDueReminders(
          elderlyUserId: 'elderly_new',
          language: AppLanguage.hindi,
          now: DateTime(2026, 12, 11, 9, 35),
        );
        expect(secondCheck, isEmpty);

        final acked = await service.acknowledgeReminder(rem.reminderId);
        expect(acked?.lastAcknowledgedAt, isNotNull);
      },
    );
  });

  group('Phase 8 Durable Ingestion Queue, Idempotency, SQS Ack & DLQ', () {
    test(
      'buffers offline, deduplicates unique event_ids, honors durable ACK, and handles DLQ retry',
      () async {
        final eventRepo = SafetyEventRepository(database: database);
        final syncRepo = LocalDataSyncRepository(
          database: database,
          sensorReadingRepository: SensorReadingRepository(database: database),
          activitySummaryRepository: ActivitySummaryRepository(
            database: database,
          ),
          safetyEventRepository: eventRepo,
          checkInRepository: CheckInRepository(database: database),
        );
        final probe = _ToggleConnectivityProbe()..online = false;
        final pipeline = LocalIdempotentSqsPipeline();
        final queueService = DurableIngestionQueueService(
          syncRepository: syncRepo,
          transportClient: pipeline,
          connectivityProbe: probe,
        );

        final e1 = SafetyEventModel.create(
          userId: 'elderly_001',
          eventType: SafetyEventType.emergencySos,
          severity: SafetyEventSeverity.critical,
          description: 'SOS pressed.',
          detectionSource: 'manual_sos',
          dataSource: DataSource.userAction,
        );
        await eventRepo.saveEvent(e1);

        // Enqueue same unique event_id twice -> only 1 pending record
        await queueService.enqueueUniqueEvent(e1);
        await queueService.enqueueUniqueEvent(e1);
        expect(syncRepo.getSyncSummary().pendingCount, 1);

        // While offline -> stays queued locally
        final offlineReport = await queueService.flushWhenConnected(
          userId: 'elderly_001',
        );
        expect(offlineReport.online, isFalse);
        expect(offlineReport.summary.pendingCount, 1);
        expect(pipeline.s3StoredRecords, isEmpty);

        // Online + API transient failure -> NOT marked synced; moves to failed
        probe.online = true;
        pipeline.simulateTransientFailure = true;
        final fail1 = await queueService.flushWhenConnected(
          userId: 'elderly_001',
        );
        expect(fail1.failedBatchCount, 1);
        expect(fail1.summary.syncedCount, 0);
        expect(fail1.summary.failedCount, 1);

        // API recovers -> retry succeeds ONLY after durable SQS ACK
        pipeline.simulateTransientFailure = false;
        final recovered = await queueService.flushWhenConnected(
          userId: 'elderly_001',
        );
        expect(recovered.syncedBatchCount, 1);
        expect(recovered.lastAck?.isDurableSuccess, isTrue);
        expect(recovered.summary.syncedCount, 1);
        expect(pipeline.s3StoredRecords, hasLength(1));

        // 3 consecutive failures move an event to Dead-Letter Queue, then replay recovers it
        final e2 = SafetyEventModel.create(
          userId: 'elderly_001',
          eventType: SafetyEventType.deviceOffline,
          severity: SafetyEventSeverity.low,
          description: 'Device offline event.',
          detectionSource: 'connectivity_monitor',
          dataSource: DataSource.userAction,
        );
        await eventRepo.saveEvent(e2);
        await queueService.enqueueUniqueEvent(e2);

        pipeline.simulateTransientFailure = true;
        await queueService.flushWhenConnected(userId: 'elderly_001'); // fail 1
        await queueService.flushWhenConnected(userId: 'elderly_001'); // fail 2
        await queueService.flushWhenConnected(userId: 'elderly_001'); // fail 3 -> DLQ
        expect(syncRepo.getSyncSummary().deadLetterCount, 1);

        final replayed = await syncRepo.requeueDeadLetterRecords();
        expect(replayed, 1);
        pipeline.simulateTransientFailure = false;
        final finalFlush = await queueService.flushWhenConnected(
          userId: 'elderly_001',
        );
        expect(finalFlush.summary.syncedCount, 2);
        expect(finalFlush.summary.deadLetterCount, 0);
        expect(pipeline.s3StoredRecords, hasLength(2));
      },
    );
  });

  group('Phase 8 Fresh Account Onboarding, Indian Helplines & Hindi/Gujarati UI', () {
    testWidgets(
      'Fresh registration starts with zero demo family members, confirms Hindi in onboarding, and exposes India SOS helplines',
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
        final fakeVoice = _FakeVoiceGateway();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStorageServiceProvider.overrideWithValue(storage),
              localDatabaseServiceProvider.overrideWithValue(widgetDb),
              voiceAssistantGatewayProvider.overrideWithValue(fakeVoice),
              notificationDeliveryGatewayProvider.overrideWithValue(
                _FakeDeliveryGateway(),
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

        // Register a brand new Indian account
        await tester.runAsync(() async {
          await container.read(authProvider.notifier).register(
                fullName: 'Ramesh Kulkarni',
                phoneNumber: '+919876543210',
                email: 'ramesh.kulkarni@example.in',
                password: 'password123',
              );
        });
        await tester.pump();

        expect(container.read(isFreshAccountProvider), isTrue);
        expect(container.read(elderlyUiProvider).emergencyContacts, isEmpty);
        expect(container.read(elderlyUiProvider).familyConnections, isEmpty);
        expect(container.read(caregiverUiProvider).lovedOnes, isEmpty);
        expect(container.read(connectedElderlyViewsProvider), isEmpty);

        // Onboarding Permissions & Language confirmation screen -> pick Hindi
        container.read(appRouterProvider).go(RoutePaths.permissions);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('हिन्दी (Hindi)'));
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await tester.pumpAndSettle();
        expect(container.read(currentLanguageProvider), AppLanguage.hindi);

        await tester.scrollUntilVisible(find.text('Continue'), 200);
        await tester.ensureVisible(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Role selection -> choose Elderly role
        await tester.runAsync(() async {
          await tester.tap(find.text('I want to stay safe.'));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();

        expect(container.read(selectedRoleProvider), UserRole.elderly);
        expect(container.read(currentLanguageProvider), AppLanguage.hindi);
        expect(container.read(isFreshAccountProvider), isTrue);

        // Elderly dashboard shows Hindi quick actions above the fold and onboarding family prompt
        await tester.scrollUntilVisible(find.text('मैं ठीक हूँ'), 200);
        expect(find.text('मैं ठीक हूँ'), findsOneWidget);
        expect(find.text('आपातकालीन SOS'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('अपने परिवार के सदस्य और मुख्य संपर्क जोड़ें'),
          200,
        );
        expect(
          find.text('अपने परिवार के सदस्य और मुख्य संपर्क जोड़ें'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('No family connected yet'),
          200,
        );
        expect(find.text('No family connected yet'), findsOneWidget);

        // Emergency SOS screen shows India helplines 112 / 108 / 14567
        await tester.scrollUntilVisible(find.text('आपातकालीन SOS'), -200);
        await tester.tap(find.text('आपातकालीन SOS'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('14567'), 200);
        expect(find.text('112'), findsOneWidget);
        expect(find.text('108'), findsOneWidget);
        expect(find.text('14567'), findsOneWidget);
      },
    );
  });
}
