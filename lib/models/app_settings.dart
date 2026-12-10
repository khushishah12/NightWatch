/// Application-level user preferences and monitoring settings.
class AppSettings {
  const AppSettings({
    this.hasCompletedOnboarding = false,
    this.monitoringPaused = false,
    this.soundAlertsEnabled = true,
    this.preferredLanguage = 'English',
    this.sleepStartHour = 22,
    this.sleepEndHour = 7,
    this.demoModeEnabled = true,
  });

  final bool hasCompletedOnboarding;
  final bool monitoringPaused;
  final bool soundAlertsEnabled;
  final String preferredLanguage;
  final int sleepStartHour;
  final int sleepEndHour;
  final bool demoModeEnabled;

  AppSettings copyWith({
    bool? hasCompletedOnboarding,
    bool? monitoringPaused,
    bool? soundAlertsEnabled,
    String? preferredLanguage,
    int? sleepStartHour,
    int? sleepEndHour,
    bool? demoModeEnabled,
  }) {
    return AppSettings(
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      monitoringPaused: monitoringPaused ?? this.monitoringPaused,
      soundAlertsEnabled: soundAlertsEnabled ?? this.soundAlertsEnabled,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      sleepStartHour: sleepStartHour ?? this.sleepStartHour,
      sleepEndHour: sleepEndHour ?? this.sleepEndHour,
      demoModeEnabled: demoModeEnabled ?? this.demoModeEnabled,
    );
  }
}
