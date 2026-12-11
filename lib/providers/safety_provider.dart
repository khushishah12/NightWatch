import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/safety_monitoring_service.dart';

final localAlertDisplayGatewayProvider = Provider<LocalAlertDisplayGateway>((
  ref,
) {
  return AndroidLocalAlertDisplayGateway();
});

final caregiverNotificationQueueServiceProvider =
    Provider<CaregiverNotificationQueueService>((ref) {
      return CaregiverNotificationQueueService(
        notificationRepository: ref.watch(notificationRepositoryProvider),
        displayGateway: ref.watch(localAlertDisplayGatewayProvider),
      );
    });

final safetyMonitoringServiceProvider = Provider<SafetyMonitoringService>((
  ref,
) {
  return SafetyMonitoringService(
    eventRepository: ref.watch(safetyEventRepositoryProvider),
    checkInRepository: ref.watch(checkInRepositoryProvider),
    dataSyncRepository: ref.watch(dataSyncRepositoryProvider),
    notificationQueueService: ref.watch(
      caregiverNotificationQueueServiceProvider,
    ),
  );
});

class SafetyEngineState {
  const SafetyEngineState({
    this.events = const [],
    this.queuedNotifications = const [],
    this.activeWelfarePrompt,
    required this.reliabilityStatus,
  });

  final List<SafetyEventModel> events;
  final List<NotificationModel> queuedNotifications;
  final ActiveWelfareCheckSession? activeWelfarePrompt;
  final MonitoringReliabilityStatus reliabilityStatus;

  int get caregiverAttentionCount =>
      events.where((e) => e.requiresCaregiverAttention && !e.resolved).length;
}

class SafetyEngineNotifier extends Notifier<SafetyEngineState> {
  bool _isEvaluating = false;
  StreamSubscription<List<SensorReadingModel>>? _batchSub;

  @override
  SafetyEngineState build() {
    _batchSub?.cancel();
    _batchSub = ref
        .read(realtimeSensorBatchStreamProvider)
        .stream
        .listen((batch) {
          unawaited(evaluateRealtimeBatch(batch));
        });
    ref.onDispose(() {
      _batchSub?.cancel();
      _batchSub = null;
    });

    ref.listen(
      sensorControllerProvider.select((s) => s.totalAggregatedWindows),
      (prev, next) => unawaited(evaluateNow()),
    );
    ref.listen(
      sensorControllerProvider.select((s) => s.collectionStatus),
      (prev, next) => unawaited(evaluateNow()),
    );
    ref.listen(
      appSettingsProvider.select((s) => s.monitoringPaused),
      (prev, next) => unawaited(evaluateNow()),
    );

    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final service = ref.read(safetyMonitoringServiceProvider);
    final events = ref
        .read(safetyEventRepositoryProvider)
        .getEvents(userId: userId, limit: 100);
    final notifications = ref
        .read(notificationRepositoryProvider)
        .getNotifications(limit: 100);

    return SafetyEngineState(
      events: events,
      queuedNotifications: notifications,
      activeWelfarePrompt: service.activePrompt,
      reliabilityStatus: const MonitoringReliabilityStatus(
        isReliable: true,
        isDeviceOffline: false,
        isPermissionRevoked: false,
        isSensorUnavailable: false,
        isMonitoringPaused: false,
        isStreamSuspendedOrStopped: false,
        hasNoRecentReadings: false,
        summaryLabel: 'Checking',
        detailMessage: 'Monitoring readiness initialized.',
      ),
    );
  }

  Future<SafetyEvaluationOutput?> evaluateNow({
    bool isDeviceOnline = true,
    bool isAppSuspended = false,
    DateTime? now,
  }) async {
    if (!ref.mounted || _isEvaluating) return null;
    if (ref.read(selectedRoleProvider) != UserRole.elderly) {
      _refreshListsFromStorage();
      return null;
    }

    _isEvaluating = true;
    try {
      final service = ref.read(safetyMonitoringServiceProvider);
      final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
      final elderlyName = ref.read(elderlyUiProvider).profileName;
      final routineEval = ref.read(elderlyRoutineEvaluationProvider);
      final routineConfig = ref.read(routineConfigProvider);
      final sensorSnap = ref.read(sensorControllerProvider);
      final paused = ref.read(appSettingsProvider).monitoringPaused;

      final summaries = ref
          .read(activitySummaryRepositoryProvider)
          .getSummaries(userId: userId, limit: 30);
      final recentReadings = ref
          .read(sensorReadingRepositoryProvider)
          .getRecentReadings(userId: userId, limit: 50);

      final output = await service.evaluateSafetyState(
        userId: userId,
        summaries: summaries,
        routineEvaluation: routineEval,
        sensorSnapshot: sensorSnap,
        recentReadings: recentReadings,
        routineConfig: routineConfig,
        isMonitoringPaused: paused,
        isDeviceOnline: isDeviceOnline,
        isAppSuspended: isAppSuspended,
        elderlyDisplayName: elderlyName,
        now: now,
      );

      if (!ref.mounted) return output;
      _refreshListsFromStorage(reliability: output.reliabilityStatus);
      return output;
    } finally {
      _isEvaluating = false;
    }
  }

  /// Evaluates each real-time sensor batch immediately for abrupt shaking or
  /// unusual movement spikes so Voice Assistant opens right away on Elderly.
  Future<SafetyEvaluationOutput?> evaluateRealtimeBatch(
    List<SensorReadingModel> batch, {
    DateTime? now,
  }) async {
    if (!ref.mounted || batch.isEmpty) return null;
    if (ref.read(selectedRoleProvider) != UserRole.elderly) return null;

    final paused = ref.read(appSettingsProvider).monitoringPaused;
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final sensorSnap = ref.read(sensorControllerProvider);
    final service = ref.read(safetyMonitoringServiceProvider);

    final output = await service.evaluateRealtimeSensorBatch(
      userId: userId,
      batch: batch,
      sensorSnapshot: sensorSnap,
      isMonitoringPaused: paused,
      now: now,
    );
    if (!ref.mounted) return output;
    if (output.newlyCreatedEvents.isNotEmpty ||
        output.activeWelfarePrompt?.promptId !=
            state.activeWelfarePrompt?.promptId) {
      _refreshListsFromStorage(reliability: output.reliabilityStatus);
    }
    return output;
  }

  /// Opens a welfare check prompt for a real or manually triggered safety event.
  Future<ActiveWelfareCheckSession> openWelfarePromptForEvent({
    SafetyEventType triggerType = SafetyEventType.routineDeviation,
    String? customDescription,
    DateTime? now,
  }) async {
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final eventRepo = ref.read(safetyEventRepositoryProvider);
    final trigger = SafetyEventModel.create(
      userId: userId,
      eventType: triggerType,
      severity: SafetyEventSeverity.medium,
      timestamp: now,
      description:
          customDescription ??
          'NightWatch noticed a change in recent activity and opened a welfare check.',
      detectionSource: 'welfare_prompt_trigger',
      dataSource: DataSource.userAction,
    );
    await eventRepo.saveEvent(trigger);

    final session = ref
        .read(safetyMonitoringServiceProvider)
        .openWelfarePrompt(
          userId: userId,
          triggerEventId: trigger.eventId,
          triggerEventType: triggerType,
          now: now,
        );
    if (ref.mounted) {
      _refreshListsFromStorage();
    }
    return session;
  }

  Future<void> respondOkay({DateTime? now}) async {
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    await ref
        .read(safetyMonitoringServiceProvider)
        .respondOkay(userId: userId, now: now);
    if (!ref.mounted) return;
    ref.read(elderlyUiProvider.notifier).recordCheckIn(responseLabel: 'I\'m Okay');
    ref.read(activityRefreshTickProvider.notifier).bump();
    _refreshListsFromStorage();
  }

  Future<SafetyEventModel> respondNeedsHelp({DateTime? now}) async {
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final elderlyName = ref.read(elderlyUiProvider).profileName;
    final sosEvent = await ref
        .read(safetyMonitoringServiceProvider)
        .respondNeedsHelp(
          userId: userId,
          elderlyDisplayName: elderlyName,
          now: now,
        );
    if (ref.mounted) {
      ref
          .read(elderlyUiProvider.notifier)
          .recordCheckIn(responseLabel: 'Need Assistance');
      ref.read(activityRefreshTickProvider.notifier).bump();
      _refreshListsFromStorage();
    }
    return sosEvent;
  }

  Future<void> respondCallFamily({DateTime? now}) async {
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    await ref
        .read(safetyMonitoringServiceProvider)
        .respondCallFamily(userId: userId, now: now);
    if (!ref.mounted) return;
    ref
        .read(elderlyUiProvider.notifier)
        .recordCheckIn(responseLabel: 'Contacted Family');
    ref.read(activityRefreshTickProvider.notifier).bump();
    _refreshListsFromStorage();
  }

  Future<SafetyEventModel?> checkWelfareTimeout({DateTime? now}) async {
    final elderlyName = ref.read(elderlyUiProvider).profileName;
    final expired = await ref
        .read(safetyMonitoringServiceProvider)
        .checkWelfarePromptTimeout(
          elderlyDisplayName: elderlyName,
          now: now,
        );
    if (ref.mounted && expired != null) {
      _refreshListsFromStorage();
    }
    return expired;
  }

  Future<SafetyEventModel> triggerEmergencySos({DateTime? now}) async {
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final elderlyName = ref.read(elderlyUiProvider).profileName;
    final event = await ref
        .read(safetyMonitoringServiceProvider)
        .triggerEmergencySos(
          userId: userId,
          elderlyDisplayName: elderlyName,
          now: now,
        );
    if (ref.mounted) {
      _refreshListsFromStorage();
    }
    return event;
  }

  Future<void> acknowledgeEvent(String eventId) async {
    await ref.read(safetyEventRepositoryProvider).acknowledgeEvent(eventId);
    if (ref.mounted) _refreshListsFromStorage();
  }

  Future<void> resolveEvent(String eventId) async {
    await ref.read(safetyEventRepositoryProvider).resolveEvent(eventId);
    if (ref.mounted) _refreshListsFromStorage();
  }

  void reload() {
    if (ref.mounted) _refreshListsFromStorage();
  }

  void clearCompletedPrompt() {
    ref.read(safetyMonitoringServiceProvider).clearCompletedPrompt();
    if (ref.mounted) _refreshListsFromStorage();
  }

  void _refreshListsFromStorage({MonitoringReliabilityStatus? reliability}) {
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final service = ref.read(safetyMonitoringServiceProvider);
    final events = ref
        .read(safetyEventRepositoryProvider)
        .getEvents(userId: userId, limit: 100);
    final notifications = ref
        .read(notificationRepositoryProvider)
        .getNotifications(limit: 100);

    state = SafetyEngineState(
      events: events,
      queuedNotifications: notifications,
      activeWelfarePrompt: service.activePrompt,
      reliabilityStatus: reliability ?? state.reliabilityStatus,
    );
  }
}

final safetyEngineProvider =
    NotifierProvider<SafetyEngineNotifier, SafetyEngineState>(
      SafetyEngineNotifier.new,
    );

/// Converts a persisted [SafetyEventModel] into the UI [SafetyAlertItem]
/// used by Incident History / Alerts and Incident Details screens.
SafetyAlertItem safetyEventToAlertItem(
  SafetyEventModel event, {
  String lovedOneName = 'Arthur Miller',
}) {
  final category = event.resolved
      ? AlertCategory.resolved
      : switch (event.severity) {
          SafetyEventSeverity.critical ||
          SafetyEventSeverity.high =>
            AlertCategory.urgent,
          SafetyEventSeverity.medium ||
          SafetyEventSeverity.low ||
          SafetyEventSeverity.info =>
            AlertCategory.attention,
        };
  final badgeLabel = event.resolved
      ? 'Resolved'
      : switch (event.severity) {
          SafetyEventSeverity.critical => 'Urgent',
          SafetyEventSeverity.high => 'High Priority',
          SafetyEventSeverity.medium => 'Attention',
          SafetyEventSeverity.low => 'Notice',
          SafetyEventSeverity.info => 'Info',
        };

  final localTimestamp = event.timestamp.toLocal();
  final timeLabel = DateTimeUtils.formatTime12Hour(localTimestamp);
  final timeline = <IncidentTimelineEntry>[
    IncidentTimelineEntry(
      time: timeLabel,
      description:
          '${event.eventType.displayLabel} recorded (${event.detectionSource})',
      isHighlight: true,
    ),
    if (event.welfareCheckResponse != null &&
        event.welfareCheckRespondedAt != null)
      IncidentTimelineEntry(
        time: DateTimeUtils.formatTime12Hour(
          event.welfareCheckRespondedAt!.toLocal(),
        ),
        description: 'Elderly response: ${event.welfareCheckResponse}',
      ),
    if (event.acknowledgedAt != null)
      IncidentTimelineEntry(
        time: DateTimeUtils.formatTime12Hour(event.acknowledgedAt!.toLocal()),
        description: 'Alert acknowledged by family caregiver.',
      ),
    if (event.resolvedAt != null)
      IncidentTimelineEntry(
        time: DateTimeUtils.formatTime12Hour(event.resolvedAt!.toLocal()),
        description: 'Incident marked resolved.',
      ),
  ];

  return SafetyAlertItem(
    id: event.eventId,
    lovedOneId: event.userId,
    lovedOneName: lovedOneName,
    title: event.eventType.displayLabel,
    summary: event.description,
    timestampLabel: '$timeLabel (${event.dataSource.id})',
    category: category,
    badgeLabel: badgeLabel,
    acknowledged: event.acknowledged,
    resolved: event.resolved,
    timeline: timeline,
  );
}

/// Unified incident/alert feed combining persisted [SafetyEventModel] records
/// (shown first) with demo UI alerts when not already represented.
final allSafetyAlertsProvider = Provider<List<SafetyAlertItem>>((ref) {
  final safetyState = ref.watch(safetyEngineProvider);
  final caregiverState = ref.watch(caregiverUiProvider);
  final elderlyName = ref.watch(elderlyUiProvider).profileName;

  final realItems = safetyState.events
      .map(
        (event) =>
            safetyEventToAlertItem(event, lovedOneName: elderlyName),
      )
      .toList();
  final realIds = realItems.map((e) => e.id).toSet();
  final demoRemainder = caregiverState.alerts
      .where((item) => !realIds.contains(item.id))
      .toList();

  return [...realItems, ...demoRemainder];
});
