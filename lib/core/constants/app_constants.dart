/// Global application constants for NightWatch.
abstract final class AppConstants {
  static const String appName = 'NightWatch';
  static const String appTagline = 'A little more peace of mind, every day.';
  static const String splashLoadingLabel = 'Preparing your safety companion';
  static const String privacyDisclaimer =
      'No extra hardware or cameras required. You can switch or adjust permissions anytime in Settings.';
  static const String activityDisclaimer =
      'Status reflects recent smartphone activity and check-ins, not a medical assessment.';

  // Storage keys and box names
  static const String settingsBoxName = 'nightwatch_settings';
  static const String sessionBoxName = 'nightwatch_session';
  static const String profilesBoxName = 'nightwatch_profiles';
  static const String sensorReadingsBoxName = 'nightwatch_sensor_readings';
  static const String activitySummariesBoxName = 'nightwatch_activity_summaries';
  static const String safetyEventsBoxName = 'nightwatch_safety_events';
  static const String notificationsBoxName = 'nightwatch_notifications';
  static const String checkInsBoxName = 'nightwatch_check_ins';
  static const String syncQueueBoxName = 'nightwatch_sync_queue';
  static const String statusBoxName = 'nightwatch_status';

  // Payload & telemetry schema defaults
  static const String monitoringPayloadSchemaVersion = '1.0';
  static const String defaultTimezone = 'Asia/Kolkata';
  static const int maxCachedSensorReadings = 5000;

  // India national emergency helplines
  static const String indiaEmergencyNumber = '112';
  static const String indiaAmbulanceNumber = '108';
  static const String indiaElderLineNumber = '14567';

  // Supported display & voice assistant languages
  static const List<String> supportedLanguages = [
    'English',
    'Hindi',
    'Gujarati',
  ];

  static const String keyOnboardingComplete = 'onboarding_complete';
  static const String keySelectedRole = 'selected_role';
  static const String keyCurrentUserJson = 'current_user_json';
  static const String keyRememberMe = 'remember_me';
  static const String keyIsFreshAccount = 'is_fresh_account';
  static const String keyMonitoringPaused = 'monitoring_paused';
  static const String keySoundAlertsEnabled = 'sound_alerts_enabled';
  static const String keyPreferredLanguage = 'preferred_language';
  static const String keySleepStartHour = 'sleep_start_hour';
  static const String keySleepEndHour = 'sleep_end_hour';
  static const String keyDemoModeEnabled = 'demo_mode_enabled';
  static const String keySensorSamplingIntervalMs =
      'sensor_sampling_interval_ms';
  static const String keySensorAggregationIntervalSec =
      'sensor_aggregation_interval_sec';
  static const String keySensorMaxBatchSize = 'sensor_max_batch_size';
  static const String keySensorCollectionEnabled = 'sensor_collection_enabled';
  static const String keyRoutineConfigJson = 'routine_config_json';

  // Background monitoring & foreground service notification constants
  static const String foregroundNotificationChannelId =
      'nightwatch_monitoring_foreground';
  static const String foregroundNotificationChannelName =
      'NightWatch Safety Monitoring';
  static const int foregroundNotificationId = 4101;
  static const int bootRecoveryNotificationId = 4102;
}
