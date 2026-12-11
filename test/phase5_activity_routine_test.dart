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
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/caregiver_activity_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/settings_repository.dart';
import 'package:nightwatch/services/activity_analysis_service.dart';
import 'package:nightwatch/services/json_export_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<SensorReadingModel> _makeReadings({
  required DateTime startUtc,
  required int count,
  required double Function(int i) accelX,
  required double Function(int i) accelY,
  required double Function(int i) accelZ,
  required double Function(int i) gyroMag,
  DataSource dataSource = DataSource.realSensor,
}) {
  final list = <SensorReadingModel>[];
  for (var i = 0; i < count; i++) {
    final t = startUtc.add(Duration(seconds: i * 2));
    list.add(
      SensorReadingModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        sensorType: SensorType.accelerometer,
        timestamp: t,
        x: accelX(i),
        y: accelY(i),
        z: accelZ(i),
        dataSource: dataSource,
      ),
    );
    list.add(
      SensorReadingModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        sensorType: SensorType.gyroscope,
        timestamp: t.add(const Duration(milliseconds: 200)),
        x: gyroMag(i),
        y: 0.0,
        z: 0.0,
        dataSource: dataSource,
      ),
    );
  }
  return list;
}

void main() {
  late Directory hiveDir;
  late Directory exportDir;
  late LocalDatabaseService database;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_p5_hive_');
    exportDir = await Directory.systemTemp.createTemp('nightwatch_p5_export_');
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
    await settingsBox.clear();
    await sessionBox.clear();
  });

  group('Phase 5 ActivityAnalysisService Rule-Based Classification', () {
    const analyzer = ActivityAnalysisService();
    final t0 = DateTime.utc(2026, 12, 10, 9, 0, 0);
    final t1 = t0.add(const Duration(seconds: 30));

    test('classifies stationary period accurately with full stationary duration', () {
      final readings = _makeReadings(
        startUtc: t0,
        count: 10,
        accelX: (_) => 0.02,
        accelY: (_) => -0.01,
        accelZ: (_) => 9.81,
        gyroMag: (_) => 0.01,
      );

      final result = analyzer.analyzeWindow(
        userId: 'elderly_001',
        windowStart: t0,
        windowEnd: t1,
        readings: readings,
      );

      expect(result.summary.activityLevel, ActivityLevel.stationary);
      expect(result.summary.stationaryDurationSeconds, 30);
      expect(result.summary.activeDurationSeconds, 0);
      expect(result.summary.dataSource, DataSource.realSensor);
      expect(result.summary.isEstimatedMetric, isTrue);
      expect(result.summary.reliabilityIndicator, 'high');
    });

    test('distinguishes low, moderate, and high movement patterns', () {
      final lowReadings = _makeReadings(
        startUtc: t0,
        count: 10,
        accelX: (i) => i.isEven ? 0.6 : -0.2,
        accelY: (_) => 0.2,
        accelZ: (i) => i.isEven ? 10.1 : 9.75,
        gyroMag: (_) => 0.25,
      );
      final modReadings = _makeReadings(
        startUtc: t0,
        count: 10,
        accelX: (i) => i.isEven ? 1.5 : -0.5,
        accelY: (_) => 0.8,
        accelZ: (i) => i.isEven ? 10.6 : 9.1,
        gyroMag: (_) => 0.9,
      );
      final highReadings = _makeReadings(
        startUtc: t0,
        count: 10,
        accelX: (i) => i.isEven ? 3.2 : -1.2,
        accelY: (_) => 1.8,
        accelZ: (i) => i.isEven ? 12.6 : 7.8,
        gyroMag: (_) => 2.1,
      );

      final lowRes = analyzer.analyzeWindow(
        userId: 'elderly_001',
        windowStart: t0,
        windowEnd: t1,
        readings: lowReadings,
      );
      final modRes = analyzer.analyzeWindow(
        userId: 'elderly_001',
        windowStart: t0,
        windowEnd: t1,
        readings: modReadings,
      );
      final highRes = analyzer.analyzeWindow(
        userId: 'elderly_001',
        windowStart: t0,
        windowEnd: t1,
        readings: highReadings,
      );

      expect(lowRes.summary.activityLevel, ActivityLevel.lowMovement);
      expect(modRes.summary.activityLevel, ActivityLevel.moderateMovement);
      expect(highRes.summary.activityLevel, ActivityLevel.highMovement);
      expect(
        modRes.summary.movementScore,
        greaterThan(lowRes.summary.movementScore),
      );
      expect(
        highRes.summary.movementScore,
        greaterThan(modRes.summary.movementScore),
      );
    });

    test('filters single isolated sensor spike and classifies sustained sudden motion', () {
      // Single spike only at index 4 -> must NOT classify as SUDDEN_MOVEMENT
      final singleSpike = _makeReadings(
        startUtc: t0,
        count: 10,
        accelX: (i) => i == 4 ? 14.0 : 0.1,
        accelY: (_) => 0.1,
        accelZ: (i) => i == 4 ? 16.0 : 9.81,
        gyroMag: (_) => 0.05,
      );
      final singleRes = analyzer.analyzeWindow(
        userId: 'elderly_001',
        windowStart: t0,
        windowEnd: t1,
        readings: singleSpike,
      );
      expect(singleRes.features.singleSpikeFiltered, isTrue);
      expect(
        singleRes.summary.activityLevel,
        isNot(equals(ActivityLevel.suddenMovement)),
      );

      // Multiple corroborated sudden samples across the window
      final sustainedSudden = _makeReadings(
        startUtc: t0,
        count: 10,
        accelX: (i) => (i >= 3 && i <= 5) ? 11.0 : 0.3,
        accelY: (i) => (i >= 3 && i <= 5) ? 6.5 : 0.1,
        accelZ: (i) => (i >= 3 && i <= 5) ? 14.5 : 9.85,
        gyroMag: (i) => (i >= 3 && i <= 5) ? 4.2 : 0.1,
      );
      final suddenRes = analyzer.analyzeWindow(
        userId: 'elderly_001',
        windowStart: t0,
        windowEnd: t1,
        readings: sustainedSudden,
      );
      expect(suddenRes.summary.activityLevel, ActivityLevel.suddenMovement);
    });

    test('aggregates series across windows and serializes/exports cleanly', () async {
      final combined = [
        ..._makeReadings(
          startUtc: t0,
          count: 8,
          accelX: (_) => 0.02,
          accelY: (_) => 0.01,
          accelZ: (_) => 9.81,
          gyroMag: (_) => 0.01,
        ),
        ..._makeReadings(
          startUtc: t0.add(const Duration(seconds: 35)),
          count: 8,
          accelX: (i) => i.isEven ? 1.4 : -0.6,
          accelY: (_) => 0.7,
          accelZ: (_) => 10.5,
          gyroMag: (_) => 0.85,
        ),
      ];

      final results = analyzer.analyzeSeries(
        userId: 'elderly_001',
        readings: combined,
        windowDuration: const Duration(seconds: 30),
      );
      expect(results.length, 2);
      expect(results[0].summary.activityLevel, ActivityLevel.stationary);
      expect(results[1].summary.activityLevel, ActivityLevel.moderateMovement);

      final summaryRepo = ActivitySummaryRepository(database: database);
      await summaryRepo.saveBatch(results.map((r) => r.summary).toList());
      expect(summaryRepo.count, 2);

      final exportService = JsonExportService(
        directoryProvider: () async => exportDir,
      );
      final exportRes = await exportService.exportActivitySummaries(
        summaryRepo.getSummaries(userId: 'elderly_001'),
        userId: 'elderly_001',
      );
      final jsonMap =
          jsonDecode(await File(exportRes.filePath).readAsString())
              as Map<String, dynamic>;
      expect(jsonMap['record_count'], 2);

      final roundTripped = ActivitySummaryModel.fromJson(
        (jsonMap['records'] as List).first as Map<String, dynamic>,
      );
      expect(roundTripped.isEstimatedMetric, isTrue);
      expect(roundTripped.reliabilityIndicator, isNotEmpty);
    });
  });

  group('Phase 5 RoutineMonitoringService & Caregiver Preparation', () {
    const routineService = RoutineMonitoringService();
    const config = RoutineConfigModel(
      wakeHour: 7,
      wakeMinute: 0,
      sleepHour: 22,
      sleepMinute: 0,
      morningCheckInHour: 9,
      morningCheckInMinute: 0,
      checkInGraceMinutes: 60,
      usualActivityPreference: UsualActivityPreference.lightMovement,
      consecutiveWindowsBeforeDeviation: 3,
    );

    test('does not flag a single unusual window, but detects sustained routine deviations', () {
      final nowLocal = DateTime(2026, 12, 10, 14, 0);
      final nowUtc = nowLocal.toUtc();
      final checkIn = CheckInModel.create(
        userId: 'elderly_001',
        timestamp: DateTime(2026, 12, 10, 8, 45).toUtc(),
        status: 'okay',
      );

      // Only 1 stationary daytime window -> quietPeriod, NO deviation candidate
      final singleQuiet = [
        ActivitySummaryModel.create(
          userId: 'elderly_001',
          windowStart: nowUtc.subtract(const Duration(minutes: 2)),
          windowEnd: nowUtc,
          activityLevel: ActivityLevel.stationary,
          movementScore: 1.5,
          stationaryDurationSeconds: 120,
          activeDurationSeconds: 0,
          classificationConfidence: 0.9,
          dataSource: DataSource.realSensor,
        ),
      ];
      final evalSingle = routineService.evaluateRoutine(
        userId: 'elderly_001',
        config: config,
        summaries: singleQuiet,
        checkIns: [checkIn],
        now: nowUtc,
      );
      expect(evalSingle.candidates, isEmpty);
      expect(evalSingle.status, RoutineAlignmentStatus.quietPeriod);

      // 3 consecutive stationary daytime windows -> deviation candidate raised
      final prolongedQuiet = List.generate(3, (i) {
        final end = nowUtc.subtract(Duration(minutes: (2 - i) * 5));
        return ActivitySummaryModel.create(
          userId: 'elderly_001',
          windowStart: end.subtract(const Duration(minutes: 5)),
          windowEnd: end,
          activityLevel: ActivityLevel.stationary,
          movementScore: 1.2,
          stationaryDurationSeconds: 300,
          activeDurationSeconds: 0,
          classificationConfidence: 0.92,
          dataSource: DataSource.realSensor,
        );
      });
      final evalProlonged = routineService.evaluateRoutine(
        userId: 'elderly_001',
        config: config,
        summaries: prolongedQuiet,
        checkIns: [checkIn],
        now: nowUtc,
      );
      expect(evalProlonged.status, RoutineAlignmentStatus.watchCandidate);
      expect(evalProlonged.candidates, hasLength(1));
      expect(
        evalProlonged.candidates.single.deviationType,
        RoutineDeviationType.prolongedDaytimeInactivity,
      );
      expect(evalProlonged.realSummaryCount, 3);
      expect(evalProlonged.simulatedSummaryCount, 0);

      // Missed morning check-in past grace period
      final evalMissedCheckIn = routineService.evaluateRoutine(
        userId: 'elderly_001',
        config: config,
        summaries: [
          ActivitySummaryModel.create(
            userId: 'elderly_001',
            windowStart: nowUtc.subtract(const Duration(minutes: 5)),
            windowEnd: nowUtc,
            activityLevel: ActivityLevel.moderateMovement,
            movementScore: 22.0,
            stationaryDurationSeconds: 90,
            activeDurationSeconds: 210,
            classificationConfidence: 0.9,
            dataSource: DataSource.realSensor,
          ),
        ],
        checkIns: const [],
        now: nowUtc,
      );
      expect(
        evalMissedCheckIn.candidates.any(
          (c) => c.deviationType == RoutineDeviationType.missedCheckInWindow,
        ),
        isTrue,
      );
    });

    test('RoutineConfigModel serializes and CaregiverActivityRepository exposes processed digests only', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(
        preferences: prefs,
        settingsBox: settingsBox,
        sessionBox: sessionBox,
      );
      final settingsRepo = SettingsRepository(storage: storage);
      final summaryRepo = ActivitySummaryRepository(database: database);
      final checkInRepo = CheckInRepository(database: database);

      await settingsRepo.saveRoutineConfig(config);
      final loaded = settingsRepo.loadRoutineConfig();
      expect(loaded.wakeHour, 7);
      expect(loaded.sleepHour, 22);
      expect(loaded.morningCheckInHour, 9);
      expect(loaded.consecutiveWindowsBeforeDeviation, 3);

      final nowUtc = DateTime.now().toUtc();
      await summaryRepo.saveSummary(
        ActivitySummaryModel.create(
          userId: 'elderly_001',
          windowStart: nowUtc.subtract(const Duration(minutes: 5)),
          windowEnd: nowUtc,
          activityLevel: ActivityLevel.moderateMovement,
          movementScore: 26.5,
          stationaryDurationSeconds: 100,
          activeDurationSeconds: 200,
          classificationConfidence: 0.88,
          dataSource: DataSource.realSensor,
        ),
      );

      final caregiverRepo = CaregiverActivityRepository(
        summaryRepository: summaryRepo,
        checkInRepository: checkInRepo,
        settingsRepository: settingsRepo,
      );
      final digest = caregiverRepo.getDailyDigest(
        elderlyUserId: 'elderly_001',
        now: nowUtc,
      );
      expect(digest.hasRealSensorData, isTrue);
      expect(digest.summaries, hasLength(1));
      expect(
        digest.evaluation.latestActivityLevel,
        ActivityLevel.moderateMovement,
      );
    });
  });

  testWidgets(
    'Elderly Activity UI distinguishes real sensor summaries from demo data and renders routine status',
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

      final nowUtc = DateTime.now().toUtc();
      final widgetDb = LocalDatabaseService.inMemory();
      final summaryRepo = ActivitySummaryRepository(database: widgetDb);
      await summaryRepo.saveSummary(
        ActivitySummaryModel.create(
          userId: 'elderly_001',
          windowStart: nowUtc.subtract(const Duration(minutes: 5)),
          windowEnd: nowUtc,
          activityLevel: ActivityLevel.moderateMovement,
          movementScore: 28.0,
          stationaryDurationSeconds: 100,
          activeDurationSeconds: 200,
          classificationConfidence: 0.91,
          dataSource: DataSource.realSensor,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage),
            localDatabaseServiceProvider.overrideWithValue(widgetDb),
            elderlyRoutineEvaluationProvider.overrideWith((ref) {
              return const RoutineMonitoringService().evaluateRoutine(
                userId: 'elderly_001',
                config: const RoutineConfigModel(),
                summaries: summaryRepo.getSummaries(userId: 'elderly_001'),
                checkIns: const [],
                now: nowUtc,
              );
            }),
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
      container.read(appRouterProvider).go(RoutePaths.elderlyActivity);
      await tester.pumpAndSettle();

      expect(find.text('Your Daily Routine'), findsOneWidget);
      expect(find.text('Real Sensor Data (1)'), findsOneWidget);
      expect(find.text('Moderate Movement'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Routine & Baseline Status'),
        200,
      );
      expect(find.text('Routine & Baseline Status'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    },
  );
}
