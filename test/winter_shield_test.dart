import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/features/elderly/presentation/elderly_dashboard_screen.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/repositories/winter_shield_repository.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/notification_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/winter_shield_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_winter_hive_');
    Hive.init(hiveDir.path);
    settingsBox = await Hive.openBox<dynamic>(AppConstants.settingsBoxName);
    sessionBox = await Hive.openBox<dynamic>(AppConstants.sessionBoxName);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (hiveDir.existsSync()) await hiveDir.delete(recursive: true);
    } catch (_) {}
  });

  group('WinterShield Models, Risk Evaluation & Caregiver Alerting', () {
    test(
      'distinguishes room temp provenance, evaluates Low/Moderate/High risk, and serializes JSON',
      () {
        const service = WinterShieldService();
        final mildWeather = service.advisoryForScenario('mild_winter_sun');
        expect(mildWeather.dataOrigin, WeatherDataOrigin.mockWeather);
        expect(mildWeather.toJson()['data_source'], 'mock_weather');

        final safeEval = RoutineEvaluationResult(
          baseline: RoutineBaselineModel(
            userId: 'elderly_001',
            expectedDaytimeMinScore: 15,
            expectedDaytimeMaxScore: 60,
            expectedNighttimeMaxScore: 12,
            observationWindowCount: 4,
            hasObservedRealHistory: true,
            generatedAt: DateTime.now().toUtc(),
          ),
          status: RoutineAlignmentStatus.onTrack,
          explanation: 'On track',
          candidates: const [],
          periodBreakdowns: const [],
          todayActiveSeconds: 900,
          todayStationarySeconds: 600,
          todayAverageMovementScore: 42.0,
          latestActivityLevel: ActivityLevel.moderateMovement,
          latestConfidence: 0.9,
          realSummaryCount: 1,
          simulatedSummaryCount: 0,
        );

        final lowRecord = WinterColdSafetyRecord(
          userId: 'elderly_001',
          weatherScenarioId: 'mild_winter_sun',
          indoorTempSource: IndoorTempSource.unavailable,
          thermalFeeling: ThermalComfortFeeling.sufficientlyWarm,
          updatedAt: DateTime.now().toUtc(),
        );
        final lowAssess = service.evaluateColdSafety(
          record: lowRecord,
          weather: mildWeather,
          routineEvaluation: safeEval,
        );
        expect(lowAssess.riskLevel, WinterColdRiskLevel.low);
        expect(
          lowAssess.recommendations.any(
            (r) => r.contains('cannot read room temperature'),
          ),
          isTrue,
        );

        final fogWeather = service.advisoryForScenario('dense_fog_cold_wave');
        expect(fogWeather.isHazardousOutdoor, isTrue);

        final highRecord = lowRecord.copyWith(
          weatherScenarioId: 'dense_fog_cold_wave',
          indoorTempCelsius: 13.5,
          indoorTempSource: IndoorTempSource.manualEntry,
          thermalFeeling: ThermalComfortFeeling.tooCold,
        );
        final highAssess = service.evaluateColdSafety(
          record: highRecord,
          weather: fogWeather,
          routineEvaluation: safeEval,
        );
        expect(highAssess.riskLevel, WinterColdRiskLevel.high);

        final roundTrip = WinterColdSafetyRecord.fromJson(highRecord.toJson());
        expect(roundTrip.indoorTempCelsius, 13.5);
        expect(roundTrip.indoorTempSource, IndoorTempSource.manualEntry);
        expect(roundTrip.thermalFeeling, ThermalComfortFeeling.tooCold);
      },
    );

    test(
      'submits 5-question Winter Wellness Check-in, persists JSON, and alerts caregiver when assistance needed',
      () async {
        final db = LocalDatabaseService.inMemory();
        final winterRepo = WinterShieldRepository(database: db);
        final checkInRepo = CheckInRepository(database: db);
        final eventRepo = SafetyEventRepository(database: db);
        final syncRepo = LocalDataSyncRepository(
          database: db,
          sensorReadingRepository: SensorReadingRepository(database: db),
          activitySummaryRepository: ActivitySummaryRepository(database: db),
          safetyEventRepository: eventRepo,
          checkInRepository: checkInRepo,
        );
        final notifRepo = LocalNotificationRepository(database: db);
        final delivery = _FakeDeliveryGateway();
        final queue = CaregiverNotificationQueueService(
          notificationRepository: notifRepo,
          notificationService: NotificationService(
            notificationRepository: notifRepo,
            deliveryGateway: delivery,
          ),
        );

        const service = WinterShieldService();
        final saved = await service.submitWinterWellnessCheckIn(
          userId: 'elderly_001',
          elderlyName: 'Ramesh Kulkarni',
          caregiverUserId: 'caregiver_001',
          feelingWarmEnough: false,
          hadWarmDrink: false,
          eatenProperlyToday: true,
          feelingOkay: false,
          needsAssistance: true,
          winterRepo: winterRepo,
          checkInRepo: checkInRepo,
          eventRepo: eventRepo,
          syncRepo: syncRepo,
          notificationQueue: queue,
        );

        expect(saved.isConcerning, isTrue);
        expect(winterRepo.getWinterCheckIns(userId: 'elderly_001'), hasLength(1));
        expect(checkInRepo.getCheckIns(userId: 'elderly_001'), hasLength(1));
        expect(eventRepo.getEvents(userId: 'elderly_001'), hasLength(1));
        expect(delivery.delivered, hasLength(1));
        expect(delivery.delivered.first.title, contains('WinterShield Urgent'));

        final roundTrip = WinterWellnessCheckInModel.fromJson(saved.toJson());
        expect(roundTrip.needsAssistance, isTrue);
        expect(roundTrip.feelingWarmEnough, isFalse);
      },
    );
  });

  group('WinterShield Elderly & Caregiver UI + Role Isolation', () {
    testWidgets(
      'Elderly uses WinterShield cold monitor, checklists, and 5-question check-in; Caregiver sees WinterShield profile and role isolation holds',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.runAsync(() async {
          await settingsBox.clear();
          await sessionBox.clear();
        });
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

        // Sign in as Elderly user
        await tester.runAsync(() async {
          await container.read(authProvider.notifier).signIn(
                phoneNumber: '+919876543210',
                password: 'password123',
                rememberMe: false,
              );
          await container
              .read(selectedRoleProvider.notifier)
              .selectRole(UserRole.elderly);
        });
        container.read(appRouterProvider).go(RoutePaths.elderlyDashboard);
        await tester.pumpAndSettle();

        // Elderly dashboard shows WinterShield section & preserves existing SOS
        expect(find.text('Emergency SOS'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Open WinterShield'), 200);
        await tester.ensureVisible(find.text('Open WinterShield'));
        await tester.pumpAndSettle();
        expect(find.text('WinterShield Protection'), findsOneWidget);

        await tester.tap(find.text('Open WinterShield'));
        await tester.pumpAndSettle();

        expect(find.text('Winter Cold-Safety Monitor'), findsOneWidget);
        final wsScroll = find.byType(Scrollable).first;
        // Enter manual indoor temp
        await tester.scrollUntilVisible(
          find.text('Save'),
          200,
          scrollable: wsScroll,
        );
        await tester.ensureVisible(find.text('Save'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '14.5');
        await tester.runAsync(() async {
          await tester.tap(find.text('Save'));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('14.5°C'),
          -200,
          scrollable: wsScroll,
        );
        expect(find.text('14.5°C'), findsOneWidget);

        // Check one Emergency Readiness item
        await tester.scrollUntilVisible(
          find.text('Warm blankets'),
          200,
          scrollable: wsScroll,
        );
        await tester.ensureVisible(find.text('Warm blankets'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('Warm blankets'));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('14% Ready'),
          -200,
          scrollable: wsScroll,
        );
        expect(find.text('14% Ready'), findsOneWidget);

        // Elderly role isolation: cannot enter caregiver WinterShield route
        container.read(appRouterProvider).go(RoutePaths.caregiverWinterOverview);
        await tester.pumpAndSettle();
        expect(
          container
              .read(appRouterProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          RoutePaths.elderlyDashboard,
        );
        expect(find.byType(ElderlyDashboardScreen), findsOneWidget);

        // Open 5-question Winter Wellness Check-in
        container.read(appRouterProvider).go(RoutePaths.elderlyWinterCheckIn);
        await tester.pumpAndSettle();
        expect(find.text('Are you feeling warm enough?'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Submit Winter Check-in'),
          200,
        );
        await tester.ensureVisible(find.text('Submit Winter Check-in'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('Submit Winter Check-in'));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        expect(find.text('Winter check-in saved!'), findsOneWidget);

        // Switch to Caregiver role and verify WinterShield Overview
        await tester.runAsync(() async {
          await container
              .read(selectedRoleProvider.notifier)
              .selectRole(UserRole.family);
        });
        container.read(appRouterProvider).go(RoutePaths.caregiverDashboard);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Open WinterShield Profile'),
          200,
        );
        await tester.ensureVisible(find.text('Open WinterShield Profile'));
        await tester.pumpAndSettle();
        expect(find.text('WinterShield Overview'), findsOneWidget);

        await tester.tap(find.text('Open WinterShield Profile'));
        await tester.pumpAndSettle();
        expect(find.text('WinterShield Caregiver View'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Urgent Alerts vs Winter Reminders'),
          200,
        );
        expect(
          find.text('Urgent Alerts vs Winter Reminders'),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  });
}
