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
  sosTriggered('sos_triggered'),
  fallSuspected('fall_suspected'),
  prolongedInactivity('prolonged_inactivity'),
  welfareCheckMissed('welfare_check_missed'),
  welfareCheckAnswered('welfare_check_answered'),
  deviceOffline('device_offline'),
  monitoringPaused('monitoring_paused');

  const SafetyEventType(this.id);
  final String id;

  static SafetyEventType fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    throw FormatException('Unsupported event_type value: $id');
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

  static SafetyEventSeverity fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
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
  failed('failed');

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
