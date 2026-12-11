import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/connection_models.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// State snapshot of local caregiver–elderly connections & pairing codes.
class LocalConnectionState {
  const LocalConnectionState({
    this.activeCode,
    this.incomingRequests = const [],
    this.connectedCaregivers = const [],
    this.outgoingRequests = const [],
    this.approvedElderly = const [],
    this.isLocalDemoOnly = true,
  });

  final ConnectionCodeModel? activeCode;
  final List<FamilyConnectionModel> incomingRequests;
  final List<FamilyConnectionModel> connectedCaregivers;
  final List<FamilyConnectionModel> outgoingRequests;
  final List<FamilyConnectionModel> approvedElderly;
  final bool isLocalDemoOnly;

  static const String localNotice =
      'Local-only demo: pairing & requests are stored on this phone only. Separate phones require a backend.';
}

class LocalConnectionNotifier extends Notifier<LocalConnectionState> {
  static const String _defaultElderlyId = 'elderly_001';
  static const String _defaultCaregiverId = 'caregiver_001';

  @override
  LocalConnectionState build() {
    final isFresh = ref.watch(isFreshAccountProvider);
    Future.microtask(() async {
      if (!ref.mounted) return;
      if (isFresh) {
        final repo = ref.read(connectionRepositoryProvider);
        final elderlyId = _elderlyId;
        if (repo.getActiveConnectionCode(elderlyUserId: elderlyId) == null) {
          final user = ref.read(currentUserProvider);
          final name = user != null && user.fullName.trim().isNotEmpty
              ? user.fullName
              : 'Member';
          await repo.generateConnectionCode(
            elderlyUserId: elderlyId,
            elderlyName: name,
            elderlyPhone: user?.phoneNumber ?? '',
          );
        }
      } else {
        await ref.read(connectionRepositoryProvider).seedDemoDefaultsIfNeeded();
      }
      if (ref.mounted) _reload();
    });
    return _computeState();
  }

  String get _elderlyId => ref.read(currentUserProvider)?.id ?? _defaultElderlyId;

  LocalConnectionState _computeState() {
    final repo = ref.read(connectionRepositoryProvider);
    final elderlyId = _elderlyId;
    final activeCode =
        repo.getActiveConnectionCode(elderlyUserId: elderlyId) ??
        repo.getActiveConnectionCode(elderlyUserId: _defaultElderlyId);

    // Query both active signed-in userId and canonical local demo elderly_001
    final incoming = {
      for (final item in [
        ...repo.getIncomingRequestsForElderly(elderlyId),
        ...repo.getIncomingRequestsForElderly(_defaultElderlyId),
      ])
        item.connectionId: item,
    }.values.toList(growable: false);

    final connectedCaregivers = {
      for (final item in [
        ...repo.getConnectedCaregiversForElderly(elderlyId),
        ...repo.getConnectedCaregiversForElderly(_defaultElderlyId),
      ])
        item.connectionId: item,
    }.values.toList(growable: false);

    final outgoing = repo.getOutgoingRequestsForCaregiver(_defaultCaregiverId);
    final approvedElderly = repo.getApprovedElderlyForCaregiver(
      _defaultCaregiverId,
    );

    return LocalConnectionState(
      activeCode: activeCode,
      incomingRequests: incoming,
      connectedCaregivers: connectedCaregivers,
      outgoingRequests: outgoing,
      approvedElderly: approvedElderly,
    );
  }

  void _reload() {
    state = _computeState();
  }

  Future<ConnectionCodeModel> generateNewConnectionCode() async {
    final elderlyState = ref.read(elderlyUiProvider);
    final user = ref.read(currentUserProvider);
    final elderlyName =
        user != null && user.fullName.trim().isNotEmpty
            ? user.fullName
            : elderlyState.profileName;
    final record = await ref
        .read(connectionRepositoryProvider)
        .generateConnectionCode(
          elderlyUserId: _elderlyId,
          elderlyName: elderlyName,
          elderlyPhone: user?.phoneNumber ?? '(555) 234-5678',
        );
    if (ref.mounted) _reload();
    return record;
  }

  Future<FamilyConnectionModel> submitCodeRequest({
    required String code,
    String relationship = 'Family Member',
  }) async {
    final caregiverUi = ref.read(caregiverUiProvider);
    final user = ref.read(currentUserProvider);
    final caregiverName =
        user != null && user.fullName.trim().isNotEmpty
            ? user.fullName
            : caregiverUi.profileName;
    final created = await ref
        .read(connectionRepositoryProvider)
        .requestAccessByCode(
          code: code,
          caregiverUserId: _defaultCaregiverId,
          caregiverName: caregiverName,
          caregiverRelationship: caregiverUi.relationship.isNotEmpty
              ? caregiverUi.relationship
              : relationship,
        );
    if (ref.mounted) _reload();
    return created;
  }

  Future<FamilyConnectionModel> submitPhoneRequest({
    required String phoneNumber,
    String relationship = 'Family Member',
  }) async {
    final caregiverUi = ref.read(caregiverUiProvider);
    final created = await ref
        .read(connectionRepositoryProvider)
        .requestAccessByPhone(
          phoneNumber: phoneNumber,
          caregiverUserId: _defaultCaregiverId,
          caregiverName: caregiverUi.profileName,
          caregiverRelationship: caregiverUi.relationship.isNotEmpty
              ? caregiverUi.relationship
              : relationship,
        );
    if (ref.mounted) _reload();
    return created;
  }

  Future<void> approveRequest(
    String connectionId, {
    bool isPrimary = false,
    bool shareCheckIns = true,
    bool shareActivitySummaries = true,
    bool shareIncidentAlerts = true,
    bool shareDeviceStatus = true,
  }) async {
    await ref
        .read(connectionRepositoryProvider)
        .approveRequest(
          connectionId,
          isPrimary: isPrimary,
          shareCheckIns: shareCheckIns,
          shareActivitySummaries: shareActivitySummaries,
          shareIncidentAlerts: shareIncidentAlerts,
          shareDeviceStatus: shareDeviceStatus,
        );
    if (ref.mounted) _reload();
  }

  Future<void> rejectRequest(String connectionId) async {
    await ref.read(connectionRepositoryProvider).rejectRequest(connectionId);
    if (ref.mounted) _reload();
  }

  Future<void> revokeConsent(String connectionId) async {
    await ref.read(connectionRepositoryProvider).revokeConsent(connectionId);
    if (ref.mounted) _reload();
  }

  Future<void> withdrawRequest(String connectionId) async {
    await ref.read(connectionRepositoryProvider).withdrawRequest(connectionId);
    if (ref.mounted) _reload();
  }

  /// Directly registers an approved family contact during onboarding setup
  /// (instead of injecting any demo IDs).
  Future<FamilyConnectionModel> addApprovedFamilyMemberFromOnboarding({
    required String caregiverName,
    required String relationship,
    required String phoneNumber,
    bool isPrimary = false,
  }) async {
    final user = ref.read(currentUserProvider);
    final elderlyState = ref.read(elderlyUiProvider);
    final elderlyName =
        user != null && user.fullName.trim().isNotEmpty
            ? user.fullName.trim()
            : elderlyState.profileName;
    final repo = ref.read(connectionRepositoryProvider);
    final codeRecord =
        repo.getActiveConnectionCode(elderlyUserId: _elderlyId) ??
        await repo.generateConnectionCode(
          elderlyUserId: _elderlyId,
          elderlyName: elderlyName,
          elderlyPhone: user?.phoneNumber ?? '',
        );

    final created = await repo.requestAccessByCode(
      code: codeRecord.code,
      caregiverUserId:
          'cg_${caregiverName.trim().toLowerCase().replaceAll(RegExp(r'\W+'), '_')}_${DateTime.now().millisecondsSinceEpoch}',
      caregiverName: caregiverName.trim(),
      caregiverRelationship: relationship.trim(),
    );
    final approved =
        await repo.approveRequest(created.connectionId, isPrimary: isPrimary) ??
        created;
    if (ref.mounted) _reload();
    return approved;
  }

  void refresh() => _reload();
}

final localConnectionProvider =
    NotifierProvider<LocalConnectionNotifier, LocalConnectionState>(
      LocalConnectionNotifier.new,
    );

/// Live + consent-filtered caregiver view model for a connected elderly person.
class ConnectedElderlyProfileView {
  const ConnectedElderlyProfileView({
    required this.connection,
    required this.summary,
    required this.lastSensorUpdateLabel,
    required this.monitoringAvailabilityLabel,
    required this.recentCheckIns,
    required this.activitySummaries,
    required this.safetyEvents,
    required this.unresolvedAlertCount,
    required this.alerts,
  });

  final FamilyConnectionModel connection;
  final LovedOneSummary summary;
  final String lastSensorUpdateLabel;
  final String monitoringAvailabilityLabel;
  final List<CheckInModel> recentCheckIns;
  final List<ActivitySummaryModel> activitySummaries;
  final List<SafetyEventModel> safetyEvents;
  final int unresolvedAlertCount;
  final List<SafetyAlertItem> alerts;

  bool get isPrimaryLocalProfile =>
      connection.elderlyUserId == 'elderly_001' ||
      connection.elderlyUserId == 'arthur';
}

/// Combines approved [FamilyConnectionModel] records with real local activity
/// summaries, check-ins, safety events, and demo placeholders for caregiver UI.
final connectedElderlyViewsProvider =
    Provider<List<ConnectedElderlyProfileView>>((ref) {
      final connState = ref.watch(localConnectionProvider);
      final caregiverUi = ref.watch(caregiverUiProvider);
      final safetyState = ref.watch(safetyEngineProvider);
      final sensorState = ref.watch(sensorControllerProvider);
      final settings = ref.watch(appSettingsProvider);
      final allAlerts = ref.watch(allSafetyAlertsProvider);
      final currentUserId = ref.watch(currentUserProvider)?.id;
      final isFreshAccount = ref.watch(isFreshAccountProvider);

      final summaryRepo = ref.watch(activitySummaryRepositoryProvider);
      final checkInRepo = ref.watch(checkInRepositoryProvider);
      final eventRepo = ref.watch(safetyEventRepositoryProvider);

      if (connState.approvedElderly.isEmpty && isFreshAccount) {
        return const [];
      }

      // Build approved list falling back to seeded defaults only when not a fresh account
      final connections = connState.approvedElderly.isNotEmpty
          ? connState.approvedElderly
          : [
              FamilyConnectionModel.create(
                connectionId: 'conn_arthur_sarah',
                elderlyUserId: 'elderly_001',
                elderlyName: 'Arthur Miller',
                elderlyRelationship: 'Father',
                elderlyPhone: '(555) 234-5678',
                caregiverUserId: 'caregiver_001',
                caregiverName: caregiverUi.profileName,
                caregiverRelationship: caregiverUi.relationship,
                status: ConnectionLinkStatus.approved,
                isPrimary: true,
              ),
              FamilyConnectionModel.create(
                connectionId: 'conn_eleanor_sarah',
                elderlyUserId: 'eleanor',
                elderlyName: 'Eleanor Vance',
                elderlyRelationship: 'Mother-in-law',
                elderlyPhone: '(555) 719-4021',
                caregiverUserId: 'caregiver_001',
                caregiverName: caregiverUi.profileName,
                caregiverRelationship: caregiverUi.relationship,
                status: ConnectionLinkStatus.approved,
                isPrimary: true,
              ),
            ];

      // Order Arthur first so dashboard & widget flows stay deterministic
      final sorted = List<FamilyConnectionModel>.from(connections)
        ..sort((a, b) {
          if (a.elderlyUserId == 'elderly_001' || a.elderlyUserId == 'arthur') {
            return -1;
          }
          if (b.elderlyUserId == 'elderly_001' || b.elderlyUserId == 'arthur') {
            return 1;
          }
          return b.updatedAt.compareTo(a.updatedAt);
        });

      return sorted.map((conn) {
        final isArthur =
            conn.elderlyUserId == 'elderly_001' ||
            conn.elderlyUserId == 'arthur';
        final demoBase = caregiverUi.lovedOnes.firstWhere(
          (l) =>
              (isArthur && l.id == 'arthur') || l.id == conn.elderlyUserId,
          orElse: () => LovedOneSummary(
            id: conn.elderlyUserId,
            name: conn.elderlyName,
            relationship: conn.elderlyRelationship,
            initials: conn.elderlyInitials,
            statusLevel: SafetyStatusLevel.safe,
            statusLabel: 'Connected locally',
            lastCheckIn: 'No check-ins yet',
            monitoringStatus: 'Local demo link',
            deviceConnectivity: 'Same-device simulation',
            nextCheckIn: '8:00 PM',
            activeDuration: '0m',
            restDuration: '0m',
            movementLabel: 'Unknown',
            phoneNumber: conn.elderlyPhone,
          ),
        );

        final queryUserIds = <String>{
          conn.elderlyUserId,
          if (isArthur) 'elderly_001',
          if (isArthur && currentUserId != null) currentUserId,
        };

        final checkIns = <CheckInModel>[
          for (final uid in queryUserIds)
            ...checkInRepo.getCheckIns(userId: uid, limit: 10),
        ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));

        final summaries = <ActivitySummaryModel>[
          for (final uid in queryUserIds)
            ...summaryRepo.getSummaries(userId: uid, limit: 20),
        ]..sort((a, b) => b.windowEnd.compareTo(a.windowEnd));

        final events = <SafetyEventModel>[
          for (final uid in queryUserIds)
            ...eventRepo.getEvents(userId: uid, limit: 30),
        ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));

        final personAlerts = allAlerts
            .where(
              (a) =>
                  queryUserIds.contains(a.lovedOneId) ||
                  (conn.elderlyUserId == 'eleanor' && a.lovedOneId == 'eleanor') ||
                  (isArthur && a.lovedOneId == 'arthur'),
            )
            .toList(growable: false);

        final unresolvedCount =
            events.where((e) => !e.resolved && e.requiresCaregiverAttention).length +
            personAlerts
                .where(
                  (a) =>
                      !a.resolved &&
                      !events.any((e) => e.eventId == a.id),
                )
                .length;

        final hasUrgentReal = events.any(
          (e) =>
              !e.resolved &&
              (e.severity == SafetyEventSeverity.critical ||
                  e.severity == SafetyEventSeverity.high),
        );
        final hasAttentionReal = events.any(
          (e) => !e.resolved && e.requiresCaregiverAttention,
        );

        final statusLevel = hasUrgentReal || hasAttentionReal
            ? SafetyStatusLevel.attentionNeeded
            : (isArthur && settings.monitoringPaused
                  ? SafetyStatusLevel.paused
                  : demoBase.statusLevel);

        final statusLabel = hasUrgentReal
            ? 'Alert Needs Review'
            : (hasAttentionReal
                  ? 'Attention needed'
                  : (isArthur && settings.monitoringPaused
                        ? 'Monitoring paused'
                        : demoBase.statusLabel));

        final lastCheckInLabel = !conn.shareCheckIns
            ? 'Hidden by elderly consent'
            : (checkIns.isNotEmpty
                  ? 'Today, ${DateTimeUtils.formatTime12Hour(checkIns.first.timestamp.toLocal())}'
                  : demoBase.lastCheckIn);

        final lastSensorLabel = !conn.shareDeviceStatus
            ? 'Hidden by consent'
            : (isArthur && sensorState.lastSensorUpdateAt != null
                  ? DateTimeUtils.formatTime12Hour(
                      sensorState.lastSensorUpdateAt!.toLocal(),
                    )
                  : (summaries.isNotEmpty
                        ? DateTimeUtils.formatTime12Hour(
                            summaries.first.windowEnd.toLocal(),
                          )
                        : 'Demo / Not live'));

        final monitoringLabel = !conn.shareDeviceStatus
            ? 'Hidden by consent'
            : (isArthur
                  ? (settings.monitoringPaused
                        ? 'Paused by elderly user'
                        : (sensorState.monitoringActive
                              ? 'Active (${safetyState.reliabilityStatus.summaryLabel})'
                              : sensorState.collectionStatus.label))
                  : demoBase.monitoringStatus);

        final updatedSummary = LovedOneSummary(
          id: demoBase.id,
          name: conn.elderlyName,
          relationship: conn.elderlyRelationship,
          initials: conn.elderlyInitials,
          statusLevel: statusLevel,
          statusLabel: statusLabel,
          lastCheckIn: lastCheckInLabel,
          monitoringStatus: monitoringLabel,
          deviceConnectivity: !conn.shareDeviceStatus
              ? 'Hidden by consent'
              : (isArthur
                    ? sensorState.availabilitySummary
                    : demoBase.deviceConnectivity),
          nextCheckIn: demoBase.nextCheckIn,
          activeDuration: summaries.isNotEmpty && conn.shareActivitySummaries
              ? '${(summaries.fold<int>(0, (s, item) => s + item.activeDurationSeconds) / 60).round()}m'
              : demoBase.activeDuration,
          restDuration: summaries.isNotEmpty && conn.shareActivitySummaries
              ? '${(summaries.fold<int>(0, (s, item) => s + item.stationaryDurationSeconds) / 60).round()}m'
              : demoBase.restDuration,
          movementLabel: summaries.isNotEmpty && conn.shareActivitySummaries
              ? summaries.first.activityLevel.displayLabel
              : demoBase.movementLabel,
          phoneNumber: conn.elderlyPhone.isEmpty
              ? demoBase.phoneNumber
              : conn.elderlyPhone,
        );

        return ConnectedElderlyProfileView(
          connection: conn,
          summary: updatedSummary,
          lastSensorUpdateLabel: lastSensorLabel,
          monitoringAvailabilityLabel: monitoringLabel,
          recentCheckIns: conn.shareCheckIns ? checkIns : const [],
          activitySummaries: conn.shareActivitySummaries ? summaries : const [],
          safetyEvents: conn.shareIncidentAlerts ? events : const [],
          unresolvedAlertCount: unresolvedCount,
          alerts: conn.shareIncidentAlerts ? personAlerts : const [],
        );
      }).toList(growable: false);
    });

/// Selected elderly view helper for [LovedOneDetailsScreen].
final selectedConnectedElderlyProvider = Provider<ConnectedElderlyProfileView?>((
  ref,
) {
  final views = ref.watch(connectedElderlyViewsProvider);
  if (views.isEmpty) return null;
  final selectedId = ref.watch(caregiverUiProvider).selectedLovedOneId;
  return views.firstWhere(
    (v) =>
        v.summary.id == selectedId || v.connection.elderlyUserId == selectedId,
    orElse: () => views.first,
  );
});

/// Notification Inbox & Local Simulator controller decoupled from remote SNS.
class NotificationInboxState {
  const NotificationInboxState({
    this.notifications = const [],
    this.lastStructuredPayloadJson,
  });

  final List<NotificationModel> notifications;
  final String? lastStructuredPayloadJson;

  int get unreadCount => notifications.where((n) => !n.read).length;
}

class NotificationInboxNotifier extends Notifier<NotificationInboxState> {
  @override
  NotificationInboxState build() {
    ref.watch(safetyEngineProvider);
    final items = ref.read(notificationServiceProvider).getInboxNotifications();
    return NotificationInboxState(notifications: items);
  }

  void refresh() {
    final items = ref.read(notificationServiceProvider).getInboxNotifications();
    state = NotificationInboxState(
      notifications: items,
      lastStructuredPayloadJson: state.lastStructuredPayloadJson,
    );
  }

  Future<void> markRead(String notificationId) async {
    await ref.read(notificationServiceProvider).markRead(notificationId);
    if (ref.mounted) refresh();
  }

  Future<void> markAllRead() async {
    await ref.read(notificationServiceProvider).markAllRead();
    if (ref.mounted) refresh();
  }

  /// Generates a clearly labeled simulated event + notification locally (no real SNS).
  Future<NotificationModel> simulateAlert(SafetyEventType type) async {
    final elderlyId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final elderlyName = ref.read(elderlyUiProvider).profileName;
    final caregiverId = 'caregiver_001';
    final nowUtc = DateTime.now().toUtc();

    final (severity, desc) = switch (type) {
      SafetyEventType.emergencySos => (
        SafetyEventSeverity.critical,
        '[SIMULATED] $elderlyName pressed Emergency SOS in developer simulation mode.',
      ),
      SafetyEventType.unansweredWelfarePrompt => (
        SafetyEventSeverity.high,
        '[SIMULATED] Welfare check prompt timed out without response.',
      ),
      SafetyEventType.possibleFallLikeEvent => (
        SafetyEventSeverity.high,
        '[SIMULATED] Possible fall-like motion pattern followed by stillness (not a confirmed fall).',
      ),
      SafetyEventType.unusualInactivity => (
        SafetyEventSeverity.medium,
        '[SIMULATED] Prolonged daytime inactivity detected.',
      ),
      SafetyEventType.deviceOffline => (
        SafetyEventSeverity.low,
        '[SIMULATED] Phone connectivity reported offline locally.',
      ),
      SafetyEventType.monitoringUnavailable => (
        SafetyEventSeverity.info,
        '[SIMULATED] Motion sensors unavailable in local test simulation.',
      ),
      _ => (
        SafetyEventSeverity.info,
        '[SIMULATED] Sample caregiver notification generated locally.',
      ),
    };

    final event = SafetyEventModel.create(
      userId: elderlyId,
      eventType: type,
      severity: severity,
      timestamp: nowUtc,
      description: desc,
      detectionSource: 'developer_notification_simulator',
      dataSource: DataSource.simulated,
      requiresCaregiverAttention: true,
    );
    await ref.read(safetyEventRepositoryProvider).saveEvent(event);

    final notificationService = ref.read(notificationServiceProvider);
    final notification = await notificationService.dispatchLocalNotification(
      event: event,
      caregiverUserId: caregiverId,
      elderlyDisplayName: elderlyName,
      isSimulatedOverride: true,
    );

    final encodedPayload = ref
        .read(notificationPayloadParserProvider)
        .encodeStructuredPayload(notification);

    // Keep SafetyEngineNotifier synchronized with newly persisted simulated event
    ref.read(safetyEngineProvider.notifier).reload();

    if (ref.mounted) {
      final items = notificationService.getInboxNotifications();
      state = NotificationInboxState(
        notifications: items,
        lastStructuredPayloadJson: encodedPayload,
      );
    }
    return notification;
  }
}

final notificationInboxProvider =
    NotifierProvider<NotificationInboxNotifier, NotificationInboxState>(
      NotificationInboxNotifier.new,
    );
