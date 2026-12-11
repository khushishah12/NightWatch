import 'dart:math' as math;

import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/sensor_service.dart';
import 'package:uuid/uuid.dart';

/// Configurable thresholds for rule-based safety event detection and deduplication.
class SafetyMonitoringConfig {
  const SafetyMonitoringConfig({
    this.deduplicationCooldown = const Duration(minutes: 15),
    this.welfareResponseTimeout = const Duration(seconds: 165),
    this.fallAccelDeltaThreshold = 7.0,
    this.fallGyroThreshold = 2.8,
    this.abruptShakeAccelDeltaThreshold = 7.5,
    this.abruptShakeGyroThreshold = 3.0,
    this.abruptShakeMinSamples = 2,
    this.promptCooldownAfterOkay = const Duration(minutes: 20),
    this.minSuddenSamplesForFallLike = 2,
    this.postEventStationaryScoreMax = 6.0,
    this.staleSensorThreshold = const Duration(minutes: 5),
  });

  final Duration deduplicationCooldown;
  final Duration welfareResponseTimeout;
  final double fallAccelDeltaThreshold;
  final double fallGyroThreshold;
  final double abruptShakeAccelDeltaThreshold;
  final double abruptShakeGyroThreshold;
  final int abruptShakeMinSamples;
  final Duration promptCooldownAfterOkay;
  final int minSuddenSamplesForFallLike;
  final double postEventStationaryScoreMax;
  final Duration staleSensorThreshold;
}

enum WelfarePromptOutcome {
  pending,
  respondedOkay,
  needsHelp,
  callingFamily,
  unansweredExpired,
}

/// Active welfare-check session shown to the elderly user before caregiver escalation.
class ActiveWelfareCheckSession {
  const ActiveWelfareCheckSession({
    required this.promptId,
    required this.triggerEventId,
    required this.triggerEventType,
    required this.userId,
    required this.promptMessage,
    required this.createdAt,
    required this.expiresAt,
    this.outcome = WelfarePromptOutcome.pending,
    this.respondedAt,
    this.unansweredEventId,
  });

  final String promptId;
  final String triggerEventId;
  final SafetyEventType triggerEventType;
  final String userId;
  final String promptMessage;
  final DateTime createdAt;
  final DateTime expiresAt;
  final WelfarePromptOutcome outcome;
  final DateTime? respondedAt;
  final String? unansweredEventId;

  bool get isPending => outcome == WelfarePromptOutcome.pending;

  int remainingSecondsAt(DateTime now) {
    final diff = expiresAt.difference(now.toUtc()).inSeconds;
    return diff < 0 ? 0 : diff;
  }

  ActiveWelfareCheckSession copyWith({
    WelfarePromptOutcome? outcome,
    DateTime? respondedAt,
    String? unansweredEventId,
  }) {
    return ActiveWelfareCheckSession(
      promptId: promptId,
      triggerEventId: triggerEventId,
      triggerEventType: triggerEventType,
      userId: userId,
      promptMessage: promptMessage,
      createdAt: createdAt,
      expiresAt: expiresAt,
      outcome: outcome ?? this.outcome,
      respondedAt: respondedAt ?? this.respondedAt,
      unansweredEventId: unansweredEventId ?? this.unansweredEventId,
    );
  }
}

/// Truthful summary of monitoring reliability & missing-data causes.
/// Missing readings or offline devices are NEVER interpreted as emergencies.
class MonitoringReliabilityStatus {
  const MonitoringReliabilityStatus({
    required this.isReliable,
    required this.isDeviceOffline,
    required this.isPermissionRevoked,
    required this.isSensorUnavailable,
    required this.isMonitoringPaused,
    required this.isStreamSuspendedOrStopped,
    required this.hasNoRecentReadings,
    required this.summaryLabel,
    required this.detailMessage,
  });

  final bool isReliable;
  final bool isDeviceOffline;
  final bool isPermissionRevoked;
  final bool isSensorUnavailable;
  final bool isMonitoringPaused;
  final bool isStreamSuspendedOrStopped;
  final bool hasNoRecentReadings;
  final String summaryLabel;
  final String detailMessage;
}

class SafetyEvaluationOutput {
  const SafetyEvaluationOutput({
    required this.newlyCreatedEvents,
    required this.activeWelfarePrompt,
    required this.reliabilityStatus,
  });

  final List<SafetyEventModel> newlyCreatedEvents;
  final ActiveWelfareCheckSession? activeWelfarePrompt;
  final MonitoringReliabilityStatus reliabilityStatus;
}

/// Core NightWatch safety intelligence engine coordinating event detection,
/// deduplication, welfare-check prompts, SOS, and monitoring reliability.
class SafetyMonitoringService {
  SafetyMonitoringService({
    required SafetyEventRepository eventRepository,
    required CheckInRepository checkInRepository,
    required DataSyncRepository dataSyncRepository,
    required CaregiverNotificationQueueService notificationQueueService,
    this.config = const SafetyMonitoringConfig(),
    Uuid? uuid,
  }) : _eventRepo = eventRepository,
       _checkInRepo = checkInRepository,
       _syncRepo = dataSyncRepository,
       _notificationQueue = notificationQueueService,
       _uuid = uuid ?? const Uuid();

  final SafetyEventRepository _eventRepo;
  final CheckInRepository _checkInRepo;
  final DataSyncRepository _syncRepo;
  final CaregiverNotificationQueueService _notificationQueue;
  final SafetyMonitoringConfig config;
  final Uuid _uuid;

  ActiveWelfareCheckSession? _activePrompt;
  ActiveWelfareCheckSession? get activePrompt => _activePrompt;

  /// Evaluates processed activity summaries, routine deviation candidates,
  /// recent raw sensor context (for multi-sample sudden + stillness pattern),
  /// check-ins, and sensor/device reliability.
  Future<SafetyEvaluationOutput> evaluateSafetyState({
    required String userId,
    required List<ActivitySummaryModel> summaries,
    required RoutineEvaluationResult routineEvaluation,
    required SensorRuntimeSnapshot sensorSnapshot,
    List<SensorReadingModel> recentReadings = const [],
    RoutineConfigModel? routineConfig,
    bool isMonitoringPaused = false,
    bool isDeviceOnline = true,
    bool isAppSuspended = false,
    String caregiverUserId = 'caregiver_001',
    String elderlyDisplayName = 'Arthur Miller',
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final created = <SafetyEventModel>[];
    final isSleepingHours =
        routineConfig != null && !routineConfig.isWithinAwakeHours(nowUtc.toLocal());
    final recentlyConfirmedOkay = _wasRecentlyConfirmedOkay(userId, nowUtc);

    // 1. Monitoring reliability checks (never treated as proof of an emergency)
    final reliability = _assessReliability(
      sensorSnapshot: sensorSnapshot,
      isMonitoringPaused: isMonitoringPaused,
      isDeviceOnline: isDeviceOnline,
      isAppSuspended: isAppSuspended,
      nowUtc: nowUtc,
    );

    if (!isDeviceOnline) {
      final offlineEvent = await _persistWithDeduplication(
        SafetyEventModel.create(
          userId: userId,
          eventType: SafetyEventType.deviceOffline,
          severity: SafetyEventSeverity.low,
          timestamp: nowUtc,
          description:
              'Device network connection is offline. Missing uploads do not indicate a safety emergency.',
          detectionSource: 'connectivity_monitor',
          dataSource: DataSource.userAction,
          requiresCaregiverAttention: false,
          deduplicationKey: '${userId}_DEVICE_OFFLINE',
        ),
        nowUtc: nowUtc,
      );
      if (offlineEvent != null) created.add(offlineEvent);
    }

    if (reliability.isPermissionRevoked ||
        reliability.isSensorUnavailable ||
        reliability.isStreamSuspendedOrStopped ||
        reliability.hasNoRecentReadings) {
      final unavailableEvent = await _persistWithDeduplication(
        SafetyEventModel.create(
          userId: userId,
          eventType: SafetyEventType.monitoringUnavailable,
          severity: SafetyEventSeverity.info,
          timestamp: nowUtc,
          description: reliability.detailMessage,
          detectionSource: 'monitoring_reliability_guard',
          dataSource: DataSource.userAction,
          requiresCaregiverAttention: false,
          deduplicationKey:
              '${userId}_MONITORING_UNAVAILABLE_${reliability.summaryLabel}',
        ),
        nowUtc: nowUtc,
      );
      if (unavailableEvent != null) created.add(unavailableEvent);
    }

    // Check active welfare prompt expiration first if one is pending
    final expiredEvent = await checkWelfarePromptTimeout(
      elderlyDisplayName: elderlyDisplayName,
      caregiverUserId: caregiverUserId,
      now: nowUtc,
    );
    if (expiredEvent != null) {
      created.add(expiredEvent);
    }

    // Do not run movement-based or routine safety detectors when monitoring is
    // paused, sensors are unavailable, or motion permission is revoked.
    if (!isMonitoringPaused &&
        !reliability.isSensorUnavailable &&
        !reliability.isPermissionRevoked) {
      // 2. Possible fall-like pattern (sudden accel + rotation + subsequent inactivity)
      final fallLikeCandidate = _detectPossibleFallLikePattern(
        userId: userId,
        summaries: summaries,
        recentReadings: recentReadings,
        gyroAvailable: sensorSnapshot.gyroscopeAvailable,
        nowUtc: nowUtc,
      );
      if (fallLikeCandidate != null) {
        final saved = await _persistWithDeduplication(
          fallLikeCandidate,
          nowUtc: nowUtc,
        );
        if (saved != null) {
          created.add(saved);
          _openWelfarePromptIfNoneActive(saved, nowUtc);
        }
      }

      // 3. Routine deviation candidates -> Safety events (with deduplication).
      // Guard: Never bother users with routine/check-in prompts while sleeping
      // or shortly after they already confirmed they are okay (busy/bathing).
      if (!isSleepingHours && !recentlyConfirmedOkay) {
        for (final candidate in routineEvaluation.candidates) {
          final (type, severity, source) = switch (candidate.deviationType) {
            RoutineDeviationType.prolongedDaytimeInactivity => (
              SafetyEventType.unusualInactivity,
              SafetyEventSeverity.medium,
              'routine_inactivity_detector',
            ),
            RoutineDeviationType.missedCheckInWindow => (
              SafetyEventType.missedCheckIn,
              SafetyEventSeverity.medium,
              'check_in_schedule_monitor',
            ),
            RoutineDeviationType.unusualNighttimeActivity ||
            RoutineDeviationType.suddenMovementCluster => (
              SafetyEventType.routineDeviation,
              SafetyEventSeverity.medium,
              'routine_deviation_monitor',
            ),
          };

          final saved = await _persistWithDeduplication(
            SafetyEventModel.create(
              userId: userId,
              eventType: type,
              severity: severity,
              timestamp: nowUtc,
              description: '${candidate.title}: ${candidate.description}',
              detectionSource: source,
              dataSource: candidate.dataSource,
              deduplicationKey: '${userId}_${type.id}',
            ),
            nowUtc: nowUtc,
          );
          if (saved != null) {
            created.add(saved);
            _openWelfarePromptIfNoneActive(saved, nowUtc);
          }
        }
      }
    }

    return SafetyEvaluationOutput(
      newlyCreatedEvents: created,
      activeWelfarePrompt: _activePrompt,
      reliabilityStatus: reliability,
    );
  }

  /// Real-time batch analyzer invoked right after a sensor flush (such as abrupt
  /// shaking or rotational jolts). Immediately launches Elderly Voice Assistant
  /// welfare mode without sending a passive popup notification to the elderly user.
  Future<SafetyEvaluationOutput> evaluateRealtimeSensorBatch({
    required String userId,
    required List<SensorReadingModel> batch,
    required SensorRuntimeSnapshot sensorSnapshot,
    bool isMonitoringPaused = false,
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final reliability = _assessReliability(
      sensorSnapshot: sensorSnapshot,
      isMonitoringPaused: isMonitoringPaused,
      isDeviceOnline: true,
      isAppSuspended: false,
      nowUtc: nowUtc,
    );

    if (isMonitoringPaused || batch.isEmpty) {
      return SafetyEvaluationOutput(
        newlyCreatedEvents: const [],
        activeWelfarePrompt: _activePrompt,
        reliabilityStatus: reliability,
      );
    }

    final accel = batch
        .where((r) => r.sensorType == SensorType.accelerometer)
        .toList(growable: false);
    final gyro = batch
        .where((r) => r.sensorType == SensorType.gyroscope)
        .toList(growable: false);

    final abruptAccelCount = accel
        .where(
          (r) => (_mag(r.x, r.y, r.z) - 9.80665).abs() >=
              config.abruptShakeAccelDeltaThreshold,
        )
        .length;
    final abruptGyroCount = gyro
        .where((r) => _mag(r.x, r.y, r.z) >= config.abruptShakeGyroThreshold)
        .length;

    final isAbruptShakeOrUnusual =
        abruptAccelCount >= config.abruptShakeMinSamples ||
        (abruptAccelCount >= 1 && abruptGyroCount >= 1) ||
        abruptGyroCount >= 3;

    if (!isAbruptShakeOrUnusual) {
      return SafetyEvaluationOutput(
        newlyCreatedEvents: const [],
        activeWelfarePrompt: _activePrompt,
        reliabilityStatus: reliability,
      );
    }

    final source = batch.any((r) => !r.isSimulated)
        ? DataSource.realSensor
        : DataSource.simulated;

    final candidate = SafetyEventModel.create(
      userId: userId,
      eventType: SafetyEventType.possibleFallLikeEvent,
      severity: SafetyEventSeverity.high,
      timestamp: nowUtc,
      description:
          'Abrupt phone shaking or unusual motion burst detected ($abruptAccelCount accel peaks, $abruptGyroCount rotation peaks). Voice assistant welfare check launched.',
      detectionSource: 'realtime_shake_detector',
      dataSource: source,
      requiresCaregiverAttention: false,
      deduplicationKey: '${userId}_ABRUPT_SHAKE_${nowUtc.millisecondsSinceEpoch ~/ 30000}',
    );

    final created = <SafetyEventModel>[];
    final saved = await _persistWithDeduplication(candidate, nowUtc: nowUtc);
    if (saved != null) {
      created.add(saved);
      _openWelfarePromptIfNoneActive(saved, nowUtc);
    }

    return SafetyEvaluationOutput(
      newlyCreatedEvents: created,
      activeWelfarePrompt: _activePrompt,
      reliabilityStatus: reliability,
    );
  }

  /// Opens an interactive welfare prompt manually or for a newly detected event.
  ActiveWelfareCheckSession openWelfarePrompt({
    required String userId,
    required String triggerEventId,
    required SafetyEventType triggerEventType,
    DateTime? now,
  }) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    _activePrompt = ActiveWelfareCheckSession(
      promptId: _uuid.v4(),
      triggerEventId: triggerEventId,
      triggerEventType: triggerEventType,
      userId: userId,
      promptMessage: 'Just checking in! Are you okay?',
      createdAt: nowUtc,
      expiresAt: nowUtc.add(config.welfareResponseTimeout),
    );
    return _activePrompt!;
  }

  /// Elderly user confirmed "I'm Okay": record check-in, acknowledge/resolve event,
  /// and prevent unnecessary escalation.
  Future<void> respondOkay({
    required String userId,
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    await _checkInRepo.saveCheckIn(
      CheckInModel.create(
        userId: userId,
        timestamp: nowUtc,
        status: 'okay',
        promptType: 'welfare_check',
        responseNote: 'Confirmed okay on welfare check prompt',
        dataSource: DataSource.userAction,
      ),
    );

    final prompt = _activePrompt;
    if (prompt != null) {
      final existing = _eventRepo.getById(prompt.triggerEventId);
      if (existing != null) {
        await _eventRepo.saveEvent(
          existing.copyWith(
            acknowledged: true,
            resolved: true,
            requiresCaregiverAttention: false,
            welfareCheckResponse: 'okay',
            welfareCheckRespondedAt: nowUtc,
            acknowledgedAt: nowUtc,
            resolvedAt: nowUtc,
          ),
        );
      }
      _activePrompt = prompt.copyWith(
        outcome: WelfarePromptOutcome.respondedOkay,
        respondedAt: nowUtc,
      );
    }
  }

  /// Elderly user selected "I Need Help": creates high-priority EMERGENCY_SOS,
  /// queues caregiver notification locally, and preserves emergency contact flow.
  Future<SafetyEventModel> respondNeedsHelp({
    required String userId,
    required String elderlyDisplayName,
    String caregiverUserId = 'caregiver_001',
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    await _checkInRepo.saveCheckIn(
      CheckInModel.create(
        userId: userId,
        timestamp: nowUtc,
        status: 'needs_assistance',
        promptType: 'welfare_check',
        responseNote: 'User tapped I Need Help on welfare check prompt',
        dataSource: DataSource.userAction,
      ),
    );

    final prompt = _activePrompt;
    if (prompt != null) {
      final trigger = _eventRepo.getById(prompt.triggerEventId);
      if (trigger != null) {
        await _eventRepo.saveEvent(
          trigger.copyWith(
            acknowledged: true,
            requiresCaregiverAttention: true,
            welfareCheckResponse: 'needs_help',
            welfareCheckRespondedAt: nowUtc,
            acknowledgedAt: nowUtc,
          ),
        );
      }
      _activePrompt = prompt.copyWith(
        outcome: WelfarePromptOutcome.needsHelp,
        respondedAt: nowUtc,
      );
    }

    return triggerEmergencySos(
      userId: userId,
      elderlyDisplayName: elderlyDisplayName,
      caregiverUserId: caregiverUserId,
      detectionSource: 'welfare_check_help_requested',
      relatedEventId: prompt?.triggerEventId,
      description:
          '$elderlyDisplayName requested help from the NightWatch welfare-check prompt.',
      now: nowUtc,
    );
  }

  /// Elderly user tapped "Call My Family": records action & timestamp cleanly.
  Future<void> respondCallFamily({
    required String userId,
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    await _checkInRepo.saveCheckIn(
      CheckInModel.create(
        userId: userId,
        timestamp: nowUtc,
        status: 'contacted_family',
        promptType: 'welfare_check',
        responseNote: 'Initiated family call from welfare check prompt',
        dataSource: DataSource.userAction,
      ),
    );

    final prompt = _activePrompt;
    if (prompt != null) {
      final trigger = _eventRepo.getById(prompt.triggerEventId);
      if (trigger != null) {
        await _eventRepo.saveEvent(
          trigger.copyWith(
            acknowledged: true,
            welfareCheckResponse: 'calling_family',
            welfareCheckRespondedAt: nowUtc,
            acknowledgedAt: nowUtc,
          ),
        );
      }
      _activePrompt = prompt.copyWith(
        outcome: WelfarePromptOutcome.callingFamily,
        respondedAt: nowUtc,
      );
    }
  }

  /// Evaluates whether the active welfare prompt timed out without response.
  /// If expired, generates `UNANSWERED_WELFARE_PROMPT` and queues local caregiver alert.
  Future<SafetyEventModel?> checkWelfarePromptTimeout({
    required String elderlyDisplayName,
    String caregiverUserId = 'caregiver_001',
    DateTime? now,
  }) async {
    final prompt = _activePrompt;
    if (prompt == null || !prompt.isPending) return null;
    final nowUtc = (now ?? DateTime.now()).toUtc();
    if (nowUtc.isBefore(prompt.expiresAt)) return null;

    final candidate = SafetyEventModel.create(
      userId: prompt.userId,
      eventType: SafetyEventType.unansweredWelfarePrompt,
      severity: SafetyEventSeverity.high,
      timestamp: nowUtc,
      description:
          'Welfare check prompt ("${prompt.promptMessage}") remained unanswered after ${config.welfareResponseTimeout.inSeconds} seconds.',
      detectionSource: 'welfare_check_timeout',
      dataSource: DataSource.userAction,
      requiresCaregiverAttention: true,
      relatedEventId: prompt.triggerEventId,
      deduplicationKey:
          '${prompt.userId}_UNANSWERED_${prompt.triggerEventId}',
    );

    final saved = await _persistWithDeduplication(candidate, nowUtc: nowUtc);
    _activePrompt = prompt.copyWith(
      outcome: WelfarePromptOutcome.unansweredExpired,
      unansweredEventId: saved?.eventId,
    );

    if (saved != null) {
      await _notificationQueue.queueAlert(
        event: saved,
        caregiverUserId: caregiverUserId,
        elderlyDisplayName: elderlyDisplayName,
        titleOverride: 'Unanswered Check-in — $elderlyDisplayName',
      );
    }
    return saved;
  }

  /// Manual or welfare-triggered Emergency SOS creation, persistence & notification queue.
  Future<SafetyEventModel> triggerEmergencySos({
    required String userId,
    required String elderlyDisplayName,
    String caregiverUserId = 'caregiver_001',
    String detectionSource = 'manual_sos',
    String? relatedEventId,
    String? description,
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final event = SafetyEventModel.create(
      userId: userId,
      eventType: SafetyEventType.emergencySos,
      severity: SafetyEventSeverity.critical,
      timestamp: nowUtc,
      description:
          description ??
          '$elderlyDisplayName activated Emergency SOS and requested immediate family assistance.',
      detectionSource: detectionSource,
      dataSource: DataSource.userAction,
      requiresCaregiverAttention: true,
      relatedEventId: relatedEventId,
      deduplicationKey: '${userId}_SOS_${nowUtc.millisecondsSinceEpoch ~/ 5000}',
    );

    await _eventRepo.saveEvent(event);
    await _syncRepo.enqueueRecords(
      recordType: SyncRecordType.safetyEvent,
      recordIds: [event.eventId],
    );
    await _notificationQueue.queueAlert(
      event: event,
      caregiverUserId: caregiverUserId,
      elderlyDisplayName: elderlyDisplayName,
      titleOverride: 'Emergency SOS — $elderlyDisplayName',
    );
    return event;
  }

  void clearCompletedPrompt() {
    if (_activePrompt != null && !_activePrompt!.isPending) {
      _activePrompt = null;
    }
  }

  /// Rule-based possible fall-like motion detection using sudden acceleration,
  /// rotation, pre/post patterns, and subsequent stillness. Never diagnoses a
  /// confirmed fall and accounts for phone-on-table / out-of-reach limits.
  SafetyEventModel? _detectPossibleFallLikePattern({
    required String userId,
    required List<ActivitySummaryModel> summaries,
    required List<SensorReadingModel> recentReadings,
    required bool gyroAvailable,
    required DateTime nowUtc,
  }) {
    final sortedSummaries = List<ActivitySummaryModel>.from(summaries)
      ..sort((a, b) => a.windowStart.compareTo(b.windowStart));

    // Case A: Sudden movement summary followed by subsequent stationary/low window
    for (var i = 0; i < sortedSummaries.length - 1; i++) {
      final current = sortedSummaries[i];
      final next = sortedSummaries[i + 1];
      if (current.activityLevel == ActivityLevel.suddenMovement &&
          (next.activityLevel == ActivityLevel.stationary ||
              next.movementScore <= config.postEventStationaryScoreMax)) {
        return SafetyEventModel.create(
          userId: userId,
          eventType: SafetyEventType.possibleFallLikeEvent,
          severity: SafetyEventSeverity.high,
          timestamp: nowUtc,
          description:
              'Possible fall-like motion pattern detected: sudden phone movement followed by stillness. Note: A smartphone may be stationary on a table or out of reach; this is not a confirmed fall.',
          detectionSource: 'fall_like_rule_engine',
          dataSource: current.dataSource,
          deduplicationKey:
              '${userId}_POSSIBLE_FALL_${current.summaryId}',
        );
      }
    }

    // Case B: Multi-sample sudden accel + gyro rotation in recent readings followed by stillness
    if (recentReadings.length < 4) return null;
    final sortedReadings = List<SensorReadingModel>.from(recentReadings)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final accel = sortedReadings
        .where((r) => r.sensorType == SensorType.accelerometer)
        .toList();
    final gyro = sortedReadings
        .where((r) => r.sensorType == SensorType.gyroscope)
        .toList();

    if (accel.length < 4) return null;

    var elevatedAccelIndices = <int>[];
    for (var i = 0; i < accel.length; i++) {
      final mag = _mag(accel[i].x, accel[i].y, accel[i].z);
      final delta = (mag - 9.80665).abs();
      if (delta >= config.fallAccelDeltaThreshold) {
        elevatedAccelIndices.add(i);
      }
    }

    if (elevatedAccelIndices.length < config.minSuddenSamplesForFallLike) {
      return null;
    }

    // Check rotational evidence if gyroscope is available
    var rotationConfirmed = !gyroAvailable;
    if (gyroAvailable && gyro.isNotEmpty) {
      final highGyroCount = gyro
          .where((g) => _mag(g.x, g.y, g.z) >= config.fallGyroThreshold)
          .length;
      rotationConfirmed = highGyroCount >= 1;
    } else if (!gyroAvailable) {
      // Without gyroscope, require stronger multi-sample acceleration evidence
      rotationConfirmed =
          elevatedAccelIndices.length >= config.minSuddenSamplesForFallLike + 1;
    }

    if (!rotationConfirmed) return null;

    // Verify subsequent stillness after the last elevated sample
    final lastSpikeIndex = elevatedAccelIndices.last;
    final tail = accel.sublist(lastSpikeIndex + 1);
    if (tail.length < 2) return null;

    final allTailStill = tail.every(
      (r) => (_mag(r.x, r.y, r.z) - 9.80665).abs() < 0.8,
    );
    if (!allTailStill) return null;

    final source = sortedReadings.any((r) => !r.isSimulated)
        ? DataSource.realSensor
        : DataSource.simulated;

    return SafetyEventModel.create(
      userId: userId,
      eventType: SafetyEventType.possibleFallLikeEvent,
      severity: SafetyEventSeverity.high,
      timestamp: nowUtc,
      description:
          'Possible fall-like motion pattern detected (${elevatedAccelIndices.length} sudden acceleration samples with rotation followed by stillness). A phone may also be sitting on a table or out of reach; this is not a confirmed fall.',
      detectionSource: 'fall_like_rule_engine',
      dataSource: source,
      deduplicationKey: '${userId}_POSSIBLE_FALL_RECENT',
    );
  }

  MonitoringReliabilityStatus _assessReliability({
    required SensorRuntimeSnapshot sensorSnapshot,
    required bool isMonitoringPaused,
    required bool isDeviceOnline,
    required bool isAppSuspended,
    required DateTime nowUtc,
  }) {
    final permissionRevoked =
        sensorSnapshot.activityPermission == SensorPermissionState.denied ||
        sensorSnapshot.activityPermission ==
            SensorPermissionState.permanentlyDenied ||
        sensorSnapshot.collectionStatus ==
            SensorCollectionStatus.permissionDenied;

    final sensorUnavailable =
        !sensorSnapshot.anySensorAvailable ||
        sensorSnapshot.collectionStatus == SensorCollectionStatus.unavailable;

    final streamStopped =
        !isMonitoringPaused &&
        (isAppSuspended ||
            sensorSnapshot.collectionStatus ==
                SensorCollectionStatus.terminated ||
            sensorSnapshot.collectionStatus == SensorCollectionStatus.error);

    final lastUpdate = sensorSnapshot.lastSensorUpdateAt;
    final noRecentReadings =
        lastUpdate != null &&
        nowUtc.difference(lastUpdate.toUtc()) > config.staleSensorThreshold;

    if (isMonitoringPaused) {
      return MonitoringReliabilityStatus(
        isReliable: false,
        isDeviceOffline: !isDeviceOnline,
        isPermissionRevoked: permissionRevoked,
        isSensorUnavailable: sensorUnavailable,
        isMonitoringPaused: true,
        isStreamSuspendedOrStopped: streamStopped,
        hasNoRecentReadings: noRecentReadings,
        summaryLabel: 'Paused',
        detailMessage:
            'Monitoring is paused by the user. Absence of readings is expected.',
      );
    }

    if (permissionRevoked) {
      return MonitoringReliabilityStatus(
        isReliable: false,
        isDeviceOffline: !isDeviceOnline,
        isPermissionRevoked: true,
        isSensorUnavailable: sensorUnavailable,
        isMonitoringPaused: false,
        isStreamSuspendedOrStopped: streamStopped,
        hasNoRecentReadings: noRecentReadings,
        summaryLabel: 'Permission Revoked',
        detailMessage:
            'Motion permission was denied or revoked. Missing sensor data is not an emergency.',
      );
    }

    if (sensorUnavailable) {
      return MonitoringReliabilityStatus(
        isReliable: false,
        isDeviceOffline: !isDeviceOnline,
        isPermissionRevoked: false,
        isSensorUnavailable: true,
        isMonitoringPaused: false,
        isStreamSuspendedOrStopped: streamStopped,
        hasNoRecentReadings: noRecentReadings,
        summaryLabel: 'Sensor Unavailable',
        detailMessage:
            'Required smartphone motion sensors are unavailable. Monitoring cannot collect movement cues.',
      );
    }

    if (streamStopped) {
      return MonitoringReliabilityStatus(
        isReliable: false,
        isDeviceOffline: !isDeviceOnline,
        isPermissionRevoked: false,
        isSensorUnavailable: false,
        isMonitoringPaused: false,
        isStreamSuspendedOrStopped: true,
        hasNoRecentReadings: noRecentReadings,
        summaryLabel: 'Monitoring Suspended',
        detailMessage:
            'Sensor stream stopped or app was suspended by Android battery/background limits. This does not indicate an emergency.',
      );
    }

    if (noRecentReadings) {
      return MonitoringReliabilityStatus(
        isReliable: false,
        isDeviceOffline: !isDeviceOnline,
        isPermissionRevoked: false,
        isSensorUnavailable: false,
        isMonitoringPaused: false,
        isStreamSuspendedOrStopped: false,
        hasNoRecentReadings: true,
        summaryLabel: 'No Recent Readings',
        detailMessage:
            'No recent sensor readings received within threshold; phone may be idle in Doze mode rather than experiencing an emergency.',
      );
    }

    if (!isDeviceOnline) {
      return const MonitoringReliabilityStatus(
        isReliable: false,
        isDeviceOffline: true,
        isPermissionRevoked: false,
        isSensorUnavailable: false,
        isMonitoringPaused: false,
        isStreamSuspendedOrStopped: false,
        hasNoRecentReadings: false,
        summaryLabel: 'Device Offline',
        detailMessage:
            'Device is offline. Local safety monitoring continues without implying an emergency.',
      );
    }

    return const MonitoringReliabilityStatus(
      isReliable: true,
      isDeviceOffline: false,
      isPermissionRevoked: false,
      isSensorUnavailable: false,
      isMonitoringPaused: false,
      isStreamSuspendedOrStopped: false,
      hasNoRecentReadings: false,
      summaryLabel: 'Reliable',
      detailMessage: 'Sensors and local monitoring safeguards are healthy.',
    );
  }

  Future<SafetyEventModel?> _persistWithDeduplication(
    SafetyEventModel candidate, {
    required DateTime nowUtc,
  }) async {
    final existing = _eventRepo.getEvents(userId: candidate.userId, limit: 100);
    final isDuplicate = existing.any((e) {
      final sameKey =
          candidate.deduplicationKey != null &&
          e.deduplicationKey == candidate.deduplicationKey;
      final sameType = e.eventType == candidate.eventType;
      if (!sameKey && !sameType) return false;

      if (!e.resolved) return true;
      final age = nowUtc.difference(e.timestamp.toUtc());
      return age < config.deduplicationCooldown;
    });

    if (isDuplicate) return null;

    await _eventRepo.saveEvent(candidate);
    await _syncRepo.enqueueRecords(
      recordType: SyncRecordType.safetyEvent,
      recordIds: [candidate.eventId],
    );
    return candidate;
  }

  void _openWelfarePromptIfNoneActive(
    SafetyEventModel triggerEvent,
    DateTime nowUtc,
  ) {
    if (_activePrompt != null && _activePrompt!.isPending) return;
    openWelfarePrompt(
      userId: triggerEvent.userId,
      triggerEventId: triggerEvent.eventId,
      triggerEventType: triggerEvent.eventType,
      now: nowUtc,
    );
  }

  bool _wasRecentlyConfirmedOkay(String userId, DateTime nowUtc) {
    final active = _activePrompt;
    if (active != null &&
        active.userId == userId &&
        active.outcome == WelfarePromptOutcome.respondedOkay &&
        active.respondedAt != null &&
        nowUtc.difference(active.respondedAt!) <
            config.promptCooldownAfterOkay) {
      return true;
    }

    final checkIns = _checkInRepo.getCheckIns(userId: userId, limit: 10);
    for (final c in checkIns) {
      if (c.status == 'okay') {
        final age = nowUtc.difference(c.timestamp.toUtc());
        if (age >= Duration.zero && age < config.promptCooldownAfterOkay) {
          return true;
        }
      }
    }
    return false;
  }

  double _mag(double x, double y, double z) => math.sqrt(x * x + y * y + z * z);
}
