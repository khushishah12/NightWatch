import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/models/app_settings.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(storage: ref.watch(localStorageServiceProvider));
});

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(settingsRepositoryProvider).loadSettings();
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(hasCompletedOnboarding: true);
    await ref.read(settingsRepositoryProvider).setOnboardingComplete(true);
  }

  Future<void> toggleMonitoringPaused() async {
    final next = !state.monitoringPaused;
    state = state.copyWith(monitoringPaused: next);
    await ref.read(settingsRepositoryProvider).setMonitoringPaused(next);
  }

  Future<void> setSoundAlertsEnabled(bool enabled) async {
    state = state.copyWith(soundAlertsEnabled: enabled);
    await ref.read(settingsRepositoryProvider).setSoundAlertsEnabled(enabled);
  }

  Future<void> setPreferredLanguage(String language) async {
    state = state.copyWith(preferredLanguage: language);
    await ref.read(settingsRepositoryProvider).setPreferredLanguage(language);
  }

  Future<void> setDemoModeEnabled(bool enabled) async {
    state = state.copyWith(demoModeEnabled: enabled);
    await ref.read(settingsRepositoryProvider).setDemoModeEnabled(enabled);
  }
}

final appSettingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
