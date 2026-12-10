import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/configuration/sensor_config.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_data_repository.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/json_export_service.dart';
import 'package:nightwatch/services/sensor_pipeline_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/sensor_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSensorStreamSource implements SensorStreamSource {
  StreamController<AccelerometerEvent> accelController =
      StreamController<AccelerometerEvent>.broadcast();
  StreamController<GyroscopeEvent> gyroController =
      StreamController<GyroscopeEvent>.broadcast();

  int accelSubscribeCount = 0;
  int gyroSubscribeCount = 0;

  @override
  Stream<AccelerometerEvent> accelerometerStream(Duration samplingPeriod) {
    accelSubscribeCount++;
    return accelController.stream;
  }

  @override
  Stream<GyroscopeEvent> gyroscopeStream(Duration samplingPeriod) {
    gyroSubscribeCount++;
    return gyroController.stream;
  }
}

class _FakePlatformGateway implements SensorPlatformGateway {
  bool accelAvailable = true;
  bool gyroAvailable = true;
  bool ignoringBattery = true;
  bool bootRecoveryPending = false;
  SensorPermissionState activityPerm = SensorPermissionState.granted;
  SensorPermissionState notifPerm = SensorPermissionState.granted;

  @override
  Future<NativeSensorCapabilities> queryCapabilities() async =>
      NativeSensorCapabilities(
        accelerometerAvailable: accelAvailable,
        gyroscopeAvailable: gyroAvailable,
        ignoringBatteryOptimizations: ignoringBattery,
      );

  @override
  Future<SensorPermissionBundle> checkPermissions() async =>
      SensorPermissionBundle(
        activityRecognition: activityPerm,
        notification: notifPerm,
        ignoringBatteryOptimizations: ignoringBattery,
      );

  @override
  Future<SensorPermissionBundle> requestPermissions() => checkPermissions();

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async {
    ignoringBattery = true;
    return true;
  }

  @override
  Future<bool> openAppNotificationOrPermissionSettings() async => true;

  @override
  Future<bool> consumePendingBootRecovery() async {
    final current = bootRecoveryPending;
    bootRecoveryPending = false;
    return current;
  }
}

class _FakeBackgroundGateway implements BackgroundMonitoringGateway {
  int startCount = 0;
  int stopCount = 0;
  bool shouldSucceed = true;

  @override
  Future<BackgroundMonitoringResult> startForegroundMonitoring({
    required bool activityRecognitionGranted,
    required String statusSubtitle,
  }) async {
    startCount++;
    return BackgroundMonitoringResult(
      active: shouldSucceed,
      errorMessage: shouldSucceed ? null : 'Blocked by OS',
    );
  }

  @override
  Future<void> stopForegroundMonitoring() async {
    stopCount++;
  }
}

void main() {
  late Directory hiveDir;
  late Directory exportDir;
  late LocalDatabaseService database;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_p4_hive_');
    exportDir = await Directory.systemTemp.createTemp('nightwatch_p4_export_');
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
    try {
      if (exportDir.existsSync()) await exportDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await database.clearAll();
  });

  group('Phase 4 SensorService, Pipeline, Retention & Error Handling', () {
    test(
      'collects accelerometer & gyroscope readings, persists to Hive, aggregates, prunes, and exports real JSON',
      () async {
        final streamSource = _FakeSensorStreamSource();
        final platformGateway = _FakePlatformGateway();
        final backgroundGateway = _FakeBackgroundGateway();

        final sensorRepo = SensorDataRepository(database: database);
        final summaryRepo = ActivitySummaryRepository(database: database);
        final eventRepo = SafetyEventRepository(database: database);
        final checkInRepo = CheckInRepository(database: database);
        final syncRepo = LocalDataSyncRepository(
          database: database,
          sensorReadingRepository: sensorRepo,
          activitySummaryRepository: summaryRepo,
          safetyEventRepository: eventRepo,
          checkInRepository: checkInRepo,
        );
        final exportService = JsonExportService(
          directoryProvider: () async => exportDir,
        );
        final pipeline = SensorPipelineService(
          sensorDataRepository: sensorRepo,
          activitySummaryRepository: summaryRepo,
          safetyEventRepository: eventRepo,
          checkInRepository: checkInRepo,
          dataSyncRepository: syncRepo,
          jsonExportService: exportService,
        );

        const config = SensorConfig(
          samplingIntervalMs: 20,
          aggregationIntervalSeconds: 30,
          maxReadingsPerBatch: 4,
          rawRetentionMinutes: 60,
        );

        final service = SensorService(
          streamSource: streamSource,
          platformGateway: platformGateway,
          backgroundGateway: backgroundGateway,
          initialConfig: config,
          onBatchReady: pipeline.ingestBatch,
          onAggregationTick: (start, end) => pipeline.aggregateAndPrune(
            userId: 'elderly_001',
            windowStart: start,
            windowEnd: end,
            config: config,
          ),
        );

        // Starting twice prevents duplicate subscriptions
        await service.startMonitoring(userId: 'elderly_001');
        await service.startMonitoring(userId: 'elderly_001');
        expect(streamSource.accelSubscribeCount, 1);
        expect(streamSource.gyroSubscribeCount, 1);
        expect(service.snapshot.monitoringActive, isTrue);
        expect(service.snapshot.foregroundServiceActive, isTrue);
        expect(service.snapshot.collectionStatus, SensorCollectionStatus.collecting);

        // Simulate device movement & rotation
        final t0 = DateTime.now();
        streamSource.accelController.add(AccelerometerEvent(0.5, 0.2, 10.3, t0));
        await Future<void>.delayed(const Duration(milliseconds: 25));
        streamSource.accelController.add(AccelerometerEvent(1.4, -0.4, 11.2, t0));
        streamSource.gyroController.add(GyroscopeEvent(0.35, -0.22, 0.14, t0));
        await Future<void>.delayed(const Duration(milliseconds: 25));
        streamSource.gyroController.add(GyroscopeEvent(0.45, -0.18, 0.28, t0));

        // 4 samples reached maxReadingsPerBatch -> flushed automatically
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(sensorRepo.count, 4);
        final stored = sensorRepo.getRecentReadings(limit: 10);
        expect(stored.every((r) => r.dataSource == DataSource.realSensor), isTrue);
        expect(
          stored.where((r) => r.sensorType == SensorType.accelerometer).singleOrNull !=
              null ||
              stored.where((r) => r.sensorType == SensorType.accelerometer).length ==
                  2,
          isTrue,
        );
        expect(service.snapshot.latestAccelerometer?.x, 1.4);
        expect(service.snapshot.latestGyroscope?.x, 0.45);
        expect(service.snapshot.lastSensorUpdateAt?.isUtc, isTrue);

        // Save an expired raw reading to verify retention pruning
        await sensorRepo.saveReading(
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: DateTime.now().toUtc().subtract(const Duration(minutes: 120)),
            x: 0.0,
            y: 0.0,
            z: 9.8,
            dataSource: DataSource.realSensor,
          ),
        );
        expect(sensorRepo.count, 5);

        await service.flushAndAggregateNow();
        expect(sensorRepo.count, 4); // Expired reading pruned after aggregation
        expect(summaryRepo.count, 1);
        expect(summaryRepo.getSummaries().first.dataSource, DataSource.realSensor);

        // Export real sensor readings to JSON
        final exportRes = await pipeline.exportStoredSensorReadings(
          userId: 'elderly_001',
        );
        final decoded =
            jsonDecode(await File(exportRes.filePath).readAsString())
                as Map<String, dynamic>;
        expect(decoded['record_count'], 4);
        final firstRecord =
            (decoded['records'] as List).first as Map<String, dynamic>;
        expect(firstRecord['data_source'], 'real_sensor');

        await service.dispose();
        expect(backgroundGateway.stopCount, greaterThanOrEqualTo(1));
      },
    );

    test(
      'handles permission denial, unavailable gyroscope, and stream termination truthfully',
      () async {
        final streamSource = _FakeSensorStreamSource();
        final platformGateway = _FakePlatformGateway()
          ..activityPerm = SensorPermissionState.denied;
        final backgroundGateway = _FakeBackgroundGateway();

        final service = SensorService(
          streamSource: streamSource,
          platformGateway: platformGateway,
          backgroundGateway: backgroundGateway,
        );

        // 1. Permission denied -> never claims active
        await service.startMonitoring(userId: 'elderly_001');
        expect(service.snapshot.monitoringActive, isFalse);
        expect(
          service.snapshot.collectionStatus,
          SensorCollectionStatus.permissionDenied,
        );

        // 2. Grant permission, disable gyroscope -> accelerometer continues gracefully
        platformGateway.activityPerm = SensorPermissionState.granted;
        platformGateway.gyroAvailable = false;
        await service.startMonitoring(userId: 'elderly_001');
        expect(service.snapshot.monitoringActive, isTrue);
        expect(service.snapshot.accelerometerStreamAlive, isTrue);
        expect(service.snapshot.gyroscopeAvailable, isFalse);
        expect(service.snapshot.gyroscopeStreamAlive, isFalse);

        // 3. Stream termination -> monitoringActive flips to false and stops foreground service
        await streamSource.accelController.close();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(service.snapshot.monitoringActive, isFalse);
        expect(
          service.snapshot.collectionStatus,
          SensorCollectionStatus.terminated,
        );
        expect(service.snapshot.foregroundServiceActive, isFalse);
        expect(backgroundGateway.stopCount, greaterThanOrEqualTo(1));

        await service.dispose();
      },
    );

    test(
      'flushes buffered readings when app lifecycle transitions to paused',
      () async {
        final streamSource = _FakeSensorStreamSource();
        final platformGateway = _FakePlatformGateway();
        final backgroundGateway = _FakeBackgroundGateway();
        final sensorRepo = SensorDataRepository(database: database);

        final service = SensorService(
          streamSource: streamSource,
          platformGateway: platformGateway,
          backgroundGateway: backgroundGateway,
          initialConfig: const SensorConfig(maxReadingsPerBatch: 50),
          onBatchReady: sensorRepo.saveBatch,
        );

        await service.startMonitoring(userId: 'elderly_001');
        streamSource.accelController.add(
          AccelerometerEvent(0.2, 0.3, 9.8, DateTime.now()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sensorRepo.count, 0); // Buffered below batch threshold

        await service.handleAppLifecycleState(
          AppLifecycleState.paused,
          isElderlyRole: true,
          isMonitoringPaused: false,
        );
        expect(sensorRepo.count, 1); // Flushed on lifecycle pause

        await service.dispose();
      },
    );
  });

  testWidgets(
    'Elderly dashboard reflects sensor status truthfully and live diagnostics screen updates X/Y/Z values',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.runAsync(() async {
        await settingsBox.clear();
        await sessionBox.clear();
        await database.clearAll();
      });
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(
        preferences: prefs,
        settingsBox: settingsBox,
        sessionBox: sessionBox,
      );
      final streamSource = _FakeSensorStreamSource();
      final platformGateway = _FakePlatformGateway();
      final backgroundGateway = _FakeBackgroundGateway();
      final customExporter = JsonExportService(
        directoryProvider: () async => exportDir,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage),
            jsonExportServiceProvider.overrideWithValue(customExporter),
            sensorStreamSourceProvider.overrideWithValue(streamSource),
            sensorPlatformGatewayProvider.overrideWithValue(platformGateway),
            backgroundMonitoringGatewayProvider.overrideWithValue(
              backgroundGateway,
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
              phoneNumber: '5552345678',
              password: 'secret123',
              rememberMe: false,
            );
        await container
            .read(selectedRoleProvider.notifier)
            .selectRole(UserRole.elderly);
      });
      container.read(appRouterProvider).go(RoutePaths.elderlyDashboard);
      await tester.pumpAndSettle();

      expect(find.text("You're all set!"), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Phone Sensors & Readiness'),
        200,
      );
      expect(find.text('Phone Sensors & Readiness'), findsOneWidget);

      // Emit real sensor sample and verify live diagnostics screen shows X/Y/Z
      streamSource.accelController.add(
        AccelerometerEvent(1.234, -2.500, 9.810, DateTime.now()),
      );
      streamSource.gyroController.add(
        GyroscopeEvent(0.456, 0.123, -0.789, DateTime.now()),
      );
      await tester.pump(const Duration(milliseconds: 50));

      container.read(appRouterProvider).go(RoutePaths.developerSensorDiagnostics);
      await tester.pumpAndSettle();

      expect(find.text('Sensor Diagnostics'), findsOneWidget);
      expect(find.text('1.234'), findsOneWidget);
      expect(find.text('0.456'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Open Developer & Payload Export'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.text('Flush, Aggregate & Export Sensor JSON'),
      );
      await tester.pumpAndSettle();

      final beforeFiles = exportDir.listSync().map((e) => e.path).toSet();
      await tester.tap(find.text('Flush, Aggregate & Export Sensor JSON'));
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        if (find.textContaining('Exported ').evaluate().isNotEmpty) break;
        await tester.drag(find.byType(ListView).first, const Offset(0, -100));
        await tester.pump();
        if (find.textContaining('Exported ').evaluate().isNotEmpty) break;
      }
      final newFiles = exportDir
          .listSync()
          .whereType<File>()
          .where((f) => !beforeFiles.contains(f.path))
          .toList();
      expect(newFiles, hasLength(1));
      final exportedJson =
          jsonDecode(await tester.runAsync(() => newFiles.first.readAsString()) ?? '')
              as Map<String, dynamic>;
      expect(exportedJson['export_type'], 'sensor_readings');
      expect(exportedJson['record_count'], greaterThanOrEqualTo(2));

      expect(find.textContaining('Exported '), findsOneWidget);
    },
  );
}
