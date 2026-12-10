import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/app_settings.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/storage/local_storage_service.dart';

/// Persists application settings, onboarding status, and selected role locally.
class SettingsRepository {
  SettingsRepository({required this._storage});

  final LocalStorageService _storage;

  AppSettings loadSettings() {
    return AppSettings(
      hasCompletedOnboarding: _storage.getBool(
        AppConstants.keyOnboardingComplete,
        defaultValue: false,
      ),
      monitoringPaused:
          _storage.readSetting<bool>(AppConstants.keyMonitoringPaused) ?? false,
      soundAlertsEnabled:
          _storage.readSetting<bool>(AppConstants.keySoundAlertsEnabled) ??
          true,
      preferredLanguage:
          _storage.readSetting<String>(AppConstants.keyPreferredLanguage) ??
          'English',
      sleepStartHour:
          _storage.readSetting<int>(AppConstants.keySleepStartHour) ?? 22,
      sleepEndHour:
          _storage.readSetting<int>(AppConstants.keySleepEndHour) ?? 7,
      demoModeEnabled:
          _storage.readSetting<bool>(AppConstants.keyDemoModeEnabled) ?? true,
    );
  }

  Future<void> setOnboardingComplete(bool completed) async {
    await _storage.setBool(AppConstants.keyOnboardingComplete, completed);
  }

  Future<void> setMonitoringPaused(bool paused) async {
    await _storage.writeSetting(AppConstants.keyMonitoringPaused, paused);
  }

  Future<void> setSoundAlertsEnabled(bool enabled) async {
    await _storage.writeSetting(AppConstants.keySoundAlertsEnabled, enabled);
  }

  Future<void> setPreferredLanguage(String language) async {
    await _storage.writeSetting(AppConstants.keyPreferredLanguage, language);
  }

  Future<void> setDemoModeEnabled(bool enabled) async {
    await _storage.writeSetting(AppConstants.keyDemoModeEnabled, enabled);
  }

  UserRole? loadSelectedRole() {
    return UserRole.fromId(
      _storage.readSetting<String>(AppConstants.keySelectedRole),
    );
  }

  Future<void> saveSelectedRole(UserRole? role) async {
    await _storage.writeSetting(AppConstants.keySelectedRole, role?.id);
  }
}
