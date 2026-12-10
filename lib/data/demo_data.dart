import 'package:nightwatch/models/ui_models.dart';

/// Clearly separated temporary demo data used to populate Phase 2 UI screens
/// prior to live sensor and backend integration.
abstract final class DemoData {
  static const String demoConnectionCode = 'NW-4829';

  static const List<LovedOneSummary> lovedOnes = [
    LovedOneSummary(
      id: 'arthur',
      name: 'Arthur Miller',
      relationship: 'Father',
      initials: 'AM',
      statusLevel: SafetyStatusLevel.safe,
      statusLabel: 'No current concern',
      lastCheckIn: 'Today, 8:15 AM',
      monitoringStatus: 'Active on phone',
      deviceConnectivity: 'Online • Wi-Fi',
      nextCheckIn: '8:00 PM',
      activeDuration: '3h 20m',
      restDuration: '8h 10m',
      movementLabel: 'Typical',
      phoneNumber: '(555) 234-5678',
    ),
    LovedOneSummary(
      id: 'eleanor',
      name: 'Eleanor Vance',
      relationship: 'Mother-in-law',
      initials: 'EV',
      statusLevel: SafetyStatusLevel.attentionNeeded,
      statusLabel: 'Attention needed',
      lastCheckIn: 'Yesterday, 8:30 PM',
      monitoringStatus: 'Active on phone',
      deviceConnectivity: 'Online • Cellular',
      nextCheckIn: '8:00 PM',
      activeDuration: '2h 05m',
      restDuration: '9h 15m',
      movementLabel: 'Quiet',
      phoneNumber: '(555) 719-4021',
    ),
  ];

  static const List<SafetyAlertItem> alerts = [
    SafetyAlertItem(
      id: 'alert-1',
      lovedOneId: 'eleanor',
      lovedOneName: 'Eleanor Vance',
      title: 'Welfare check prompt unanswered.',
      summary: 'No response received within 2 minutes.',
      timestampLabel: 'Dec 9, 10:35 PM',
      category: AlertCategory.attention,
      badgeLabel: 'Needs Attention',
      timeline: [
        IncidentTimelineEntry(
          time: '10:32 PM',
          description: 'Unusual activity pattern detected.',
        ),
        IncidentTimelineEntry(
          time: '10:33 PM',
          description: 'Safety prompt sent to elderly person\'s phone.',
        ),
        IncidentTimelineEntry(
          time: '10:35 PM',
          description: 'No response received within 2-minute window.',
        ),
        IncidentTimelineEntry(
          time: '10:36 PM',
          description: 'Family member (Sarah Miller) notified.',
        ),
      ],
    ),
    SafetyAlertItem(
      id: 'alert-2',
      lovedOneId: 'eleanor',
      lovedOneName: 'Eleanor Vance',
      title: 'Possible fall-like movement detected.',
      summary: 'Sudden motion change followed by stillness.',
      timestampLabel: 'Dec 8, 4:12 PM',
      category: AlertCategory.urgent,
      badgeLabel: 'Urgent',
      timeline: [
        IncidentTimelineEntry(
          time: '4:10 PM',
          description: 'Sudden motion change detected on smartphone.',
        ),
        IncidentTimelineEntry(
          time: '4:11 PM',
          description: 'Welfare prompt displayed on screen.',
        ),
        IncidentTimelineEntry(
          time: '4:12 PM',
          description: 'Urgent local demo notification delivered to family.',
        ),
      ],
    ),
    SafetyAlertItem(
      id: 'alert-3',
      lovedOneId: 'arthur',
      lovedOneName: 'Arthur Miller',
      title: 'Monitoring has been unavailable.',
      summary: 'Phone was offline for 18 minutes.',
      timestampLabel: 'Dec 7, 2:40 PM',
      category: AlertCategory.attention,
      badgeLabel: 'Offline',
      timeline: [
        IncidentTimelineEntry(
          time: '2:22 PM',
          description: 'Device lost network connectivity.',
        ),
        IncidentTimelineEntry(
          time: '2:40 PM',
          description: 'Caregiver notified of unavailable status.',
        ),
      ],
    ),
    SafetyAlertItem(
      id: 'alert-4',
      lovedOneId: 'arthur',
      lovedOneName: 'Arthur Miller',
      title: 'Unusual inactivity detected.',
      summary: 'Confirmed okay after phone call.',
      timestampLabel: 'Dec 6, 9:15 AM',
      category: AlertCategory.resolved,
      badgeLabel: 'Resolved',
      acknowledged: true,
      resolved: true,
      timeline: [
        IncidentTimelineEntry(
          time: '9:05 AM',
          description: 'Extended morning stillness detected.',
        ),
        IncidentTimelineEntry(
          time: '9:15 AM',
          description: 'Confirmed okay after phone call with Sarah Miller.',
          isHighlight: true,
        ),
      ],
    ),
    SafetyAlertItem(
      id: 'alert-5',
      lovedOneId: 'arthur',
      lovedOneName: 'Arthur Miller',
      title: 'Emergency SOS activated.',
      summary: 'Accidental press cancelled by user.',
      timestampLabel: 'Dec 2, 7:05 PM',
      category: AlertCategory.resolved,
      badgeLabel: 'Resolved',
      acknowledged: true,
      resolved: true,
      timeline: [
        IncidentTimelineEntry(
          time: '7:04 PM',
          description: 'Emergency SOS screen opened.',
        ),
        IncidentTimelineEntry(
          time: '7:05 PM',
          description: 'Cancelled by user as accidental press.',
          isHighlight: true,
        ),
      ],
    ),
  ];

  static const List<EmergencyContactItem> emergencyContacts = [
    EmergencyContactItem(
      id: 'ec-1',
      name: 'Sarah Miller',
      relationship: 'Daughter',
      phoneNumber: '(555) 842-1930',
      priority: 1,
    ),
    EmergencyContactItem(
      id: 'ec-2',
      name: 'David Miller',
      relationship: 'Son',
      phoneNumber: '(555) 491-2204',
      priority: 2,
    ),
    EmergencyContactItem(
      id: 'ec-3',
      name: 'Dr. Helen Park',
      relationship: 'Neighbor',
      phoneNumber: '(555) 318-7740',
      priority: 3,
    ),
  ];

  static const List<FamilyConnectionItem> familyConnections = [
    FamilyConnectionItem(
      id: 'fc-1',
      name: 'Sarah Miller',
      relationship: 'Daughter • Primary Contact',
      initials: 'SM',
      isPrimary: true,
      statusLabel: 'Connected',
    ),
    FamilyConnectionItem(
      id: 'fc-2',
      name: 'David Miller',
      relationship: 'Son',
      initials: 'DM',
      isPrimary: false,
      statusLabel: 'Connected',
    ),
  ];

  static const List<PendingConnectionRequest> elderlyPendingRequests = [
    PendingConnectionRequest(
      id: 'req-emma',
      name: 'Emma Miller',
      relationship: 'Granddaughter',
      initials: 'EM',
      sentLabel: 'Pending approval',
      status: ConnectionRequestStatus.waiting,
    ),
  ];

  static const List<PendingConnectionRequest> caregiverOutgoingRequests = [
    PendingConnectionRequest(
      id: 'out-1',
      name: 'Arthur Miller',
      relationship: 'Father • Code NW-4829',
      initials: 'AM',
      sentLabel: 'Approved • Today, 8:00 AM',
      status: ConnectionRequestStatus.approved,
    ),
    PendingConnectionRequest(
      id: 'out-2',
      name: 'Eleanor Vance',
      relationship: 'Mother-in-law • Phone invite',
      initials: 'EV',
      sentLabel: 'Waiting for approval',
      status: ConnectionRequestStatus.waiting,
    ),
  ];

  static const List<CheckInRecord> checkInHistory = [
    CheckInRecord(
      title: 'Morning Check-in',
      timestamp: 'Today, 8:15 AM',
      responseLabel: 'I\'m Okay',
    ),
    CheckInRecord(
      title: 'Evening Check-in',
      timestamp: 'Yesterday, 8:05 PM',
      responseLabel: 'I\'m Okay',
    ),
  ];

  static const List<ActivityBarPoint> dailyBars = [
    ActivityBarPoint(label: '6a', fraction: 0.62, isPrimaryTone: false),
    ActivityBarPoint(label: '9a', fraction: 0.88, isPrimaryTone: false),
    ActivityBarPoint(label: '12p', fraction: 0.72, isPrimaryTone: false),
    ActivityBarPoint(label: '3p', fraction: 0.36, isPrimaryTone: true),
    ActivityBarPoint(label: '6p', fraction: 0.62, isPrimaryTone: false),
    ActivityBarPoint(label: '9p', fraction: 0.45, isPrimaryTone: true),
    ActivityBarPoint(label: '12a', fraction: 0.18, isPrimaryTone: true),
  ];
}
