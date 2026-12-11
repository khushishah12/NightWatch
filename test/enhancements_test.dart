import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_alerts_screen.dart';
import 'package:nightwatch/features/elderly/presentation/medicine_alarm_screen.dart';
import 'package:nightwatch/features/elderly/presentation/voice_command_assistant_sheet.dart';
import 'package:nightwatch/features/onboarding/presentation/onboarding_screen.dart';
import 'package:nightwatch/features/onboarding/presentation/permissions_privacy_screen.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/reminder_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/device_action_service.dart';
import 'package:nightwatch/services/reminder_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';
import 'package:nightwatch/services/safety_monitoring_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/sensor_service.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';
import 'package:nightwatch/services/weather_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAlertGateway implements LocalAlertDisplayGateway {
  int shownCount = 0;

  @override
  Future<void> showCaregiverAlertNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    shownCount++;
  }
}

class _FakeVoiceGateway implements VoiceAssistantGateway {
  final List<String> spoken = [];
  String nextReply = '';

  @override
  Future<String> listenForReply(AppLanguage language) async => nextReply;

  @override
  Future<bool> requestMicrophonePermission() async => true;

  @override
  Future<bool> speak(String text, AppLanguage language) async {
    spoken.add(text);
    return true;
  }

  @override
  Future<void> stop() async {}
}

class _FakeDeviceActionGateway implements DeviceActionGateway {
  final List<String> calledNumbers = [];
  bool ringtoneStarted = false;
  bool ringtoneStopped = false;

  @override
  Future<({bool granted, double? latitude, double? longitude})>
      getCurrentLocation() async =>
          (granted: true, latitude: 23.0225, longitude: 72.5714);

  @override
  Future<bool> makePhoneCall(String phoneNumber) async {
    calledNumbers.add(phoneNumber);
    return true;
  }

  @override
  Future<bool> requestLocationPermission() async => true;

  @override
  Future<bool> requestPhoneCallPermission() async => true;

  @override
  Future<bool> startAlarmRingtone() async {
    ringtoneStarted = true;
    return true;
  }

  @override
  Future<bool> stopAlarmRingtone() async {
    ringtoneStopped = true;
    return true;
  }
}

void main() {
  late Directory hiveDir;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;
  late LocalDatabaseService db;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_enh_hive_');
    Hive.init(hiveDir.path);
    settingsBox = await Hive.openBox<dynamic>('enh_${AppConstants.settingsBoxName}');
    sessionBox = await Hive.openBox<dynamic>('enh_${AppConstants.sessionBoxName}');
    db = LocalDatabaseService.inMemory();
  });

  tearDownAll(() async {
    try {
      await Hive.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      if (hiveDir.existsSync()) {
        await hiveDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  group('Enhancements 1-3: Abrupt shake voice launch & sleep/cooldown guards', () {
    test(
      'Abrupt phone shaking triggers real-time welfare voice prompt without caregiver spam',
      () async {
        final eventRepo = SafetyEventRepository(database: db);
        final checkInRepo = CheckInRepository(database: db);
        final syncRepo = LocalDataSyncRepository(
          database: db,
          sensorReadingRepository: SensorReadingRepository(database: db),
          activitySummaryRepository: ActivitySummaryRepository(database: db),
          safetyEventRepository: eventRepo,
          checkInRepository: checkInRepo,
        );
        final notifRepo = NotificationRepository(database: db);
        final alertGateway = _FakeAlertGateway();
        final queueService = CaregiverNotificationQueueService(
          notificationRepository: notifRepo,
          displayGateway: alertGateway,
        );
        final service = SafetyMonitoringService(
          eventRepository: eventRepo,
          checkInRepository: checkInRepo,
          dataSyncRepository: syncRepo,
          notificationQueueService: queueService,
        );

        final now = DateTime.utc(2026, 12, 11, 10, 0, 0);
        final snap = SensorRuntimeSnapshot(
          collectionStatus: SensorCollectionStatus.collecting,
          monitoringActive: true,
          accelerometerAvailable: true,
          gyroscopeAvailable: true,
          accelerometerStreamAlive: true,
          gyroscopeStreamAlive: true,
          activityPermission: SensorPermissionState.granted,
          notificationPermission: SensorPermissionState.granted,
          lastSensorUpdateAt: now,
        );

        final batch = [
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'dev_01',
            sensorType: SensorType.accelerometer,
            timestamp: now,
            x: 19.5,
            y: 4.0,
            z: 9.8,
            unit: 'm/s^2',
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'dev_01',
            sensorType: SensorType.accelerometer,
            timestamp: now.add(const Duration(milliseconds: 120)),
            x: -20.2,
            y: 3.1,
            z: 10.1,
            unit: 'm/s^2',
            dataSource: DataSource.realSensor,
          ),
        ];

        final output = await service.evaluateRealtimeSensorBatch(
          userId: 'elderly_001',
          batch: batch,
          sensorSnapshot: snap,
          now: now,
        );

        expect(output.newlyCreatedEvents, hasLength(1));
        expect(output.activeWelfarePrompt, isNotNull);
        expect(output.activeWelfarePrompt!.isPending, isTrue);
        expect(alertGateway.shownCount, 0);
      },
    );

    test(
      'Sleep hours and recent okay response prevent repetitive false welfare prompts',
      () async {
        final eventRepo = SafetyEventRepository(database: db);
        final checkInRepo = CheckInRepository(database: db);
        final syncRepo = LocalDataSyncRepository(
          database: db,
          sensorReadingRepository: SensorReadingRepository(database: db),
          activitySummaryRepository: ActivitySummaryRepository(database: db),
          safetyEventRepository: eventRepo,
          checkInRepository: checkInRepo,
        );
        final notifRepo = NotificationRepository(database: db);
        final queueService = CaregiverNotificationQueueService(
          notificationRepository: notifRepo,
          displayGateway: _FakeAlertGateway(),
        );
        final service = SafetyMonitoringService(
          eventRepository: eventRepo,
          checkInRepository: checkInRepo,
          dataSyncRepository: syncRepo,
          notificationQueueService: queueService,
        );

        final nightLocal = DateTime(2026, 12, 11, 23, 30, 0);
        const routine = RoutineConfigModel(wakeHour: 7, sleepHour: 22);
        final evalWithCand = RoutineEvaluationResult(
          baseline: RoutineBaselineModel(
            userId: 'elderly_sleep',
            expectedDaytimeMinScore: 8,
            expectedDaytimeMaxScore: 38,
            expectedNighttimeMaxScore: 8,
            observationWindowCount: 4,
            hasObservedRealHistory: true,
            generatedAt: nightLocal.toUtc(),
          ),
          status: RoutineAlignmentStatus.watchCandidate,
          explanation: 'Candidate',
          candidates: [
            RoutineDeviationCandidate(
              candidateId: 'cand_sleep',
              userId: 'elderly_sleep',
              deviationType: RoutineDeviationType.prolongedDaytimeInactivity,
              title: 'Quiet',
              description: 'Quiet period',
              detectedAt: nightLocal.toUtc(),
              consecutiveUnusualWindows: 3,
              summaryWindowIds: const ['w1', 'w2', 'w3'],
              confidence: 0.9,
              dataSource: DataSource.realSensor,
            ),
          ],
          periodBreakdowns: const [],
          todayActiveSeconds: 100,
          todayStationarySeconds: 500,
          todayAverageMovementScore: 2,
          latestActivityLevel: ActivityLevel.stationary,
          latestConfidence: 0.9,
          realSummaryCount: 4,
          simulatedSummaryCount: 0,
        );

        final nightOutput = await service.evaluateSafetyState(
          userId: 'elderly_sleep',
          summaries: const <ActivitySummaryModel>[],
          routineEvaluation: evalWithCand,
          routineConfig: routine,
          sensorSnapshot: SensorRuntimeSnapshot(
            collectionStatus: SensorCollectionStatus.collecting,
            monitoringActive: true,
            accelerometerAvailable: true,
            lastSensorUpdateAt: nightLocal.toUtc(),
          ),
          now: nightLocal,
        );

        expect(nightOutput.activeWelfarePrompt, isNull);

        final dayLocal = DateTime(2026, 12, 12, 11, 0, 0);
        await checkInRepo.saveCheckIn(
          CheckInModel.create(
            userId: 'elderly_sleep',
            timestamp: dayLocal.subtract(const Duration(minutes: 5)).toUtc(),
            status: 'okay',
            promptType: 'manual',
            dataSource: DataSource.userAction,
          ),
        );

        final cooldownOutput = await service.evaluateSafetyState(
          userId: 'elderly_sleep',
          summaries: const <ActivitySummaryModel>[],
          routineEvaluation: evalWithCand,
          routineConfig: routine,
          sensorSnapshot: SensorRuntimeSnapshot(
            collectionStatus: SensorCollectionStatus.collecting,
            monitoringActive: true,
            accelerometerAvailable: true,
            lastSensorUpdateAt: dayLocal.toUtc(),
          ),
          now: dayLocal,
        );
        expect(cooldownOutput.activeWelfarePrompt, isNull);
      },
    );
  });

  group('Enhancement 4: Mon-Sun Reminders & Full-screen Ringing Alarm', () {
    test('ReminderModel respects Mon-Sun daysOfWeek & snooze/dismiss', () async {
      final monday = DateTime(2026, 12, 7, 9, 5);
      final tuesday = DateTime(2026, 12, 8, 9, 5);

      final monOnly = ReminderModel.create(
        elderlyUserId: 'e1',
        title: 'Vitamin D',
        hour: 9,
        minute: 0,
        daysOfWeek: const [DateTime.monday, DateTime.wednesday],
      );

      expect(monOnly.isDueAt(monday), isTrue);
      expect(monOnly.isDueAt(tuesday), isFalse);

      final repo = ReminderRepository(database: db);
      await repo.saveReminder(monOnly);
      final service = ReminderService(
        reminderRepository: repo,
        voiceAssistant: VoiceAssistantService(gateway: _FakeVoiceGateway()),
      );

      final snoozed = await service.snoozeReminder(
        monOnly.reminderId,
        snoozeMinutes: 10,
        now: monday,
      );
      expect(snoozed!.isDueAt(monday.add(const Duration(minutes: 5))), isFalse);
      expect(snoozed.isDueAt(monday.add(const Duration(minutes: 10))), isTrue);
    });

    testWidgets('MedicineAlarmScreen renders Snooze & Dismiss and rings', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(
        preferences: prefs,
        settingsBox: settingsBox,
        sessionBox: sessionBox,
      );
      final fakeDevice = _FakeDeviceActionGateway();
      final fakeVoice = _FakeVoiceGateway();
      final reminder = ReminderModel.create(
        elderlyUserId: 'elderly_001',
        title: 'Metformin 500mg',
        hour: 8,
        minute: 30,
        daysOfWeek: const [1, 2, 3, 4, 5],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage),
            localDatabaseServiceProvider.overrideWithValue(db),
            deviceActionGatewayProvider.overrideWithValue(fakeDevice),
            voiceAssistantGatewayProvider.overrideWithValue(fakeVoice),
          ],
          child: MaterialApp(
            home: MedicineAlarmScreen(reminderOverride: reminder),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(fakeDevice.ringtoneStarted, isTrue);
      expect(find.text('Metformin 500mg'), findsOneWidget);
      expect(find.text('Snooze (10 Minutes)'), findsOneWidget);
      expect(find.text('Dismiss & Mark Taken'), findsOneWidget);

      await tester.tap(find.text('Dismiss & Mark Taken'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(fakeDevice.ringtoneStopped, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('Enhancement 5: Open-Meteo Live Weather Parsing', () {
    test('WeatherService parses live JSON into WeatherDataOrigin.liveApi', () {
      final parsed = WeatherService.parseOpenMeteoResponse(
        {
          'current': {
            'temperature_2m': 9.4,
            'weather_code': 45,
            'visibility': 180.0,
          },
        },
        latitude: 28.6139,
        longitude: 77.2090,
      );

      expect(parsed.dataOrigin, WeatherDataOrigin.liveApi);
      expect(parsed.outdoorTempCelsius, 9.4);
      expect(parsed.fogLevel, 'Dense Fog');
      expect(parsed.isHazardousOutdoor, isTrue);
    });
  });

  group('Enhancements 6-8: Privacy Policy, Onboarding Mon-Sun & Voice Commands', () {
    testWidgets(
      'PermissionsPrivacyScreen shows Attached Privacy Policy modal with single checkbox',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(
          preferences: prefs,
          settingsBox: settingsBox,
          sessionBox: sessionBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStorageServiceProvider.overrideWithValue(storage),
              localDatabaseServiceProvider.overrideWithValue(db),
            ],
            child: const MaterialApp(home: PermissionsPrivacyScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Checkbox), findsOneWidget);
        expect(find.text('View Attached Privacy Policy'), findsOneWidget);

        await tester.ensureVisible(find.text('View Attached Privacy Policy'));
        await tester.tap(find.text('View Attached Privacy Policy'));
        await tester.pumpAndSettle();

        expect(find.text('NightWatch Privacy Policy'), findsOneWidget);
        expect(find.textContaining('On-Device Sensor Monitoring'), findsOneWidget);
      },
    );

    testWidgets(
      'OnboardingScreen includes contacts, Mon-Sun routine & medicine alarms directly on slides',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(
          preferences: prefs,
          settingsBox: settingsBox,
          sessionBox: sessionBox,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStorageServiceProvider.overrideWithValue(storage),
              localDatabaseServiceProvider.overrideWithValue(db),
            ],
            child: const MaterialApp(home: OnboardingScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Add Family Member Contact'), findsOneWidget);
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();

        expect(find.text('Configure Daily Routine (Mon–Sun)'), findsOneWidget);
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();

        expect(
          find.text('Add Medicine / Daily Alarm (Mon–Sun)'),
          findsOneWidget,
        );
        expect(find.text('Mon'), findsOneWidget);
        expect(find.text('Sun'), findsOneWidget);
        expect(find.text('Get Started'), findsOneWidget);
      },
    );

    testWidgets(
      'ElderlyAlertsScreen never auto-starts voice assistant & VoiceCommandSheet executes Call + Add Family',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorageService(
          preferences: prefs,
          settingsBox: settingsBox,
          sessionBox: sessionBox,
        );
        final fakeVoice = _FakeVoiceGateway();
        final fakeDevice = _FakeDeviceActionGateway();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStorageServiceProvider.overrideWithValue(storage),
              localDatabaseServiceProvider.overrideWithValue(db),
              voiceAssistantGatewayProvider.overrideWithValue(fakeVoice),
              deviceActionGatewayProvider.overrideWithValue(fakeDevice),
            ],
            child: const MaterialApp(home: ElderlyAlertsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(fakeVoice.spoken, isEmpty);

        final container = ProviderContainer(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage),
            localDatabaseServiceProvider.overrideWithValue(db),
            voiceAssistantGatewayProvider.overrideWithValue(fakeVoice),
            deviceActionGatewayProvider.overrideWithValue(fakeDevice),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(
                body: VoiceCommandAssistantSheet(autoStartListening: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField).last,
          'I want to add a family member Priya daughter +91 98111 22334',
        );
        await tester.tap(find.text('Run'));
        await tester.pumpAndSettle();

        final elderly = container.read(elderlyUiProvider);
        expect(
          elderly.emergencyContacts.any(
            (c) => c.name.contains('Priya') && c.phoneNumber.contains('98111'),
          ),
          isTrue,
        );

        await tester.enterText(
          find.byType(TextField).last,
          'I want to call Priya',
        );
        await tester.tap(find.text('Run'));
        await tester.pumpAndSettle();

        expect(find.text('Confirm Phone Call'), findsOneWidget);
        expect(find.textContaining('98111'), findsWidgets);

        await tester.tap(find.text('Yes, Call Now'));
        await tester.pumpAndSettle();

        expect(fakeDevice.calledNumbers, ['+91 98111 22334']);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  });
}
