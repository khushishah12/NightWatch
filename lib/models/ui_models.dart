/// UI models representing domain entities displayed in Phase 2 screens.
///
/// Actual sensor integration and backend synchronization are deferred to later phases.
enum SafetyStatusLevel { safe, attentionNeeded, urgent, offline, paused }

enum AlertCategory { urgent, attention, resolved }

enum ConnectionRequestStatus { sent, waiting, approved, declined }

class LovedOneSummary {
  const LovedOneSummary({
    required this.id,
    required this.name,
    required this.relationship,
    required this.initials,
    required this.statusLevel,
    required this.statusLabel,
    required this.lastCheckIn,
    required this.monitoringStatus,
    required this.deviceConnectivity,
    required this.nextCheckIn,
    required this.activeDuration,
    required this.restDuration,
    required this.movementLabel,
    required this.phoneNumber,
  });

  final String id;
  final String name;
  final String relationship;
  final String initials;
  final SafetyStatusLevel statusLevel;
  final String statusLabel;
  final String lastCheckIn;
  final String monitoringStatus;
  final String deviceConnectivity;
  final String nextCheckIn;
  final String activeDuration;
  final String restDuration;
  final String movementLabel;
  final String phoneNumber;
}

class SafetyAlertItem {
  const SafetyAlertItem({
    required this.id,
    required this.lovedOneId,
    required this.lovedOneName,
    required this.title,
    required this.summary,
    required this.timestampLabel,
    required this.category,
    required this.badgeLabel,
    this.acknowledged = false,
    this.resolved = false,
    this.timeline = const [],
  });

  final String id;
  final String lovedOneId;
  final String lovedOneName;
  final String title;
  final String summary;
  final String timestampLabel;
  final AlertCategory category;
  final String badgeLabel;
  final bool acknowledged;
  final bool resolved;
  final List<IncidentTimelineEntry> timeline;

  SafetyAlertItem copyWith({
    AlertCategory? category,
    String? badgeLabel,
    bool? acknowledged,
    bool? resolved,
    List<IncidentTimelineEntry>? timeline,
  }) {
    return SafetyAlertItem(
      id: id,
      lovedOneId: lovedOneId,
      lovedOneName: lovedOneName,
      title: title,
      summary: summary,
      timestampLabel: timestampLabel,
      category: category ?? this.category,
      badgeLabel: badgeLabel ?? this.badgeLabel,
      acknowledged: acknowledged ?? this.acknowledged,
      resolved: resolved ?? this.resolved,
      timeline: timeline ?? this.timeline,
    );
  }
}

class IncidentTimelineEntry {
  const IncidentTimelineEntry({
    required this.time,
    required this.description,
    this.isHighlight = false,
  });

  final String time;
  final String description;
  final bool isHighlight;
}

class EmergencyContactItem {
  const EmergencyContactItem({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phoneNumber,
    required this.priority,
  });

  final String id;
  final String name;
  final String relationship;
  final String phoneNumber;
  final int priority;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'C';
  }

  EmergencyContactItem copyWith({int? priority}) {
    return EmergencyContactItem(
      id: id,
      name: name,
      relationship: relationship,
      phoneNumber: phoneNumber,
      priority: priority ?? this.priority,
    );
  }
}

class FamilyConnectionItem {
  const FamilyConnectionItem({
    required this.id,
    required this.name,
    required this.relationship,
    required this.initials,
    required this.isPrimary,
    required this.statusLabel,
  });

  final String id;
  final String name;
  final String relationship;
  final String initials;
  final bool isPrimary;
  final String statusLabel;
}

class PendingConnectionRequest {
  const PendingConnectionRequest({
    required this.id,
    required this.name,
    required this.relationship,
    required this.initials,
    required this.sentLabel,
    required this.status,
  });

  final String id;
  final String name;
  final String relationship;
  final String initials;
  final String sentLabel;
  final ConnectionRequestStatus status;

  PendingConnectionRequest copyWith({ConnectionRequestStatus? status}) {
    return PendingConnectionRequest(
      id: id,
      name: name,
      relationship: relationship,
      initials: initials,
      sentLabel: sentLabel,
      status: status ?? this.status,
    );
  }
}

class CheckInRecord {
  const CheckInRecord({
    required this.title,
    required this.timestamp,
    required this.responseLabel,
    this.isOkay = true,
  });

  final String title;
  final String timestamp;
  final String responseLabel;
  final bool isOkay;
}

class ActivityBarPoint {
  const ActivityBarPoint({
    required this.label,
    required this.fraction,
    required this.isPrimaryTone,
  });

  final String label;
  final double fraction;
  final bool isPrimaryTone;
}
