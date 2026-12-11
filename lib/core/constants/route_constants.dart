/// Route paths and route names used by GoRouter across Phase 2 screens.
abstract final class RoutePaths {
  // Common & Auth
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String permissions = '/permissions';
  static const String roleSelection = '/role-selection';
  static const String settings = '/settings';

  // Shared Status / Connectivity & Developer Screens
  static const String offlineStatus = '/status/offline';
  static const String developerDataExport = '/developer/data-export';
  static const String developerSensorDiagnostics =
      '/developer/sensor-diagnostics';

  // Elderly Role Routes
  static const String elderlyProfileSetup = '/elderly/profile-setup';
  static const String elderlyDashboard = '/elderly/dashboard';
  static const String elderlyDailyCheckIn = '/elderly/daily-checkin';
  static const String elderlyWelfareCheck = '/elderly/welfare-check';
  static const String elderlySos = '/elderly/sos';
  static const String elderlyEmergencyContacts = '/elderly/emergency-contacts';
  static const String elderlyActivity = '/elderly/activity';
  static const String elderlyFamily = '/elderly/family';
  static const String elderlyConnectionApproval =
      '/elderly/connection-approval';
  static const String elderlySettings = '/elderly/settings';
  static const String elderlyMonitoringStatus = '/elderly/monitoring-status';
  static const String elderlyMonitoringPaused = '/elderly/monitoring-paused';
  static const String elderlyWinterShield = '/elderly/wintershield';
  static const String elderlyWinterCheckIn = '/elderly/winter-checkin';
  static const String elderlyReminderAlarm = '/elderly/reminder-alarm';
  static const String elderlyAlerts = '/elderly/alerts';

  // Caregiver / Family Role Routes
  static const String caregiverProfileSetup = '/caregiver/profile-setup';
  static const String caregiverDashboard = '/caregiver/dashboard';
  static const String caregiverAddLovedOne = '/caregiver/add-loved-one';
  static const String caregiverConnectionStatus =
      '/caregiver/connection-status';
  static const String caregiverLovedOnes = '/caregiver/loved-ones';
  static const String caregiverLovedOneDetails = '/caregiver/loved-one-details';
  static const String caregiverActivityHistory = '/caregiver/activity-history';
  static const String caregiverAlerts = '/caregiver/alerts';
  static const String caregiverIncidentDetails = '/caregiver/incident-details';
  static const String caregiverSettings = '/caregiver/settings';
  static const String caregiverNotificationSettings =
      '/caregiver/notification-settings';
  static const String caregiverWinterOverview = '/caregiver/wintershield';
}

/// Named route identifiers for type-safe navigation.
abstract final class RouteNames {
  static const String splash = 'splash';
  static const String onboarding = 'onboarding';
  static const String login = 'login';
  static const String register = 'register';
  static const String forgotPassword = 'forgotPassword';
  static const String permissions = 'permissions';
  static const String roleSelection = 'roleSelection';
  static const String settings = 'settings';
  static const String offlineStatus = 'offlineStatus';
  static const String developerDataExport = 'developerDataExport';
  static const String developerSensorDiagnostics = 'developerSensorDiagnostics';

  static const String elderlyProfileSetup = 'elderlyProfileSetup';
  static const String elderlyDashboard = 'elderlyDashboard';
  static const String elderlyDailyCheckIn = 'elderlyDailyCheckIn';
  static const String elderlyWelfareCheck = 'elderlyWelfareCheck';
  static const String elderlySos = 'elderlySos';
  static const String elderlyEmergencyContacts = 'elderlyEmergencyContacts';
  static const String elderlyActivity = 'elderlyActivity';
  static const String elderlyFamily = 'elderlyFamily';
  static const String elderlyConnectionApproval = 'elderlyConnectionApproval';
  static const String elderlySettings = 'elderlySettings';
  static const String elderlyMonitoringStatus = 'elderlyMonitoringStatus';
  static const String elderlyMonitoringPaused = 'elderlyMonitoringPaused';
  static const String elderlyWinterShield = 'elderlyWinterShield';
  static const String elderlyWinterCheckIn = 'elderlyWinterCheckIn';
  static const String elderlyReminderAlarm = 'elderlyReminderAlarm';
  static const String elderlyAlerts = 'elderlyAlerts';

  static const String caregiverProfileSetup = 'caregiverProfileSetup';
  static const String caregiverDashboard = 'caregiverDashboard';
  static const String caregiverAddLovedOne = 'caregiverAddLovedOne';
  static const String caregiverConnectionStatus = 'caregiverConnectionStatus';
  static const String caregiverLovedOnes = 'caregiverLovedOnes';
  static const String caregiverLovedOneDetails = 'caregiverLovedOneDetails';
  static const String caregiverActivityHistory = 'caregiverActivityHistory';
  static const String caregiverAlerts = 'caregiverAlerts';
  static const String caregiverIncidentDetails = 'caregiverIncidentDetails';
  static const String caregiverSettings = 'caregiverSettings';
  static const String caregiverNotificationSettings =
      'caregiverNotificationSettings';
  static const String caregiverWinterOverview = 'caregiverWinterOverview';
}
