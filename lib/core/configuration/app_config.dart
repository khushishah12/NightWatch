/// Environment and feature configuration for NightWatch.
///
/// AWS cloud synchronization is intentionally disabled in Phase 1.
class AppConfig {
  const AppConfig({
    required this.environmentName,
    required this.enableDemoMode,
    required this.enableCloudSync,
    required this.localNotificationChannelId,
    required this.localNotificationChannelName,
  });

  final String environmentName;
  final bool enableDemoMode;
  final bool enableCloudSync;
  final String localNotificationChannelId;
  final String localNotificationChannelName;

  static const AppConfig development = AppConfig(
    environmentName: 'development',
    enableDemoMode: true,
    enableCloudSync: false,
    localNotificationChannelId: 'nightwatch_welfare_alerts',
    localNotificationChannelName: 'NightWatch Safety & Welfare Alerts',
  );
}
