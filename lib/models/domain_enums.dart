/// Strongly typed domain enums serialized as stable snake_case strings
/// across NightWatch versioned JSON models and local storage.
enum DataSource {
  realSensor('real_sensor'),
  simulated('simulated'),
  userAction('user_action');

  const DataSource(this.id);
  final String id;

  static DataSource fromId(String? id, {DataSource? fallback}) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    if (fallback != null) return fallback;
    throw FormatException('Unsupported data_source value: $id');
  }
}

enum SensorType {
  accelerometer('accelerometer', 'm/s^2'),
  gyroscope('gyroscope', 'rad/s');

  const SensorType(this.id, this.defaultUnit);
  final String id;
  final String defaultUnit;

  static SensorType fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw FormatException('Unsupported sensor_type value: $id');
  }
}

enum ActivityLevel {
  stationary('STATIONARY', 'Stationary'),
  lowMovement('LOW_MOVEMENT', 'Low Movement'),
  moderateMovement('MODERATE_MOVEMENT', 'Moderate Movement'),
  highMovement('HIGH_MOVEMENT', 'High Movement'),
  suddenMovement('SUDDEN_MOVEMENT', 'Sudden Movement'),
  unknown('UNKNOWN', 'Unknown');

  const ActivityLevel(this.id, this.displayLabel);
  final String id;
  final String displayLabel;

  /// Backwards-compatible aliases for Phase 3/4 callers.
  static const ActivityLevel low = lowMovement;
  static const ActivityLevel moderate = moderateMovement;
  static const ActivityLevel high = highMovement;

  static ActivityLevel fromId(String? id) {
    final normalized = id?.trim().toUpperCase();
    for (final value in values) {
      if (value.id == normalized) return value;
    }
    return switch (normalized) {
      'LOW' => lowMovement,
      'MODERATE' => moderateMovement,
      'HIGH' => highMovement,
      'SUDDEN' => suddenMovement,
      _ => throw FormatException('Unsupported activity_level value: $id'),
    };
  }
}

enum SafetyEventType {
  possibleFallLikeEvent('POSSIBLE_FALL_LIKE_EVENT', 'Possible Fall-Like Event'),
  unusualInactivity('UNUSUAL_INACTIVITY', 'Unusual Inactivity'),
  routineDeviation('ROUTINE_DEVIATION', 'Routine Deviation'),
  missedCheckIn('MISSED_CHECK_IN', 'Missed Check-in'),
  unansweredWelfarePrompt(
    'UNANSWERED_WELFARE_PROMPT',
    'Unanswered Welfare Prompt',
  ),
  deviceOffline('DEVICE_OFFLINE', 'Device Offline'),
  monitoringUnavailable('MONITORING_UNAVAILABLE', 'Monitoring Unavailable'),
  emergencySos('EMERGENCY_SOS', 'Emergency SOS'),
  welfareCheckAnswered('WELFARE_CHECK_ANSWERED', 'Welfare Check Answered'),
  monitoringPaused('MONITORING_PAUSED', 'Monitoring Paused');

  const SafetyEventType(this.id, this.displayLabel);
  final String id;
  final String displayLabel;

  /// Backwards-compatible aliases preserved for Phase 3–5 callers.
  static const SafetyEventType sosTriggered = emergencySos;
  static const SafetyEventType fallSuspected = possibleFallLikeEvent;
  static const SafetyEventType prolongedInactivity = unusualInactivity;
  static const SafetyEventType welfareCheckMissed = missedCheckIn;

  static SafetyEventType fromId(String? id) {
    final normalized = id?.trim().toUpperCase();
    for (final value in values) {
      if (value.id == normalized) return value;
    }
    return switch (normalized) {
      'SOS_TRIGGERED' => emergencySos,
      'FALL_SUSPECTED' => possibleFallLikeEvent,
      'PROLONGED_INACTIVITY' => unusualInactivity,
      'WELFARE_CHECK_MISSED' => missedCheckIn,
      _ => throw FormatException('Unsupported event_type value: $id'),
    };
  }
}

enum SafetyEventSeverity {
  info('info'),
  low('low'),
  medium('medium'),
  high('high'),
  critical('critical');

  const SafetyEventSeverity(this.id);
  final String id;

  String get uppercaseId => id.toUpperCase();

  static SafetyEventSeverity fromId(String? id) {
    final normalized = id?.trim().toLowerCase();
    for (final value in values) {
      if (value.id == normalized) return value;
    }
    throw FormatException('Unsupported severity value: $id');
  }
}

enum MonitoringState {
  active('active'),
  paused('paused'),
  offline('offline'),
  unavailable('unavailable');

  const MonitoringState(this.id);
  final String id;

  static MonitoringState fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw FormatException('Unsupported monitoring_status value: $id');
  }
}

enum SyncStatus {
  pending('pending'),
  syncing('syncing'),
  synced('synced'),
  failed('failed'),
  deadLetter('dead_letter');

  const SyncStatus(this.id);
  final String id;

  static SyncStatus fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw FormatException('Unsupported sync_status value: $id');
  }
}

enum SyncRecordType {
  sensorReading('sensor_reading'),
  activitySummary('activity_summary'),
  safetyEvent('safety_event'),
  checkIn('check_in');

  const SyncRecordType(this.id);
  final String id;

  static SyncRecordType fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw FormatException('Unsupported sync record_type value: $id');
  }
}
