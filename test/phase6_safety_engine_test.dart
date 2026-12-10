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
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';
import 'package:nightwatch/services/safety_monitoring_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/sensor_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _FakeAlertDisplayGateway implements LocalAlertDisplayGateway {
  final List<({int id, String title, String body})> displayed = [];

  @override
  Future<void> showCaregiverAlertNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    displayed.add((id: id, title: title, body: body));
  }
}

RoutineEvaluationResult _routineWithCandidates(
  List<RoutineDeviationCandidate> candidates, {
  DateTime? nowUtc,
}) {
  final t = nowUtc ?? DateTime.utc(2026, 12, 10, 14, 0, 0);
  return RoutineEvaluationResult(
    baseline: RoutineBaselineModel(
      userId: 'elderly_001',
      expectedDaytimeMinScore: 8.0,
      expectedDaytimeMaxScore: 38.0,
      expectedNighttimeMaxScore: 8.0,
      observationWindowCount: 4,
      hasObservedRealHistory: true,
      generatedAt: t,
    ),
    status: candidates.isEmpty
        ? RoutineAlignmentStatus.onTrack
        : RoutineAlignmentStatus.watchCandidate,
    explanation: candidates.isEmpty
        ? 'Activity matches configured baseline.'
        : 'Routine deviation candidates flagged.',
    candidates: candidates,
    periodBreakdowns: const [],
    todayActiveSeconds: 1800,
    todayStationarySeconds: 3600,
    todayAverageMovementScore: 18.0,
    latestActivityLevel: ActivityLevel.moderateMovement,
    latestConfidence: 0.85,
    realSummaryCount: 4,
    simulatedSummaryCount: 0,
  );
}

SensorRuntimeSnapshot _healthySnapshot(DateTime nowUtc) {
  return SensorRuntimeSnapshot(
    collectionStatus: SensorCollectionStatus.collecting,
    monitoringActive: true,
    accelerometerAvailable: true,
    gyroscopeAvailable: true,
    accelerometerStreamAlive: true,
    gyroscopeStreamAlive: true,
    activityPermission: SensorPermissionState.granted,
    notificationPermission: SensorPermissionState.granted,
    ignoringBatteryOptimizations: true,
    foregroundServiceActive: true,
    lastSensorUpdateAt: nowUtc.subtract(const Duration(seconds: 10)),
  );
}

void main() {
  late Directory hiveDir;
  late LocalDatabaseService database;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;
  late SafetyEventRepository eventRepo;
  late CheckInRepository checkInRepo;
  late NotificationRepository notificationRepo;
  late LocalDataSyncRepository syncRepo;
  late _FakeAlertDisplayGateway fakeDisplay;
  late CaregiverNotificationQueueService queueService;
  late SafetyMonitoringService safetyService;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_p6_hive_');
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
    eventRepo = SafetyEventRepository(database: database);
    checkInRepo = CheckInRepository(database: database);
    notificationRepo = NotificationRepository(database: database);
    syncRepo = LocalDataSyncRepository(
      database: database,
      sensorReadingRepository: SensorReadingRepository(database: database),
      activitySummaryRepository: ActivitySummaryRepository(database: database),
      safetyEventRepository: eventRepo,
      checkInRepository: checkInRepo,
    );
    fakeDisplay = _FakeAlertDisplayGateway();
    queueService = CaregiverNotificationQueueService(
      notificationRepository: notificationRepo,
      displayGateway: fakeDisplay,
    );
    safetyService = SafetyMonitoringService(
      eventRepository: eventRepo,
      checkInRepository: checkInRepo,
      dataSyncRepository: syncRepo,
      notificationQueueService: queueService,
    );
  });

  group('Phase 6 SafetyMonitoringService Event Detection & Workflows', () {
    final baseUtc = DateTime.utc(2026, 12, 10, 14, 0, 0);

    test(
      'detects POSSIBLE_FALL_LIKE_EVENT from multi-sample sudden motion + rotation + stillness and ignores single spike',
      () async {
        // 1. Single accel spike must NOT trigger POSSIBLE_FALL_LIKE_EVENT
        final singleSpike = [
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc,
            x: 19.5,
            y: 4.0,
            z: 9.81,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.gyroscope,
            timestamp: baseUtc,
            x: 3.5,
            y: 0.2,
            z: 0.1,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc.add(const Duration(seconds: 2)),
            x: 0.1,
            y: 0.1,
            z: 9.81,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc.add(const Duration(seconds: 4)),
            x: 0.0,
            y: 0.0,
            z: 9.81,
            dataSource: DataSource.realSensor,
          ),
        ];

        final singleResult = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: const [],
          routineEvaluation: _routineWithCandidates(const [], nowUtc: baseUtc),
          sensorSnapshot: _healthySnapshot(baseUtc),
          recentReadings: singleSpike,
          now: baseUtc,
        );
        expect(
          singleResult.newlyCreatedEvents.where(
            (e) => e.eventType == SafetyEventType.possibleFallLikeEvent,
          ),
          isEmpty,
        );

        // 2. Multi-sample sudden acceleration + gyro rotation + subsequent stillness
        final fallLikeReadings = [
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc,
            x: 20.0,
            y: 5.0,
            z: 9.81,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc.add(const Duration(seconds: 1)),
            x: 18.0,
            y: 4.5,
            z: 9.81,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.gyroscope,
            timestamp: baseUtc.add(const Duration(seconds: 1)),
            x: 4.2,
            y: 1.0,
            z: 0.5,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc.add(const Duration(seconds: 4)),
            x: 0.05,
            y: 0.02,
            z: 9.81,
            dataSource: DataSource.realSensor,
          ),
          SensorReadingModel.create(
            userId: 'elderly_001',
            deviceId: 'device_001',
            sensorType: SensorType.accelerometer,
            timestamp: baseUtc.add(const Duration(seconds: 6)),
            x: 0.01,
            y: -0.02,
            z: 9.80,
            dataSource: DataSource.realSensor,
          ),
        ];

        final fallResult = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: const [],
          routineEvaluation: _routineWithCandidates(const [], nowUtc: baseUtc),
          sensorSnapshot: _healthySnapshot(baseUtc),
          recentReadings: fallLikeReadings,
          now: baseUtc.add(const Duration(seconds: 10)),
        );

        final fallEvents = fallResult.newlyCreatedEvents
            .where((e) => e.eventType == SafetyEventType.possibleFallLikeEvent)
            .toList();
        expect(fallEvents, hasLength(1));
        expect(fallEvents.first.description, contains('not a confirmed fall'));
        expect(fallEvents.first.description, contains('table or out of reach'));
        expect(fallResult.activeWelfarePrompt, isNotNull);
        expect(
          fallResult.activeWelfarePrompt!.promptMessage,
          'Just checking in! Are you okay?',
        );
      },
    );

    test(
      'simulates and persists all 8 event types with deduplication & caregiver queue behavior',
      () async {
        // 1-3: UNUSUAL_INACTIVITY, MISSED_CHECK_IN, ROUTINE_DEVIATION
        final candidates = [
          RoutineDeviationCandidate(
            candidateId: 'cand_1',
            userId: 'elderly_001',
            deviationType: RoutineDeviationType.prolongedDaytimeInactivity,
            detectedAt: baseUtc,
            consecutiveUnusualWindows: 3,
            summaryWindowIds: const ['w1', 'w2', 'w3'],
            title: 'Extended Stationary Period',
            description: 'Three consecutive daytime windows were stationary.',
            confidence: 0.82,
            dataSource: DataSource.realSensor,
          ),
          RoutineDeviationCandidate(
            candidateId: 'cand_2',
            userId: 'elderly_001',
            deviationType: RoutineDeviationType.missedCheckInWindow,
            detectedAt: baseUtc,
            consecutiveUnusualWindows: 2,
            summaryWindowIds: const [],
            title: 'Missed Morning Check-in',
            description: 'Morning check-in grace window elapsed.',
            confidence: 0.90,
            dataSource: DataSource.userAction,
          ),
          RoutineDeviationCandidate(
            candidateId: 'cand_3',
            userId: 'elderly_001',
            deviationType: RoutineDeviationType.unusualNighttimeActivity,
            detectedAt: baseUtc,
            consecutiveUnusualWindows: 3,
            summaryWindowIds: const ['w4', 'w5', 'w6'],
            title: 'Unusual Nighttime Movement',
            description: 'Repeated movement during sleep schedule.',
            confidence: 0.78,
            dataSource: DataSource.realSensor,
          ),
        ];

        final firstEval = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: const [],
          routineEvaluation: _routineWithCandidates(candidates, nowUtc: baseUtc),
          sensorSnapshot: _healthySnapshot(baseUtc),
          now: baseUtc,
        );
        expect(
          firstEval.newlyCreatedEvents.map((e) => e.eventType),
          containsAll([
            SafetyEventType.unusualInactivity,
            SafetyEventType.missedCheckIn,
            SafetyEventType.routineDeviation,
          ]),
        );

        // Deduplication check: re-evaluating 2 minutes later does NOT duplicate active events
        final dupEval = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: const [],
          routineEvaluation: _routineWithCandidates(candidates, nowUtc: baseUtc),
          sensorSnapshot: _healthySnapshot(
            baseUtc.add(const Duration(minutes: 2)),
          ),
          now: baseUtc.add(const Duration(minutes: 2)),
        );
        expect(dupEval.newlyCreatedEvents, isEmpty);

        // 4: UNANSWERED_WELFARE_PROMPT after timeout
        final expired = await safetyService.checkWelfarePromptTimeout(
          elderlyDisplayName: 'Arthur Miller',
          now: baseUtc.add(const Duration(minutes: 4)),
        );
        expect(expired, isNotNull);
        expect(expired!.eventType, SafetyEventType.unansweredWelfarePrompt);
        expect(expired.requiresCaregiverAttention, isTrue);

        // 5 & 6: DEVICE_OFFLINE and MONITORING_UNAVAILABLE (reliability guards)
        final offlineEval = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: const [],
          routineEvaluation: _routineWithCandidates(const [], nowUtc: baseUtc),
          sensorSnapshot: const SensorRuntimeSnapshot(
            collectionStatus: SensorCollectionStatus.permissionDenied,
            monitoringActive: false,
            accelerometerAvailable: true,
            gyroscopeAvailable: false,
            activityPermission: SensorPermissionState.denied,
          ),
          isDeviceOnline: false,
          isAppSuspended: true,
          now: baseUtc.add(const Duration(minutes: 5)),
        );
        expect(
          offlineEval.newlyCreatedEvents.map((e) => e.eventType),
          containsAll([
            SafetyEventType.deviceOffline,
            SafetyEventType.monitoringUnavailable,
          ]),
        );
        expect(offlineEval.reliabilityStatus.isReliable, isFalse);
        expect(offlineEval.reliabilityStatus.isDeviceOffline, isTrue);
        expect(offlineEval.reliabilityStatus.isPermissionRevoked, isTrue);
        expect(offlineEval.reliabilityStatus.isStreamSuspendedOrStopped, isTrue);
        // Never treat offline / permission issues as emergency
        for (final event in offlineEval.newlyCreatedEvents) {
          expect(event.severity, isNot(SafetyEventSeverity.critical));
          expect(event.requiresCaregiverAttention, isFalse);
        }

        // 7: POSSIBLE_FALL_LIKE_EVENT via summary sequence
        final fallEval = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: [
            ActivitySummaryModel.create(
              userId: 'elderly_001',
              windowStart: baseUtc,
              windowEnd: baseUtc.add(const Duration(seconds: 30)),
              activityLevel: ActivityLevel.suddenMovement,
              movementScore: 68.0,
              stationaryDurationSeconds: 5,
              activeDurationSeconds: 25,
              classificationConfidence: 0.9,
              dataSource: DataSource.realSensor,
            ),
            ActivitySummaryModel.create(
              userId: 'elderly_001',
              windowStart: baseUtc.add(const Duration(seconds: 30)),
              windowEnd: baseUtc.add(const Duration(seconds: 60)),
              activityLevel: ActivityLevel.stationary,
              movementScore: 1.0,
              stationaryDurationSeconds: 30,
              activeDurationSeconds: 0,
              classificationConfidence: 0.92,
              dataSource: DataSource.realSensor,
            ),
          ],
          routineEvaluation: _routineWithCandidates(const [], nowUtc: baseUtc),
          sensorSnapshot: _healthySnapshot(
            baseUtc.add(const Duration(minutes: 6)),
          ),
          now: baseUtc.add(const Duration(minutes: 6)),
        );
        expect(
          fallEval.newlyCreatedEvents.map((e) => e.eventType),
          contains(SafetyEventType.possibleFallLikeEvent),
        );

        // 8: EMERGENCY_SOS
        final sos = await safetyService.triggerEmergencySos(
          userId: 'elderly_001',
          elderlyDisplayName: 'Arthur Miller',
          now: baseUtc.add(const Duration(minutes: 7)),
        );
        expect(sos.eventType, SafetyEventType.emergencySos);
        expect(sos.severity, SafetyEventSeverity.critical);
        expect(sos.requiresCaregiverAttention, isTrue);

        final allEvents = eventRepo.getEvents(userId: 'elderly_001');
        expect(
          allEvents.map((e) => e.eventType).toSet(),
          containsAll([
            SafetyEventType.possibleFallLikeEvent,
            SafetyEventType.unusualInactivity,
            SafetyEventType.routineDeviation,
            SafetyEventType.missedCheckIn,
            SafetyEventType.unansweredWelfarePrompt,
            SafetyEventType.deviceOffline,
            SafetyEventType.monitoringUnavailable,
            SafetyEventType.emergencySos,
          ]),
        );

        // Verify JSON serialization + MonitoringPayloadModel compatibility for all 8 events
        final payload = MonitoringPayloadModel.create(
          userId: 'elderly_001',
          deviceId: 'device_001',
          timezone: 'Asia/Kolkata',
          monitoringStatus: MonitoringState.active,
          safetyEvents: allEvents,
          deviceStatus: DeviceStatusModel.create(
            deviceId: 'device_001',
            batteryLevel: 85,
            isCharging: false,
            networkStatus: 'online',
            lastHeartbeatAt: baseUtc,
            appVersion: '1.0.0+1',
          ),
        );
        final decoded =
            jsonDecode(jsonEncode(payload.toJson())) as Map<String, dynamic>;
        final parsed = MonitoringPayloadModel.fromJson(decoded);
        expect(parsed.safetyEvents, hasLength(allEvents.length));
        expect(
          parsed.safetyEvents.first.toJson()['event_type'],
          isA<String>(),
        );
      },
    );

    test(
      'welfare check outcome A (responds Okay) vs outcome B (I Need Help) vs outcome C (no response)',
      () async {
        // Outcome A: responds I'm Okay -> resolves event, records check-in, NO escalation notification
        final triggerA = SafetyEventModel.create(
          userId: 'elderly_001',
          eventType: SafetyEventType.unusualInactivity,
          severity: SafetyEventSeverity.medium,
          timestamp: baseUtc,
          description: 'Extended inactivity noted.',
          detectionSource: 'routine_inactivity_detector',
          dataSource: DataSource.realSensor,
        );
        await eventRepo.saveEvent(triggerA);
        safetyService.openWelfarePrompt(
          userId: 'elderly_001',
          triggerEventId: triggerA.eventId,
          triggerEventType: triggerA.eventType,
          now: baseUtc,
        );

        await safetyService.respondOkay(
          userId: 'elderly_001',
          now: baseUtc.add(const Duration(seconds: 15)),
        );
        final updatedA = eventRepo.getById(triggerA.eventId)!;
        expect(updatedA.acknowledged, isTrue);
        expect(updatedA.resolved, isTrue);
        expect(updatedA.requiresCaregiverAttention, isFalse);
        expect(updatedA.welfareCheckResponse, 'okay');
        expect(updatedA.welfareCheckRespondedAt, isNotNull);
        expect(checkInRepo.getCheckIns(userId: 'elderly_001'), hasLength(1));
        expect(queueService.getQueuedNotifications(), isEmpty);

        // Outcome B: selects I Need Help -> high-priority SOS + local caregiver queue
        final triggerB = SafetyEventModel.create(
          userId: 'elderly_001',
          eventType: SafetyEventType.routineDeviation,
          severity: SafetyEventSeverity.medium,
          timestamp: baseUtc.add(const Duration(minutes: 2)),
          description: 'Routine deviation check.',
          detectionSource: 'routine_deviation_monitor',
          dataSource: DataSource.realSensor,
        );
        await eventRepo.saveEvent(triggerB);
        safetyService.openWelfarePrompt(
          userId: 'elderly_001',
          triggerEventId: triggerB.eventId,
          triggerEventType: triggerB.eventType,
          now: baseUtc.add(const Duration(minutes: 2)),
        );

        final helpSos = await safetyService.respondNeedsHelp(
          userId: 'elderly_001',
          elderlyDisplayName: 'Arthur Miller',
          now: baseUtc.add(const Duration(minutes: 2, seconds: 10)),
        );
        expect(helpSos.eventType, SafetyEventType.emergencySos);
        expect(helpSos.severity, SafetyEventSeverity.critical);
        expect(helpSos.relatedEventId, triggerB.eventId);
        expect(queueService.getQueuedNotifications(), hasLength(1));
        expect(fakeDisplay.displayed, hasLength(1));

        // Outcome C: does not respond -> UNANSWERED_WELFARE_PROMPT + queued alert
        final triggerC = SafetyEventModel.create(
          userId: 'elderly_001',
          eventType: SafetyEventType.missedCheckIn,
          severity: SafetyEventSeverity.medium,
          timestamp: baseUtc.add(const Duration(minutes: 10)),
          description: 'Missed morning check-in.',
          detectionSource: 'check_in_schedule_monitor',
          dataSource: DataSource.userAction,
        );
        await eventRepo.saveEvent(triggerC);
        safetyService.openWelfarePrompt(
          userId: 'elderly_001',
          triggerEventId: triggerC.eventId,
          triggerEventType: triggerC.eventType,
          now: baseUtc.add(const Duration(minutes: 10)),
        );

        final expired = await safetyService.checkWelfarePromptTimeout(
          elderlyDisplayName: 'Arthur Miller',
          now: baseUtc.add(const Duration(minutes: 14)),
        );
        expect(expired, isNotNull);
        expect(expired!.eventType, SafetyEventType.unansweredWelfarePrompt);
        expect(expired.requiresCaregiverAttention, isTrue);
        expect(queueService.getQueuedNotifications(), hasLength(2));
        expect(fakeDisplay.displayed, hasLength(2));
      },
    );

    test(
      'monitoring paused and stale sensor readings do not generate false emergencies',
      () async {
        final pausedEval = await safetyService.evaluateSafetyState(
          userId: 'elderly_001',
          summaries: const [],
          routineEvaluation: _routineWithCandidates(
            [
              RoutineDeviationCandidate(
                candidateId: 'cand_ignored',
                userId: 'elderly_001',
                deviationType: RoutineDeviationType.prolongedDaytimeInactivity,
                detectedAt: baseUtc,
                consecutiveUnusualWindows: 3,
                summaryWindowIds: const ['w1'],
                title: 'Ignored while paused',
                description: 'Should not trigger movement alerts while paused.',
                confidence: 0.7,
                dataSource: DataSource.realSensor,
              ),
            ],
            nowUtc: baseUtc,
          ),
          sensorSnapshot: SensorRuntimeSnapshot(
            collectionStatus: SensorCollectionStatus.paused,
            monitoringActive: false,
            accelerometerAvailable: true,
            gyroscopeAvailable: true,
            activityPermission: SensorPermissionState.granted,
            lastSensorUpdateAt: baseUtc.subtract(const Duration(minutes: 12)),
          ),
          isMonitoringPaused: true,
          now: baseUtc,
        );

        expect(pausedEval.reliabilityStatus.isMonitoringPaused, isTrue);
        expect(pausedEval.reliabilityStatus.hasNoRecentReadings, isTrue);
        expect(
          pausedEval.newlyCreatedEvents.where(
            (e) =>
                e.eventType == SafetyEventType.unusualInactivity ||
                e.eventType == SafetyEventType.possibleFallLikeEvent,
          ),
          isEmpty,
        );
      },
    );
  });

  group('Phase 6 UI Integration (Welfare Check, Emergency SOS, Incident History)', () {
    testWidgets(
      'WelfareCheckPromptScreen renders prompt options and handles I\'m Okay without escalation',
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
              localAlertDisplayGatewayProvider.overrideWithValue(fakeDisplay),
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
                phoneNumber: '5552345678',
                password: 'secret123',
                rememberMe: false,
              );
          await container
              .read(selectedRoleProvider.notifier)
              .selectRole(UserRole.elderly);
          await container
              .read(safetyEngineProvider.notifier)
              .openWelfarePromptForEvent();
        });

        container.read(appRouterProvider).go(RoutePaths.elderlyWelfareCheck);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Just checking in! Are you okay?'), findsOneWidget);
        expect(find.text("I'm Okay"), findsOneWidget);
        expect(find.text('I Need Help'), findsOneWidget);
        expect(find.text('Call My Family'), findsOneWidget);

        await tester.ensureVisible(find.text("I'm Okay"));
        await tester.pump();
        await tester.tap(find.text("I'm Okay"));
        await tester.pumpAndSettle();

        expect(find.text('Thank you, Arthur!'), findsOneWidget);
        expect(
          find.text("We've recorded that you're okay. No family alert was sent."),
          findsOneWidget,
        );
        expect(
          container.read(notificationRepositoryProvider).getNotifications(),
          isEmpty,
        );
      },
    );

    testWidgets(
      'EmergencySosScreen cancel prevents SOS, confirming creates SOS & appears in Caregiver Alerts',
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
              localAlertDisplayGatewayProvider.overrideWithValue(fakeDisplay),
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
                phoneNumber: '5552345678',
                password: 'secret123',
                rememberMe: false,
              );
          await container
              .read(selectedRoleProvider.notifier)
              .selectRole(UserRole.elderly);
        });

        container.read(appRouterProvider).go(RoutePaths.elderlySos);
        await tester.pumpAndSettle();

        // 1. Open dialog and cancel -> no SOS event created
        await tester.tap(find.text('SOS'));
        await tester.pumpAndSettle();
        expect(find.text('Send Emergency Alert?'), findsOneWidget);

        await tester.tap(find.text('Cancel — Pressed by Mistake'));
        await tester.pumpAndSettle();
        expect(
          container
              .read(safetyEventRepositoryProvider)
              .getEvents(userId: 'elderly_001'),
          isEmpty,
        );

        // 2. Open dialog and confirm -> EMERGENCY_SOS saved & caregiver notification queued
        await tester.tap(find.text('SOS'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Yes, Send Emergency Alert'));
        await tester.pump();
        await tester.tap(find.text('Yes, Send Emergency Alert'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Emergency alert (EMERGENCY_SOS) saved locally'),
          findsOneWidget,
        );
        final userId = container.read(currentUserProvider)?.id ?? 'elderly_001';
        final events = container
            .read(safetyEventRepositoryProvider)
            .getEvents(userId: userId);
        expect(events, hasLength(1));
        expect(events.first.eventType, SafetyEventType.emergencySos);
        expect(
          container.read(notificationRepositoryProvider).getNotifications(),
          hasLength(1),
        );

        // 3. Switch to caregiver Alerts & Notifications -> verify queued alert and event appear
        await tester.runAsync(() async {
          await container
              .read(selectedRoleProvider.notifier)
              .selectRole(UserRole.family);
        });
        container.read(appRouterProvider).go(RoutePaths.caregiverAlerts);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.textContaining('Local Caregiver Queue:'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Emergency SOS'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Emergency SOS'), findsWidgets);
      },
    );
  });
}
