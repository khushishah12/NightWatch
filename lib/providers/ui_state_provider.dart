import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/data/demo_data.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/auth_provider.dart';

/// Phase 2 permission & consent state (UI toggles without live sensor binding).
class PermissionsUiState {
  const PermissionsUiState({
    this.activityEnabled = true,
    this.notificationsEnabled = true,
    this.backgroundEnabled = true,
    this.locationEnabled = false,
    this.privacyConsentAccepted = true,
  });

  final bool activityEnabled;
  final bool notificationsEnabled;
  final bool backgroundEnabled;
  final bool locationEnabled;
  final bool privacyConsentAccepted;

  PermissionsUiState copyWith({
    bool? activityEnabled,
    bool? notificationsEnabled,
    bool? backgroundEnabled,
    bool? locationEnabled,
    bool? privacyConsentAccepted,
  }) {
    return PermissionsUiState(
      activityEnabled: activityEnabled ?? this.activityEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      backgroundEnabled: backgroundEnabled ?? this.backgroundEnabled,
      locationEnabled: locationEnabled ?? this.locationEnabled,
      privacyConsentAccepted:
          privacyConsentAccepted ?? this.privacyConsentAccepted,
    );
  }
}

class PermissionsUiNotifier extends Notifier<PermissionsUiState> {
  @override
  PermissionsUiState build() => const PermissionsUiState();

  void setActivity(bool enabled) =>
      state = state.copyWith(activityEnabled: enabled);
  void setNotifications(bool enabled) =>
      state = state.copyWith(notificationsEnabled: enabled);
  void setBackground(bool enabled) =>
      state = state.copyWith(backgroundEnabled: enabled);
  void setLocation(bool enabled) =>
      state = state.copyWith(locationEnabled: enabled);
  void setPrivacyConsent(bool accepted) =>
      state = state.copyWith(privacyConsentAccepted: accepted);
}

final permissionsUiProvider =
    NotifierProvider<PermissionsUiNotifier, PermissionsUiState>(
      PermissionsUiNotifier.new,
    );

/// Phase 2 elderly interactive UI state (check-ins, contacts, family connections).
class ElderlyUiState {
  const ElderlyUiState({
    required this.profileName,
    required this.ageOrYear,
    required this.activityPreference,
    required this.wakeTimeLabel,
    required this.sleepTimeLabel,
    required this.lastCheckInLabel,
    required this.checkedInRecently,
    required this.checkInHistory,
    required this.emergencyContacts,
    required this.familyConnections,
    required this.pendingRequests,
  });

  final String profileName;
  final String ageOrYear;
  final String activityPreference;
  final String wakeTimeLabel;
  final String sleepTimeLabel;
  final String lastCheckInLabel;
  final bool checkedInRecently;
  final List<CheckInRecord> checkInHistory;
  final List<EmergencyContactItem> emergencyContacts;
  final List<FamilyConnectionItem> familyConnections;
  final List<PendingConnectionRequest> pendingRequests;

  ElderlyUiState copyWith({
    String? profileName,
    String? ageOrYear,
    String? activityPreference,
    String? wakeTimeLabel,
    String? sleepTimeLabel,
    String? lastCheckInLabel,
    bool? checkedInRecently,
    List<CheckInRecord>? checkInHistory,
    List<EmergencyContactItem>? emergencyContacts,
    List<FamilyConnectionItem>? familyConnections,
    List<PendingConnectionRequest>? pendingRequests,
  }) {
    return ElderlyUiState(
      profileName: profileName ?? this.profileName,
      ageOrYear: ageOrYear ?? this.ageOrYear,
      activityPreference: activityPreference ?? this.activityPreference,
      wakeTimeLabel: wakeTimeLabel ?? this.wakeTimeLabel,
      sleepTimeLabel: sleepTimeLabel ?? this.sleepTimeLabel,
      lastCheckInLabel: lastCheckInLabel ?? this.lastCheckInLabel,
      checkedInRecently: checkedInRecently ?? this.checkedInRecently,
      checkInHistory: checkInHistory ?? this.checkInHistory,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      familyConnections: familyConnections ?? this.familyConnections,
      pendingRequests: pendingRequests ?? this.pendingRequests,
    );
  }
}

class ElderlyUiNotifier extends Notifier<ElderlyUiState> {
  @override
  ElderlyUiState build() {
    final user = ref.watch(currentUserProvider);
    final isFresh = ref.watch(isFreshAccountProvider);
    if (isFresh) {
      return ElderlyUiState(
        profileName: user != null && user.fullName.trim().isNotEmpty
            ? user.fullName.trim()
            : 'New Member',
        ageOrYear: '',
        activityPreference: 'Light indoor movement & short walks',
        wakeTimeLabel: '7:00 AM',
        sleepTimeLabel: '10:00 PM',
        lastCheckInLabel: 'No check-ins yet',
        checkedInRecently: false,
        checkInHistory: const [],
        emergencyContacts: const [],
        familyConnections: const [],
        pendingRequests: const [],
      );
    }
    return ElderlyUiState(
      profileName: user != null && user.fullName.trim().isNotEmpty
          ? user.fullName.trim()
          : 'Arthur Miller',
      ageOrYear: '74',
      activityPreference: 'Light indoor movement & short walks',
      wakeTimeLabel: '7:30 AM',
      sleepTimeLabel: '10:00 PM',
      lastCheckInLabel: 'Completed at 8:15 AM',
      checkedInRecently: false,
      checkInHistory: DemoData.checkInHistory,
      emergencyContacts: DemoData.emergencyContacts,
      familyConnections: DemoData.familyConnections,
      pendingRequests: DemoData.elderlyPendingRequests,
    );
  }

  void updateProfile({
    required String name,
    required String ageOrYear,
    required String activityPreference,
    required String wakeTime,
    required String sleepTime,
  }) {
    state = state.copyWith(
      profileName: name.trim(),
      ageOrYear: ageOrYear.trim(),
      activityPreference: activityPreference,
      wakeTimeLabel: wakeTime,
      sleepTimeLabel: sleepTime,
    );
  }

  void recordCheckIn({String responseLabel = 'I\'m Okay'}) {
    final newRecord = CheckInRecord(
      title: 'Check-in',
      timestamp: 'Just now',
      responseLabel: responseLabel,
      isOkay: responseLabel == 'I\'m Okay',
    );
    state = state.copyWith(
      checkedInRecently: true,
      lastCheckInLabel: 'Just checked in now',
      checkInHistory: [newRecord, ...state.checkInHistory],
    );
  }

  void addEmergencyContact({
    required String name,
    required String relationship,
    required String phoneNumber,
  }) {
    final nextPriority = state.emergencyContacts.length + 1;
    final item = EmergencyContactItem(
      id: 'ec-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      relationship: relationship.trim(),
      phoneNumber: phoneNumber.trim(),
      priority: nextPriority,
    );
    state = state.copyWith(
      emergencyContacts: [...state.emergencyContacts, item],
    );
  }

  void makePrimaryContact(String id) {
    final list = [...state.emergencyContacts];
    final idx = list.indexWhere((c) => c.id == id);
    if (idx == -1) return;
    final chosen = list.removeAt(idx);
    list.insert(0, chosen);
    final renumbered = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(priority: i + 1),
    ];
    state = state.copyWith(emergencyContacts: renumbered);
  }

  void removeEmergencyContact(String id) {
    final remaining = state.emergencyContacts
        .where((c) => c.id != id)
        .toList();
    final renumbered = [
      for (var i = 0; i < remaining.length; i++)
        remaining[i].copyWith(priority: i + 1),
    ];
    state = state.copyWith(emergencyContacts: renumbered);
  }

  void approveConnectionRequest(String requestId) {
    final idx = state.pendingRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return;
    final req = state.pendingRequests[idx];
    final updatedRequests = state.pendingRequests
        .where((r) => r.id != requestId)
        .toList();
    final newConn = FamilyConnectionItem(
      id: 'fc-${req.id}',
      name: req.name,
      relationship: req.relationship,
      initials: req.initials,
      isPrimary: false,
      statusLabel: 'Connected',
    );
    state = state.copyWith(
      pendingRequests: updatedRequests,
      familyConnections: [...state.familyConnections, newConn],
    );
  }

  void declineConnectionRequest(String requestId) {
    state = state.copyWith(
      pendingRequests: state.pendingRequests
          .where((r) => r.id != requestId)
          .toList(),
    );
  }

  void removeFamilyConnection(String connectionId) {
    state = state.copyWith(
      familyConnections: state.familyConnections
          .where((c) => c.id != connectionId)
          .toList(),
    );
  }

  /// Adds a trusted family member across both Family Connections and Emergency
  /// Call Contacts (used by onboarding quick setup and Voice Command Assistant).
  void addFamilyMemberAndContact({
    required String name,
    String relationship = 'Family Member',
    required String phoneNumber,
  }) {
    final cleanName = name.trim();
    final cleanRel = relationship.trim().isEmpty
        ? 'Family Member'
        : relationship.trim();
    final cleanPhone = phoneNumber.trim();
    if (cleanName.isEmpty) return;

    if (cleanPhone.isNotEmpty) {
      addEmergencyContact(
        name: cleanName,
        relationship: cleanRel,
        phoneNumber: cleanPhone,
      );
    }

    final parts = cleanName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts[1][0]}'.toUpperCase()
        : (cleanName.length >= 2
              ? cleanName.substring(0, 2).toUpperCase()
              : cleanName.toUpperCase());

    final alreadyExists = state.familyConnections.any(
      (c) => c.name.toLowerCase() == cleanName.toLowerCase(),
    );
    if (!alreadyExists) {
      final newConn = FamilyConnectionItem(
        id: 'fc-${DateTime.now().millisecondsSinceEpoch}',
        name: cleanName,
        relationship: cleanRel,
        initials: initials,
        isPrimary: state.familyConnections.isEmpty,
        statusLabel: 'Connected',
      );
      state = state.copyWith(
        familyConnections: [...state.familyConnections, newConn],
      );
    }
  }
}

final elderlyUiProvider = NotifierProvider<ElderlyUiNotifier, ElderlyUiState>(
  ElderlyUiNotifier.new,
);

/// Caregiver interactive UI state (loved ones, alerts, incidents, notification prefs).
class CaregiverUiState {
  const CaregiverUiState({
    required this.profileName,
    required this.phoneNumber,
    required this.email,
    required this.relationship,
    required this.alertMethod,
    required this.lovedOnes,
    required this.selectedLovedOneId,
    required this.alerts,
    required this.selectedAlertId,
    required this.outgoingRequests,
    required this.urgentAlertsEnabled,
    required this.unansweredCheckInsEnabled,
    required this.deviceOfflineEnabled,
    required this.dailySummaryEnabled,
    required this.quietHoursEnabled,
    required this.quietHoursStart,
    required this.quietHoursEnd,
    required this.notificationSound,
  });

  final String profileName;
  final String phoneNumber;
  final String email;
  final String relationship;
  final String alertMethod;
  final List<LovedOneSummary> lovedOnes;
  final String selectedLovedOneId;
  final List<SafetyAlertItem> alerts;
  final String selectedAlertId;
  final List<PendingConnectionRequest> outgoingRequests;

  final bool urgentAlertsEnabled;
  final bool unansweredCheckInsEnabled;
  final bool deviceOfflineEnabled;
  final bool dailySummaryEnabled;
  final bool quietHoursEnabled;
  final String quietHoursStart;
  final String quietHoursEnd;
  final String notificationSound;

  LovedOneSummary get selectedLovedOne {
    if (lovedOnes.isEmpty) {
      return const LovedOneSummary(
        id: '',
        name: 'No Loved One Linked',
        relationship: 'Connect via Family Code',
        initials: 'NW',
        statusLevel: SafetyStatusLevel.offline,
        statusLabel: 'Not Connected',
        lastCheckIn: 'None yet',
        monitoringStatus: 'Not linked',
        deviceConnectivity: 'Waiting for family link',
        nextCheckIn: '—',
        activeDuration: '0m',
        restDuration: '0m',
        movementLabel: '—',
        phoneNumber: '',
      );
    }
    return lovedOnes.firstWhere(
      (item) => item.id == selectedLovedOneId,
      orElse: () => lovedOnes.first,
    );
  }

  SafetyAlertItem get selectedAlert {
    if (alerts.isEmpty) {
      return const SafetyAlertItem(
        id: '',
        lovedOneId: '',
        lovedOneName: 'No Loved One Linked',
        title: 'No safety alert selected',
        summary: 'No active or historical alerts yet for this account.',
        timestampLabel: '—',
        category: AlertCategory.resolved,
        badgeLabel: 'None',
      );
    }
    return alerts.firstWhere(
      (item) => item.id == selectedAlertId,
      orElse: () => alerts.first,
    );
  }

  int get activeAlertCount =>
      alerts.where((a) => a.category != AlertCategory.resolved).length;

  CaregiverUiState copyWith({
    String? profileName,
    String? phoneNumber,
    String? email,
    String? relationship,
    String? alertMethod,
    List<LovedOneSummary>? lovedOnes,
    String? selectedLovedOneId,
    List<SafetyAlertItem>? alerts,
    String? selectedAlertId,
    List<PendingConnectionRequest>? outgoingRequests,
    bool? urgentAlertsEnabled,
    bool? unansweredCheckInsEnabled,
    bool? deviceOfflineEnabled,
    bool? dailySummaryEnabled,
    bool? quietHoursEnabled,
    String? quietHoursStart,
    String? quietHoursEnd,
    String? notificationSound,
  }) {
    return CaregiverUiState(
      profileName: profileName ?? this.profileName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      relationship: relationship ?? this.relationship,
      alertMethod: alertMethod ?? this.alertMethod,
      lovedOnes: lovedOnes ?? this.lovedOnes,
      selectedLovedOneId: selectedLovedOneId ?? this.selectedLovedOneId,
      alerts: alerts ?? this.alerts,
      selectedAlertId: selectedAlertId ?? this.selectedAlertId,
      outgoingRequests: outgoingRequests ?? this.outgoingRequests,
      urgentAlertsEnabled: urgentAlertsEnabled ?? this.urgentAlertsEnabled,
      unansweredCheckInsEnabled:
          unansweredCheckInsEnabled ?? this.unansweredCheckInsEnabled,
      deviceOfflineEnabled: deviceOfflineEnabled ?? this.deviceOfflineEnabled,
      dailySummaryEnabled: dailySummaryEnabled ?? this.dailySummaryEnabled,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      notificationSound: notificationSound ?? this.notificationSound,
    );
  }
}

class CaregiverUiNotifier extends Notifier<CaregiverUiState> {
  @override
  CaregiverUiState build() {
    final user = ref.watch(currentUserProvider);
    final isFresh = ref.watch(isFreshAccountProvider);
    if (isFresh) {
      return CaregiverUiState(
        profileName: user != null && user.fullName.trim().isNotEmpty
            ? user.fullName.trim()
            : 'Family Caregiver',
        phoneNumber: user?.phoneNumber ?? '',
        email: user?.email ?? '',
        relationship: 'Daughter',
        alertMethod: 'Push + Call',
        lovedOnes: const [],
        selectedLovedOneId: '',
        alerts: const [],
        selectedAlertId: '',
        outgoingRequests: const [],
        urgentAlertsEnabled: true,
        unansweredCheckInsEnabled: true,
        deviceOfflineEnabled: true,
        dailySummaryEnabled: false,
        quietHoursEnabled: true,
        quietHoursStart: '11:00 PM',
        quietHoursEnd: '7:00 AM',
        notificationSound: 'Calm Chime (Default)',
      );
    }
    return const CaregiverUiState(
      profileName: 'Sarah Miller',
      phoneNumber: '(555) 842-1930',
      email: 'sarah.miller@email.com',
      relationship: 'Daughter',
      alertMethod: 'Push + Call',
      lovedOnes: DemoData.lovedOnes,
      selectedLovedOneId: 'arthur',
      alerts: DemoData.alerts,
      selectedAlertId: 'alert-1',
      outgoingRequests: DemoData.caregiverOutgoingRequests,
      urgentAlertsEnabled: true,
      unansweredCheckInsEnabled: true,
      deviceOfflineEnabled: true,
      dailySummaryEnabled: false,
      quietHoursEnabled: true,
      quietHoursStart: '11:00 PM',
      quietHoursEnd: '7:00 AM',
      notificationSound: 'Calm Chime (Default)',
    );
  }

  void updateProfile({
    required String name,
    required String phone,
    required String email,
    required String relationship,
    required String alertMethod,
  }) {
    state = state.copyWith(
      profileName: name.trim(),
      phoneNumber: phone.trim(),
      email: email.trim(),
      relationship: relationship,
      alertMethod: alertMethod,
    );
  }

  void selectLovedOne(String id) {
    state = state.copyWith(selectedLovedOneId: id);
  }

  void selectAlert(String id) {
    state = state.copyWith(selectedAlertId: id);
  }

  void acknowledgeAlert(String alertId) {
    state = state.copyWith(
      alerts: [
        for (final alert in state.alerts)
          if (alert.id == alertId && !alert.acknowledged)
            alert.copyWith(
              acknowledged: true,
              badgeLabel: alert.resolved ? 'Resolved' : 'Acknowledged',
              timeline: [
                ...alert.timeline,
                const IncidentTimelineEntry(
                  time: 'Just now',
                  description: 'Family member acknowledged alert.',
                  isHighlight: true,
                ),
              ],
            )
          else
            alert,
      ],
    );
  }

  void resolveAlert(String alertId) {
    state = state.copyWith(
      alerts: [
        for (final alert in state.alerts)
          if (alert.id == alertId && !alert.resolved)
            alert.copyWith(
              acknowledged: true,
              resolved: true,
              category: AlertCategory.resolved,
              badgeLabel: 'Resolved',
              timeline: [
                ...alert.timeline,
                if (!alert.acknowledged)
                  const IncidentTimelineEntry(
                    time: 'Just now',
                    description: 'Family member acknowledged alert.',
                    isHighlight: true,
                  ),
                const IncidentTimelineEntry(
                  time: 'Just now',
                  description:
                      'Incident marked as resolved after welfare check.',
                  isHighlight: true,
                ),
              ],
            )
          else
            alert,
      ],
    );
  }

  void addOutgoingRequest({
    required String targetLabel,
    required String methodLabel,
  }) {
    final request = PendingConnectionRequest(
      id: 'out-${DateTime.now().millisecondsSinceEpoch}',
      name: targetLabel.trim(),
      relationship: methodLabel,
      initials: targetLabel.trim().isNotEmpty
          ? targetLabel.trim()[0].toUpperCase()
          : 'L',
      sentLabel: 'Waiting for approval',
      status: ConnectionRequestStatus.waiting,
    );
    state = state.copyWith(
      outgoingRequests: [request, ...state.outgoingRequests],
    );
  }

  void updateOutgoingRequestStatus(
    String id,
    ConnectionRequestStatus newStatus,
  ) {
    state = state.copyWith(
      outgoingRequests: [
        for (final req in state.outgoingRequests)
          if (req.id == id) req.copyWith(status: newStatus) else req,
      ],
    );
  }

  void removeOutgoingRequest(String id) {
    state = state.copyWith(
      outgoingRequests: state.outgoingRequests
          .where((req) => req.id != id)
          .toList(),
    );
  }

  void updateNotificationPreferences({
    bool? urgentAlerts,
    bool? unansweredCheckIns,
    bool? deviceOffline,
    bool? dailySummary,
    bool? quietHours,
    String? sound,
  }) {
    state = state.copyWith(
      urgentAlertsEnabled: urgentAlerts,
      unansweredCheckInsEnabled: unansweredCheckIns,
      deviceOfflineEnabled: deviceOffline,
      dailySummaryEnabled: dailySummary,
      quietHoursEnabled: quietHours,
      notificationSound: sound,
    );
  }
}

final caregiverUiProvider =
    NotifierProvider<CaregiverUiNotifier, CaregiverUiState>(
      CaregiverUiNotifier.new,
    );
