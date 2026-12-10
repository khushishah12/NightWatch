import 'dart:convert';

import 'package:nightwatch/core/configuration/sensor_config.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/app_settings.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/routine_models.dart';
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

  SensorConfig loadSensorConfig() {
    final sampling = _storage.readSetting<int>(
          AppConstants.keySensorSamplingIntervalMs,
        ) ??
        200;
    final aggregation = _storage.readSetting<int>(
          AppConstants.keySensorAggregationIntervalSec,
        ) ??
        30;
    final maxBatch = _storage.readSetting<int>(
          AppConstants.keySensorMaxBatchSize,
        ) ??
        50;
    final enabled = _storage.getBool(
      AppConstants.keySensorCollectionEnabled,
      defaultValue: true,
    );

    return SensorConfig(
      samplingIntervalMs: sampling.clamp(20, 60000),
      aggregationIntervalSeconds: aggregation.clamp(5, 3600),
      maxReadingsPerBatch: maxBatch.clamp(1, 500),
      sensorCollectionEnabled: enabled,
    );
  }

  Future<void> saveSensorConfig(SensorConfig config) async {
    await _storage.writeSetting(
      AppConstants.keySensorSamplingIntervalMs,
      config.samplingIntervalMs,
    );
    await _storage.writeSetting(
      AppConstants.keySensorAggregationIntervalSec,
      config.aggregationIntervalSeconds,
    );
    await _storage.writeSetting(
      AppConstants.keySensorMaxBatchSize,
      config.maxReadingsPerBatch,
    );
    await _storage.setBool(
      AppConstants.keySensorCollectionEnabled,
      config.sensorCollectionEnabled,
    );
  }

  RoutineConfigModel loadRoutineConfig() {
    final raw = _storage.readSetting<String>(AppConstants.keyRoutineConfigJson);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = ModelValidation.coerceMap(jsonDecode(raw));
        return RoutineConfigModel.fromJson(decoded);
      } catch (_) {
        // Fallback safely to defaults if malformed.
      }
    }
    return RoutineConfigModel(
      sleepHour:
          _storage.readSetting<int>(AppConstants.keySleepStartHour) ?? 22,
      wakeHour: _storage.readSetting<int>(AppConstants.keySleepEndHour) ?? 7,
    );
  }

  Future<void> saveRoutineConfig(RoutineConfigModel config) async {
    await _storage.writeSetting(
      AppConstants.keyRoutineConfigJson,
      jsonEncode(config.toJson()),
    );
    await _storage.writeSetting(AppConstants.keySleepStartHour, config.sleepHour);
    await _storage.writeSetting(AppConstants.keySleepEndHour, config.wakeHour);
  }
}
