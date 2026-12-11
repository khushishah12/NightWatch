import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';

final voiceAssistantGatewayProvider = Provider<VoiceAssistantGateway>((ref) {
  return AndroidVoiceAssistantGateway();
});

final voiceAssistantServiceProvider = Provider<VoiceAssistantService>((ref) {
  return VoiceAssistantService(
    gateway: ref.watch(voiceAssistantGatewayProvider),
  );
});

final currentLanguageProvider = Provider<AppLanguage>((ref) {
  final pref = ref.watch(appSettingsProvider).preferredLanguage;
  return AppLanguage.fromPreference(pref);
});

final l10nProvider = Provider<NwL10n>((ref) {
  return NwL10n(ref.watch(currentLanguageProvider));
});
