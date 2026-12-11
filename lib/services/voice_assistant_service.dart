import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:permission_handler/permission_handler.dart';

/// Recognized spoken user intent from the NightWatch voice welfare assistant.
enum VoiceReplyIntent {
  okay,
  needsHelp,
  callFamily,
  unknown,
}

class VoiceCheckResult {
  const VoiceCheckResult({
    required this.transcript,
    required this.intent,
    required this.language,
  });

  final String transcript;
  final VoiceReplyIntent intent;
  final AppLanguage language;
}

/// Platform boundary for text-to-speech and speech-to-text so tests run cleanly.
abstract class VoiceAssistantGateway {
  Future<bool> requestMicrophonePermission();
  Future<bool> speak(String text, AppLanguage language);
  Future<String> listenForReply(AppLanguage language);
  Future<void> stop();
}

/// Android native TextToSpeech + SpeechRecognizer implementation across en-IN, hi-IN, gu-IN.
class AndroidVoiceAssistantGateway implements VoiceAssistantGateway {
  AndroidVoiceAssistantGateway({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.nightwatch.nightwatch/voice');

  final MethodChannel _channel;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  Future<bool> requestMicrophonePermission() async {
    if (!_isAndroid) return false;
    try {
      final status = await Permission.microphone.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> speak(String text, AppLanguage language) async {
    if (!_isAndroid || text.trim().isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>('speak', {
            'text': text,
            'locale': language.speechLocaleId,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> listenForReply(AppLanguage language) async {
    if (!_isAndroid) return '';
    try {
      final micGranted = await Permission.microphone.isGranted;
      if (!micGranted) {
        final req = await requestMicrophonePermission();
        if (!req) return '';
      }
      return await _channel.invokeMethod<String>('startListening', {
            'locale': language.speechLocaleId,
          }) ??
          '';
    } catch (_) {
      return '';
    }
  }

  @override
  Future<void> stop() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stopVoice');
    } catch (_) {}
  }
}

/// Multilingual (English / Hindi / Gujarati) Voice Assistant replacing silent popup
/// welfare notifications with spoken checks and voice replies.
class VoiceAssistantService {
  VoiceAssistantService({VoiceAssistantGateway? gateway})
    : _gateway = gateway ?? AndroidVoiceAssistantGateway();

  final VoiceAssistantGateway _gateway;

  Future<bool> requestPermission() => _gateway.requestMicrophonePermission();

  Future<bool> speak(String text, AppLanguage language) {
    return _gateway.speak(text, language);
  }

  Future<VoiceCheckResult> askAndListenWelfareCheck(
    AppLanguage language,
  ) async {
    final l10n = NwL10n(language);
    await _gateway.speak(l10n.welfareVoiceQuestion, language);
    final transcript = await _gateway.listenForReply(language);
    final intent = classifySpokenReply(transcript, language);
    return VoiceCheckResult(
      transcript: transcript,
      intent: intent,
      language: language,
    );
  }

  Future<void> stop() => _gateway.stop();

  /// Classifies spoken phrases in English, Hindi (Devanagari & Romanized),
  /// and Gujarati (Gujarati script & Romanized).
  VoiceReplyIntent classifySpokenReply(
    String transcript,
    AppLanguage language,
  ) {
    final text = transcript.trim().toLowerCase();
    if (text.isEmpty) return VoiceReplyIntent.unknown;

    const helpKeywords = [
      // English
      'help',
      'sos',
      'emergency',
      'fall',
      'fell',
      'hurt',
      'not okay',
      'not ok',
      // Hindi (Devanagari + Romanized)
      'मदद',
      'बचाओ',
      'सहायता',
      'गिर',
      'दर्द',
      'नहीं ठीक',
      'ठीक नहीं',
      'madad',
      'bachao',
      'sahayata',
      'theek nahi',
      'thik nahi',
      // Gujarati (Gujarati script + Romanized)
      'મદદ',
      'બચાવો',
      'સહાય',
      'પડી',
      'દુખાવો',
      'ઠીક નથી',
      'મદદ જોઈએ',
      'bachavo',
      'sahay',
      'thik nathi',
      'saru nathi',
    ];

    for (final kw in helpKeywords) {
      if (text.contains(kw)) return VoiceReplyIntent.needsHelp;
    }

    const callFamilyKeywords = [
      // English
      'call family',
      'call my family',
      'call daughter',
      'call son',
      'phone family',
      // Hindi
      'परिवार',
      'कॉल',
      'बेटे',
      'बेटी',
      'pariwar',
      'parivar',
      'ghar call',
      // Gujarati
      'પરિવાર',
      'કૉલ',
      'ફોન',
      'દીકરી',
      'દીકરા',
    ];

    for (final kw in callFamilyKeywords) {
      if (text.contains(kw)) return VoiceReplyIntent.callFamily;
    }

    const okayKeywords = [
      // English
      'okay',
      'ok',
      'fine',
      'good',
      'yes',
      'alright',
      'safe',
      'i am ok',
      'i\'m ok',
      // Hindi (Devanagari + Romanized)
      'ठीक',
      'हाँ',
      'हां',
      'अच्छा',
      'सही',
      'सुरक्षित',
      'thik',
      'theek',
      'haan',
      'ha ',
      'accha',
      'achha',
      // Gujarati (Gujarati script + Romanized)
      'ઠીક',
      'સારું',
      'હા',
      'સુરક્ષિત',
      'saru',
      'sarun',
    ];

    for (final kw in okayKeywords) {
      if (text.contains(kw) || text == 'ha') return VoiceReplyIntent.okay;
    }

    return VoiceReplyIntent.unknown;
  }
}
