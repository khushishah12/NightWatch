import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/caregiver_profile_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/elderly_profile_model.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/user_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/repositories/user_profile_repository.dart';
import 'package:nightwatch/services/json_export_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory hiveTempDir;
  late Directory exportTempDir;
  late LocalDatabaseService database;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;

  setUpAll(() async {
    hiveTempDir = await Directory.systemTemp.createTemp('nightwatch_p3_hive_');
    exportTempDir = await Directory.systemTemp.createTemp(
      'nightwatch_p3_export_',
    );
    Hive.init(hiveTempDir.path);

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
    if (hiveTempDir.existsSync()) {
      await hiveTempDir.delete(recursive: true);
    }
    if (exportTempDir.existsSync()) {
      await exportTempDir.delete(recursive: true);
    }
  });

  setUp(() async {
    await database.clearAll();
  });

  group('Phase 3 Models, Serialization, Validation, and Timestamps', () {
    test('round-trips all domain models through JSON with UTC timestamps and unique IDs', () {
      final localTime = DateTime(2026, 12, 10, 18, 30, 15);
      final user = UserModel.create(
        fullName: 'Arthur Miller',
        phoneNumber: '5552345678',
        email: 'arthur@nightwatch.local',
        role: UserRole.elderly,
        createdAt: localTime,
      );
      final user2 = UserModel.create(
        fullName: 'Arthur Miller',
        phoneNumber: '5552345678',
        email: 'arthur@nightwatch.local',
        createdAt: localTime,
      );
      expect(user.id, isNotEmpty);
      expect(user2.id, isNotEmpty);
      expect(user.id, isNot(equals(user2.id)));

      final userRoundTrip = UserModel.fromJson(user.toJson());
      expect(userRoundTrip.id, user.id);
      expect(userRoundTrip.role, UserRole.elderly);
      expect(userRoundTrip.createdAt.isUtc, isTrue);

      final elderlyProfile = ElderlyProfileModel.create(
        userId: user.id,
        fullName: user.fullName,
        phoneNumber: user.phoneNumber,
        sleepStartHour: 22,
        sleepEndHour: 7,
        emergencyContactIds: const ['contact_1'],
        connectedCaregiverIds: const ['caregiver_1'],
      );
      final elderlyRoundTrip = ElderlyProfileModel.fromJson(
        elderlyProfile.toJson(),
      );
      expect(elderlyRoundTrip.profileId, elderlyProfile.profileId);
      expect(elderlyRoundTrip.emergencyContactIds, ['contact_1']);

      final caregiverProfile = CaregiverProfileModel.create(
        userId: 'caregiver_001',
        fullName: 'Sarah Miller',
        relationshipToElderly: 'Daughter',
        phoneNumber: '5559876543',
        connectedElderlyIds: [user.id],
      );
      final caregiverRoundTrip = CaregiverProfileModel.fromJson(
        caregiverProfile.toJson(),
      );
      expect(caregiverRoundTrip.profileId, caregiverProfile.profileId);
      expect(caregiverRoundTrip.relationshipToElderly, 'Daughter');

      final accel = SensorReadingModel.create(
        userId: user.id,
        deviceId: 'device_001',
        sensorType: SensorType.accelerometer,
        timestamp: localTime,
        x: 0.12,
        y: -0.05,
        z: 9.81,
        dataSource: DataSource.realSensor,
      );
      final gyro = SensorReadingModel.create(
        userId: user.id,
        deviceId: 'device_001',
        sensorType: SensorType.gyroscope,
        timestamp: localTime.add(const Duration(seconds: 1)),
        x: 0.01,
        y: 0.02,
        z: -0.01,
        dataSource: DataSource.simulated,
      );
      expect(accel.recordId, isNot(equals(gyro.recordId)));
      expect(accel.unit, 'm/s^2');
      expect(gyro.unit, 'rad/s');
      expect(accel.isSimulated, isFalse);
      expect(gyro.isSimulated, isTrue);

      final accelJson = accel.toJson();
      expect(accelJson['timestamp'], DateTimeUtils.toUtcIsoString(localTime));
      expect(accelJson['timestamp'].toString().endsWith('Z'), isTrue);
      expect(SensorReadingModel.fromJson(accelJson).dataSource, DataSource.realSensor);
      expect(SensorReadingModel.fromJson(gyro.toJson()).dataSource, DataSource.simulated);

      final summary = ActivitySummaryModel.create(
        userId: user.id,
        windowStart: localTime.subtract(const Duration(minutes: 15)),
        windowEnd: localTime,
        activityLevel: ActivityLevel.moderate,
        movementScore: 54.2,
        stationaryDurationSeconds: 500,
        activeDurationSeconds: 400,
        classificationConfidence: 0.91,
        dataSource: DataSource.simulated,
      );
      final summaryRoundTrip = ActivitySummaryModel.fromJson(summary.toJson());
      expect(summaryRoundTrip.summaryId, summary.summaryId);
      expect(summaryRoundTrip.activityLevel, ActivityLevel.moderate);

      final event = SafetyEventModel.create(
        userId: user.id,
        eventType: SafetyEventType.welfareCheckMissed,
        severity: SafetyEventSeverity.high,
        timestamp: localTime,
        description: 'No response within 2 minutes.',
        detectionSource: 'rule_engine',
        dataSource: DataSource.simulated,
      );
      final eventRoundTrip = SafetyEventModel.fromJson(event.toJson());
      expect(eventRoundTrip.eventId, event.eventId);
      expect(eventRoundTrip.severity, SafetyEventSeverity.high);

      final checkIn = CheckInModel.create(
        userId: user.id,
        timestamp: localTime,
        status: 'okay',
        promptType: 'daily',
      );
      expect(
        CheckInModel.fromJson(checkIn.toJson()).checkInId,
        checkIn.checkInId,
      );

      final notification = NotificationModel.create(
        userId: 'caregiver_001',
        relatedEventId: event.eventId,
        title: 'Safety Check Missed',
        body: 'Arthur Miller did not respond to the evening prompt.',
        severity: SafetyEventSeverity.high,
      );
      expect(
        NotificationModel.fromJson(notification.toJson()).notificationId,
        notification.notificationId,
      );

      final monitoringStatus = MonitoringStatusModel.create(
        userId: user.id,
        deviceId: 'device_001',
        status: MonitoringState.active,
      );
      expect(
        MonitoringStatusModel.fromJson(monitoringStatus.toJson()).status,
        MonitoringState.active,
      );

      final deviceStatus = DeviceStatusModel.create(
        deviceId: 'device_001',
        batteryLevel: 84,
        isCharging: false,
        networkStatus: 'online',
      );
      expect(
        DeviceStatusModel.fromJson(deviceStatus.toJson()).batteryLevel,
        84,
      );
    });

    test('validates schema constraints and produces exact MonitoringPayloadModel JSON keys', () {
      expect(
        () => ActivitySummaryModel.create(
          userId: 'elderly_001',
          windowStart: DateTime.utc(2026, 12, 10, 12),
          windowEnd: DateTime.utc(2026, 12, 10, 11),
          activityLevel: ActivityLevel.low,
          movementScore: 10,
          stationaryDurationSeconds: 10,
          activeDurationSeconds: 5,
          classificationConfidence: 0.5,
          dataSource: DataSource.simulated,
        ),
        throwsArgumentError,
      );

      expect(
        () => DeviceStatusModel.create(
          deviceId: 'device_001',
          batteryLevel: 120,
        ),
        throwsRangeError,
      );

      final generatedAt = DateTime.utc(2026, 12, 10, 12, 15, 0);
      final reading = SensorReadingModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        sensorType: SensorType.accelerometer,
        timestamp: generatedAt,
        x: 0.1,
        y: 0.2,
        z: 9.8,
        dataSource: DataSource.simulated,
      );
      final summary = ActivitySummaryModel.create(
        userId: 'elderly_001',
        windowStart: generatedAt.subtract(const Duration(minutes: 10)),
        windowEnd: generatedAt,
        activityLevel: ActivityLevel.low,
        movementScore: 20.0,
        stationaryDurationSeconds: 500,
        activeDurationSeconds: 100,
        classificationConfidence: 0.85,
        dataSource: DataSource.simulated,
      );
      final event = SafetyEventModel.create(
        userId: 'elderly_001',
        eventType: SafetyEventType.sosTriggered,
        severity: SafetyEventSeverity.critical,
        timestamp: generatedAt,
        description: 'Manual SOS pressed.',
        detectionSource: 'manual_sos',
        dataSource: DataSource.userAction,
      );
      final checkIn = CheckInModel.create(
        userId: 'elderly_001',
        timestamp: generatedAt,
        status: 'okay',
      );
      final deviceStatus = DeviceStatusModel.create(
        deviceId: 'device_001',
        batteryLevel: 92,
        isCharging: true,
        networkStatus: 'online',
        lastHeartbeatAt: generatedAt,
      );

      final payload = MonitoringPayloadModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        generatedAt: generatedAt,
        timezone: 'Asia/Kolkata',
        monitoringStatus: MonitoringState.active,
        sensorReadings: [reading],
        activitySummaries: [summary],
        safetyEvents: [event],
        checkIns: [checkIn],
        deviceStatus: deviceStatus,
      );

      final json = payload.toJson();
      expect(
        json.keys,
        containsAll([
          'schema_version',
          'message_id',
          'user_id',
          'device_id',
          'generated_at',
          'timezone',
          'monitoring_status',
          'sensor_readings',
          'activity_summaries',
          'safety_events',
          'check_ins',
          'device_status',
        ]),
      );
      expect(json['schema_version'], '1.0');
      expect(json['timezone'], 'Asia/Kolkata');
      expect(json['monitoring_status'], 'active');
      expect(json['generated_at'], '2026-12-10T12:15:00.000Z');
      expect((json['sensor_readings'] as List).length, 1);
      expect((json['device_status'] as Map)['device_id'], 'device_001');

      final decoded = MonitoringPayloadModel.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(decoded.messageId, payload.messageId);
      expect(decoded.sensorReadings.single.recordId, reading.recordId);
      expect(decoded.safetyEvents.single.eventId, event.eventId);
    });
  });

  group('Phase 3 Local Persistence, JSON Export, and Sync Queue', () {
    test('persists profiles, readings, summaries, events, notifications, and check-ins in Hive', () async {
      final profileRepo = UserProfileRepository(database: database);
      final sensorRepo = SensorReadingRepository(
        database: database,
        maxCachedReadings: 5,
      );
      final summaryRepo = ActivitySummaryRepository(database: database);
      final eventRepo = SafetyEventRepository(database: database);
      final notificationRepo = NotificationRepository(database: database);
      final checkInRepo = CheckInRepository(database: database);

      final profile = ElderlyProfileModel.create(
        userId: 'elderly_001',
        fullName: 'Arthur Miller',
        phoneNumber: '5552345678',
      );
      await profileRepo.saveElderlyProfile(profile);
      expect(profileRepo.getElderlyProfile('elderly_001')?.fullName, 'Arthur Miller');

      final baseTime = DateTime.utc(2026, 12, 10, 10, 0, 0);
      final batch = List.generate(
        7,
        (i) => SensorReadingModel.create(
          userId: 'elderly_001',
          deviceId: 'device_001',
          sensorType: i.isEven ? SensorType.accelerometer : SensorType.gyroscope,
          timestamp: baseTime.add(Duration(seconds: i)),
          x: i.toDouble(),
          y: 0.5,
          z: 9.8,
          dataSource: DataSource.simulated,
        ),
      );
      await sensorRepo.saveBatch(batch);
      // Enforces maxCachedReadings = 5 by trimming oldest 2
      expect(sensorRepo.count, 5);
      final recent = sensorRepo.getRecentReadings(limit: 10);
      expect(recent.first.timestamp, baseTime.add(const Duration(seconds: 6)));

      final summary = ActivitySummaryModel.create(
        userId: 'elderly_001',
        windowStart: baseTime,
        windowEnd: baseTime.add(const Duration(minutes: 15)),
        activityLevel: ActivityLevel.low,
        movementScore: 18.0,
        stationaryDurationSeconds: 700,
        activeDurationSeconds: 200,
        classificationConfidence: 0.88,
        dataSource: DataSource.simulated,
      );
      await summaryRepo.saveSummary(summary);
      expect(summaryRepo.getSummaries(userId: 'elderly_001').length, 1);

      final event = SafetyEventModel.create(
        userId: 'elderly_001',
        eventType: SafetyEventType.prolongedInactivity,
        severity: SafetyEventSeverity.medium,
        timestamp: baseTime,
        description: 'Unusual daytime inactivity',
        detectionSource: 'rule_engine',
        dataSource: DataSource.simulated,
      );
      await eventRepo.saveEvent(event);
      await eventRepo.resolveEvent(event.eventId);
      final resolved = eventRepo.getById(event.eventId);
      expect(resolved?.acknowledged, isTrue);
      expect(resolved?.resolved, isTrue);

      final note = NotificationModel.create(
        userId: 'caregiver_001',
        relatedEventId: event.eventId,
        title: 'Inactivity Notice',
        body: 'Please check in on Arthur.',
        severity: SafetyEventSeverity.medium,
      );
      await notificationRepo.saveNotification(note);
      await notificationRepo.markAsRead(note.notificationId);
      expect(notificationRepo.getById(note.notificationId)?.read, isTrue);

      final checkIn = CheckInModel.create(
        userId: 'elderly_001',
        timestamp: baseTime,
        status: 'okay',
      );
      await checkInRepo.saveCheckIn(checkIn);
      expect(checkInRepo.getLatestCheckIn(userId: 'elderly_001')?.status, 'okay');
    });

    test('JsonExportService saves valid JSON files with unique filenames and handles errors', () async {
      final exportService = JsonExportService(
        directoryProvider: () async => exportTempDir,
      );
      final t = DateTime.utc(2026, 12, 10, 11, 0, 0);
      final reading = SensorReadingModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        sensorType: SensorType.accelerometer,
        timestamp: t,
        x: 0.1,
        y: 0.2,
        z: 9.8,
        dataSource: DataSource.simulated,
      );
      final summary = ActivitySummaryModel.create(
        userId: 'elderly_001',
        windowStart: t.subtract(const Duration(minutes: 10)),
        windowEnd: t,
        activityLevel: ActivityLevel.stationary,
        movementScore: 2.0,
        stationaryDurationSeconds: 590,
        activeDurationSeconds: 10,
        classificationConfidence: 0.95,
        dataSource: DataSource.simulated,
      );
      final event = SafetyEventModel.create(
        userId: 'elderly_001',
        eventType: SafetyEventType.welfareCheckAnswered,
        severity: SafetyEventSeverity.info,
        timestamp: t,
        description: 'Prompt answered.',
        detectionSource: 'prompt_manager',
        dataSource: DataSource.userAction,
      );
      final payload = MonitoringPayloadModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        generatedAt: t,
        monitoringStatus: MonitoringState.active,
        sensorReadings: [reading],
        activitySummaries: [summary],
        safetyEvents: [event],
        deviceStatus: DeviceStatusModel.create(deviceId: 'device_001'),
      );

      final res1 = await exportService.exportSensorReadings([reading]);
      final res2 = await exportService.exportSensorReadings([reading]);
      final res3 = await exportService.exportActivitySummaries([summary]);
      final res4 = await exportService.exportSafetyEvents([event]);
      final res5 = await exportService.exportMonitoringPayload(payload);
      final res6 = await exportService.exportMonitoringPayloadBatch([payload]);

      expect(res1.fileName, isNot(equals(res2.fileName)));
      for (final res in [res1, res2, res3, res4, res5, res6]) {
        final file = File(res.filePath);
        expect(file.existsSync(), isTrue);
        final decoded = jsonDecode(await file.readAsString());
        expect(decoded, isA<Map<String, dynamic>>());
      }
      final payloadDecoded = jsonDecode(await File(res5.filePath).readAsString())
          as Map<String, dynamic>;
      expect(payloadDecoded['schema_version'], '1.0');
      expect(payloadDecoded['timezone'], 'Asia/Kolkata');

      // Serialization error handling check
      await expectLater(
        () => exportService.exportRawEncodable(
          category: 'bad_payload',
          data: {'bad_object': Object()},
          recordCount: 1,
        ),
        throwsA(isA<JsonExportException>()),
      );
    });

    test('LocalDataSyncRepository tracks pending batches, synced, failed, and retries locally', () async {
      final sensorRepo = SensorReadingRepository(database: database);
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

      final reading = SensorReadingModel.create(
        userId: 'elderly_001',
        deviceId: 'device_001',
        sensorType: SensorType.accelerometer,
        x: 0.3,
        y: 0.1,
        z: 9.8,
        dataSource: DataSource.simulated,
      );
      await sensorRepo.saveReading(reading);
      await syncRepo.enqueueRecords(
        recordType: SyncRecordType.sensorReading,
        recordIds: [reading.recordId],
      );

      expect((await syncRepo.getPendingRecords()).length, 1);

      final batch = await syncRepo.createPayloadBatch(
        userId: 'elderly_001',
        deviceId: 'device_001',
        timezone: 'Asia/Kolkata',
        monitoringStatus: MonitoringStatusModel.create(
          userId: 'elderly_001',
          deviceId: 'device_001',
          status: MonitoringState.active,
        ),
        deviceStatus: DeviceStatusModel.create(deviceId: 'device_001'),
      );
      expect(batch.status, SyncStatus.syncing);
      expect(batch.payload.sensorReadings.length, 1);

      await syncRepo.markAsFailed(
        batchId: batch.batchId,
        errorMessage: 'Local demo failure',
      );
      expect(syncRepo.getSyncSummary().failedCount, 1);

      final retried = await syncRepo.retryFailedRecords();
      expect(retried.length, 1);
      expect(retried.single.status, SyncStatus.pending);
      expect((await syncRepo.getPendingRecords()).length, 1);

      final batch2 = await syncRepo.createPayloadBatch(
        userId: 'elderly_001',
        deviceId: 'device_001',
        timezone: 'Asia/Kolkata',
        monitoringStatus: MonitoringStatusModel.create(
          userId: 'elderly_001',
          deviceId: 'device_001',
          status: MonitoringState.active,
        ),
        deviceStatus: DeviceStatusModel.create(deviceId: 'device_001'),
      );
      await syncRepo.markAsSynced(batchId: batch2.batchId);
      expect(syncRepo.getSyncSummary().syncedCount, 1);
    });
  });

  testWidgets('Developer Data & JSON Export screen seeds simulated records and exports JSON file', (
    WidgetTester tester,
  ) async {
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
    final customExporter = JsonExportService(
      directoryProvider: () async => exportTempDir,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStorageServiceProvider.overrideWithValue(storage),
          localDatabaseServiceProvider.overrideWithValue(widgetDb),
          jsonExportServiceProvider.overrideWithValue(customExporter),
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
    container.read(appRouterProvider).go(RoutePaths.elderlySettings);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Developer & JSON Export'),
      200,
    );
    await tester.ensureVisible(find.text('Developer & JSON Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Developer & JSON Export'));
    await tester.pumpAndSettle();

    expect(find.text('Developer & JSON Export'), findsOneWidget);
    expect(find.text('AWS Sync Disabled'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Seed Sample Records (Simulated)'),
      200,
    );
    await tester.ensureVisible(find.text('Seed Sample Records (Simulated)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Seed Sample Records (Simulated)'));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      if (find.textContaining('Seeded simulated records').evaluate().isNotEmpty) {
        break;
      }
    }

    await tester.scrollUntilVisible(
      find.text(
        'Seeded simulated records and queued them in LocalDataSyncRepository.',
      ),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text(
        'Seeded simulated records and queued them in LocalDataSyncRepository.',
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Export Complete Monitoring Payload'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Export Complete Monitoring Payload'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Export Complete Monitoring Payload'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Last Exported File'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Last Exported File'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  });
}
