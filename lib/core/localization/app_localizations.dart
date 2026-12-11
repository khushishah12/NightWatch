/// Supported NightWatch UI and Voice Assistant languages (India-first).
enum AppLanguage {
  english('en', 'English', 'English', 'en-IN'),
  hindi('hi', 'Hindi', 'हिन्दी (Hindi)', 'hi-IN'),
  gujarati('gu', 'Gujarati', 'ગુજરાતી (Gujarati)', 'gu-IN');

  const AppLanguage(
    this.code,
    this.storageValue,
    this.displayLabel,
    this.speechLocaleId,
  );

  final String code;
  final String storageValue;
  final String displayLabel;
  final String speechLocaleId;

  static AppLanguage fromPreference(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    if (normalized.contains('hindi') ||
        normalized.contains('हिन्दी') ||
        normalized == 'hi' ||
        normalized == 'hi-in') {
      return AppLanguage.hindi;
    }
    if (normalized.contains('gujarati') ||
        normalized.contains('ગુજરાતી') ||
        normalized == 'gu' ||
        normalized == 'gu-in') {
      return AppLanguage.gujarati;
    }
    return AppLanguage.english;
  }
}

/// Centralized EN / HI / GU UI strings and voice assistant scripts.
class NwL10n {
  const NwL10n(this.language);

  final AppLanguage language;

  static NwL10n of(String? preferredLanguage) {
    return NwL10n(AppLanguage.fromPreference(preferredLanguage));
  }

  String _pick({
    required String en,
    required String hi,
    required String gu,
  }) {
    return switch (language) {
      AppLanguage.english => en,
      AppLanguage.hindi => hi,
      AppLanguage.gujarati => gu,
    };
  }

  String get chooseLanguageTitle => _pick(
    en: 'Choose Display & Voice Language',
    hi: 'प्रदर्शन और आवाज़ की भाषा चुनें',
    gu: 'ડિસ્પ્લે અને વૉઇસ ભાષા પસંદ કરો',
  );

  String get chooseLanguageSubtitle => _pick(
    en: 'NightWatch shows screens and speaks/understands voice check-ins in your confirmed language.',
    hi: 'NightWatch आपकी चुनी हुई भाषा में स्क्रीन दिखाएगा और आवाज़ से बात व समझ करेगा।',
    gu: 'NightWatch તમારી પસંદ કરેલી ભાષામાં સ્ક્રીન બતાવશે અને વૉઇસ દ્વારા વાત અને સમજ કરશે.',
  );

  String get onboardingTitle => _pick(
    en: 'How NightWatch protects you',
    hi: 'NightWatch आपकी सुरक्षा कैसे करता है',
    gu: 'NightWatch તમારી સુરક્ષા કેવી રીતે કરે છે',
  );

  String get backgroundSensorTitle => _pick(
    en: 'Keep Sensor Recording in Background',
    hi: 'बैकग्राउंड में सेंसर रिकॉर्डिंग चालू रखें',
    gu: 'બેકગ્રાઉન્ડમાં સેન્સર રેકોર્ડિંગ ચાલુ રાખો',
  );

  String get backgroundSensorBody => _pick(
    en: 'Allow Motion, Notifications, Microphone (for Voice Check-ins), and Battery Exemption so monitoring keeps working even when the screen is off.',
    hi: 'गतिविधि, सूचनाएं, माइक्रोफ़ोन (आवाज़ जांच के लिए) और बैटरी छूट की अनुमति दें ताकि स्क्रीन बंद होने पर भी निगरानी जारी रहे।',
    gu: 'મોશન, નોટિફિકેશન, માઇક્રોફોન (વૉઇસ ચેક-ઇન માટે) અને બેટરી છૂટની પરવાનગી આપો જેથી સ્ક્રીન બંધ હોય ત્યારે પણ દેખરેખ ચાલુ રહે.',
  );

  String get addFamilyPromptTitle => _pick(
    en: 'Add Your Family Members & Primary Contact',
    hi: 'अपने परिवार के सदस्य और मुख्य संपर्क जोड़ें',
    gu: 'તમારા પરિવારના સભ્યો અને મુખ્ય સંપર્ક ઉમેરો',
  );

  String get addFamilyPromptSubtitle => _pick(
    en: 'New accounts start clean with no sample contacts. Add trusted Indian family contacts (+91) and set medicine/daily reminders now.',
    hi: 'नए खाते में कोई डेमो संपर्क नहीं होता। अभी अपने विश्वसनीय परिवार के सदस्यों (+91) को जोड़ें और दवा/दैनिक रिमाइंडर सेट करें।',
    gu: 'નવા ખાતામાં કોઈ ડેમો સંપર્ક હોતો નથી. હમણાં જ તમારા વિશ્વસનીય પરિવારના સભ્યો (+91) ઉમેરો અને દવા/દૈનિક રિમાઇન્ડર સેટ કરો.',
  );

  String get welfareVoiceQuestion => _pick(
    en: 'Just checking in! Are you okay?',
    hi: 'बस हालचाल पूछ रहे हैं! क्या आप ठीक हैं?',
    gu: 'બસ પૂછી રહ્યા છીએ! શું તમે ઠીક છો?',
  );

  String get welfareVoiceInstruction => _pick(
    en: 'Speak now: say "I am okay", "I need help", or "Call my family".',
    hi: 'अभी बोलें: कहें "मैं ठीक हूँ", "मदद चाहिए", या "परिवार को कॉल करें"।',
    gu: 'હવે બોલો: કહો "હું ઠીક છું", "મદદ જોઈએ છે", અથવા "પરિવારને કૉલ કરો".',
  );

  String get imOkayLabel => _pick(
    en: 'I\'m Okay',
    hi: 'मैं ठीक हूँ',
    gu: 'હું ઠીક છું',
  );

  String get needHelpLabel => _pick(
    en: 'I Need Help',
    hi: 'मुझे मदद चाहिए',
    gu: 'મને મદદ જોઈએ છે',
  );

  String get callFamilyLabel => _pick(
    en: 'Call My Family',
    hi: 'परिवार को कॉल करें',
    gu: 'પરિવારને કૉલ કરો',
  );

  String get listeningStatus => _pick(
    en: 'Listening for your voice reply...',
    hi: 'आपकी आवाज़ सुन रहे हैं...',
    gu: 'તમારો વૉઇસ જવાબ સાંભળી રહ્યા છીએ...',
  );

  String get confirmedOkayVoice => _pick(
    en: 'Thank you, glad you are safe. No family alert was sent.',
    hi: 'धन्यवाद, जानकर अच्छा लगा कि आप सुरक्षित हैं। कोई अलर्ट नहीं भेजा गया।',
    gu: 'આભાર, જાણીને આનંદ થયો કે તમે સુરક્ષિત છો. કોઈ એલર્ટ મોકલવામાં આવ્યો નથી.',
  );

  String get remindersHeading => _pick(
    en: 'Medicine & Daily Reminders',
    hi: 'दवा और दैनिक रिमाइंडर',
    gu: 'દવા અને દૈનિક રિમાઇન્ડર',
  );

  String reminderSpokenAnnouncement(String title, String? notes) {
    final extra = (notes != null && notes.trim().isNotEmpty) ? ' $notes.' : '';
    return _pick(
      en: 'Reminder: $title.$extra',
      hi: 'रिमाइंडर: $title.$extra',
      gu: 'રિમાઇન્ડર: $title.$extra',
    );
  }

  String get imOkayQuickAction => _pick(
    en: 'I\'m Okay',
    hi: 'मैं ठीक हूँ',
    gu: 'હું ઠીક છું',
  );

  String get sosQuickAction => _pick(
    en: 'Emergency SOS',
    hi: 'आपातकालीन SOS',
    gu: 'ઇમરજન્સી SOS',
  );

  String get indiaHelplinesTitle => _pick(
    en: 'India Emergency Helplines',
    hi: 'भारतीय आपातकालीन हेल्पलाइन',
    gu: 'ભારતીય ઇમરજન્સી હેલ્પલાઇન',
  );

  String get winterShieldTitle => _pick(
    en: 'WinterShield Protection',
    hi: 'WinterShield सर्दी सुरक्षा',
    gu: 'WinterShield શિયાળુ સુરક્ષા',
  );

  String get winterCheckInAction => _pick(
    en: 'Winter Wellness Check-in',
    hi: 'सर्दी स्वास्थ्य चेक-इन',
    gu: 'શિયાળુ સ્વાસ્થ્ય ચેક-ઇન',
  );

  String get winterWarmQuestion => _pick(
    en: 'Are you feeling warm enough?',
    hi: 'क्या आपको पर्याप्त गर्माहट महसूस हो रही है?',
    gu: 'શું તમને પૂરતી ગરમી લાગી રહી છે?',
  );

  String get winterDrinkQuestion => _pick(
    en: 'Have you had something warm to drink?',
    hi: 'क्या आपने कोई गर्म पेय लिया है?',
    gu: 'શું તમે કંઈક ગરમ પીધું છે?',
  );

  String get winterFoodQuestion => _pick(
    en: 'Have you eaten properly today?',
    hi: 'क्या आपने आज ठीक से भोजन किया है?',
    gu: 'શું તમે આજે બરાબર જમ્યા છો?',
  );

  String get winterOkayQuestion => _pick(
    en: 'Are you feeling okay?',
    hi: 'क्या आप ठीक महसूस कर रहे हैं?',
    gu: 'શું તમને સારું લાગે છે?',
  );

  String get winterAssistanceQuestion => _pick(
    en: 'Do you need assistance?',
    hi: 'क्या आपको मदद चाहिए?',
    gu: 'શું તમને મદદની જરૂર છે?',
  );
}
