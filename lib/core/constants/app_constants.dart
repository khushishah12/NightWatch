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

  static const String keyOnboardingComplete = 'onboarding_complete';
  static const String keySelectedRole = 'selected_role';
  static const String keyCurrentUserJson = 'current_user_json';
  static const String keyRememberMe = 'remember_me';
  static const String keyMonitoringPaused = 'monitoring_paused';
  static const String keySoundAlertsEnabled = 'sound_alerts_enabled';
  static const String keyPreferredLanguage = 'preferred_language';
  static const String keySleepStartHour = 'sleep_start_hour';
  static const String keySleepEndHour = 'sleep_end_hour';
  static const String keyDemoModeEnabled = 'demo_mode_enabled';
}
