import 'package:nightwatch/models/ui_models.dart';

enum VoiceCommandType {
  callContact,
  addFamilyMember,
  addMedicineReminder,
  confirmOkay,
  triggerSos,
  openWinterShield,
  openRoutine,
  unknown,
}

class ParsedVoiceCommand {
  const ParsedVoiceCommand({
    required this.type,
    required this.rawTranscript,
    this.targetQuery,
    this.matchedContact,
    this.extractedName,
    this.extractedRelation,
    this.extractedPhone,
    this.reminderTitle,
    this.reminderHour,
    this.reminderMinute,
  });

  final VoiceCommandType type;
  final String rawTranscript;
  final String? targetQuery;
  final EmergencyContactItem? matchedContact;
  final String? extractedName;
  final String? extractedRelation;
  final String? extractedPhone;
  final String? reminderTitle;
  final int? reminderHour;
  final int? reminderMinute;
}

/// Parses & executes natural-language Elderly Voice Assistant commands across
/// English, Hindi (Roman/Devanagari), and Gujarati (Roman/Gujarati).
class VoiceCommandService {
  const VoiceCommandService();

  static final RegExp _phoneRegex = RegExp(r'(\+?\d[\d\s-]{7,14}\d)');
  static final RegExp _timeRegex = RegExp(
    r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?\b',
    caseSensitive: false,
  );

  bool isConfirmationYes(String transcript) {
    final t = transcript.trim().toLowerCase();
    if (t.isEmpty) return false;
    const yesWords = [
      'yes',
      'yeah',
      'yep',
      'confirm',
      'sure',
      'go ahead',
      'call now',
      'haan',
      'ha',
      'हाँ',
      'हां',
      'ठीक है',
      'હા',
      'કરો',
    ];
    return yesWords.any((w) => t == w || t.contains(w));
  }

  bool isConfirmationNo(String transcript) {
    final t = transcript.trim().toLowerCase();
    if (t.isEmpty) return false;
    const noWords = [
      'no',
      'nope',
      'cancel',
      'stop',
      'nahi',
      'mat karo',
      'नहीं',
      'ना',
      'ના',
      'રદ',
    ];
    return noWords.any((w) => t == w || t.contains(w));
  }

  ParsedVoiceCommand parseCommand(
    String transcript, {
    required List<EmergencyContactItem> emergencyContacts,
    required List<FamilyConnectionItem> familyConnections,
  }) {
    final raw = transcript.trim();
    final lower = raw.toLowerCase();
    if (raw.isEmpty) {
      return ParsedVoiceCommand(type: VoiceCommandType.unknown, rawTranscript: raw);
    }

    // 1. Add family member intent
    if (lower.contains('add family') ||
        lower.contains('add a family') ||
        lower.contains('add contact') ||
        lower.contains('family member') && lower.contains('add') ||
        lower.contains('परिवार') && (lower.contains('जोड़') || lower.contains('add')) ||
        lower.contains('પરિવાર') && (lower.contains('ઉમેર') || lower.contains('add'))) {
      final phoneMatch = _phoneRegex.firstMatch(raw);
      final phone = phoneMatch?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').trim();
      final relation = _extractRelation(lower);

      // Extract name by stripping command keywords, phone, and relation words
      var cleaned = raw;
      if (phoneMatch != null) {
        cleaned = cleaned.replaceFirst(phoneMatch.group(0)!, ' ');
      }
      cleaned = cleaned
          .replaceAll(
            RegExp(
              r'\b(i want to|please|can you|add a|add|family member|family|member|contact|to the app|in the app|named|name is|as my|as|with phone|phone|number|is)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(
            RegExp(
              r'\b(son|daughter|spouse|husband|wife|brother|sister|caregiver|doctor)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      return ParsedVoiceCommand(
        type: VoiceCommandType.addFamilyMember,
        rawTranscript: raw,
        extractedName: cleaned.isEmpty ? null : _titleCase(cleaned),
        extractedRelation: relation,
        extractedPhone: phone,
      );
    }

    // 2. Call someone / phone contact intent
    if (lower.contains('call') ||
        lower.contains('phone') ||
        lower.contains('dial') ||
        lower.contains('कॉल') ||
        lower.contains('फ़ोन') ||
        lower.contains('ફોન') ||
        lower.contains('કૉલ')) {
      final query = raw
          .replaceAll(
            RegExp(
              r'\b(i want to|please|can you|call|phone|dial|ring|to|my)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      final matched = matchContact(
        query: query.isEmpty ? lower : query,
        emergencyContacts: emergencyContacts,
        familyConnections: familyConnections,
      );

      return ParsedVoiceCommand(
        type: VoiceCommandType.callContact,
        rawTranscript: raw,
        targetQuery: query,
        matchedContact: matched,
      );
    }

    // 3. Medicine / Reminder creation
    if (lower.contains('medicine') ||
        lower.contains('reminder') ||
        lower.contains('remind me') ||
        lower.contains('दवा') ||
        lower.contains('દવા')) {
      final timeMatch = _timeRegex.firstMatch(lower);
      int hour = 9;
      int minute = 0;
      if (timeMatch != null) {
        final rawH = int.tryParse(timeMatch.group(1) ?? '') ?? 9;
        final rawM = int.tryParse(timeMatch.group(2) ?? '0') ?? 0;
        final mer = (timeMatch.group(3) ?? '').toLowerCase();
        hour = rawH.clamp(0, 23);
        if (mer.startsWith('p') && hour < 12) hour += 12;
        if (mer.startsWith('a') && hour == 12) hour = 0;
        minute = rawM.clamp(0, 59);
      }
      var title = raw;
      if (timeMatch != null) {
        title = title.replaceFirst(timeMatch.group(0)!, ' ');
      }
      title = title
          .replaceAll(
            RegExp(
              r'\b(i want to|please|add|set|a|medicine|reminder|remind me to|take|at|for)\b',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      return ParsedVoiceCommand(
        type: VoiceCommandType.addMedicineReminder,
        rawTranscript: raw,
        reminderTitle: title.isEmpty ? 'Medicine Dose' : _titleCase(title),
        reminderHour: hour,
        reminderMinute: minute,
      );
    }

    // 4. Emergency / SOS
    if (lower.contains('sos') ||
        lower.contains('emergency') ||
        lower.contains('help') ||
        lower.contains('मदद') ||
        lower.contains('બચાવો')) {
      return ParsedVoiceCommand(
        type: VoiceCommandType.triggerSos,
        rawTranscript: raw,
      );
    }

    // 5. Winter / Weather check
    if (lower.contains('winter') ||
        lower.contains('weather') ||
        lower.contains('cold') ||
        lower.contains('मौसम') ||
        lower.contains('હવામાન')) {
      return ParsedVoiceCommand(
        type: VoiceCommandType.openWinterShield,
        rawTranscript: raw,
      );
    }

    // 6. Routine / Activity check
    if (lower.contains('routine') || lower.contains('activity')) {
      return ParsedVoiceCommand(
        type: VoiceCommandType.openRoutine,
        rawTranscript: raw,
      );
    }

    // 7. I'm okay confirmation
    if (lower.contains('okay') ||
        lower.contains('i am ok') ||
        lower.contains('fine') ||
        lower.contains('ठीक') ||
        lower.contains('સારું')) {
      return ParsedVoiceCommand(
        type: VoiceCommandType.confirmOkay,
        rawTranscript: raw,
      );
    }

    return ParsedVoiceCommand(type: VoiceCommandType.unknown, rawTranscript: raw);
  }

  /// Matches spoken name, relationship ("son", "daughter"), or generic "someone"
  /// against saved [emergencyContacts] (falling back to primary contact).
  EmergencyContactItem? matchContact({
    required String query,
    required List<EmergencyContactItem> emergencyContacts,
    required List<FamilyConnectionItem> familyConnections,
  }) {
    if (emergencyContacts.isEmpty) return null;
    final q = query.trim().toLowerCase();
    if (q.isEmpty || q == 'someone' || q == 'anyone' || q == 'family') {
      return emergencyContacts.first;
    }

    // Exact or partial name match first
    for (final c in emergencyContacts) {
      final n = c.name.toLowerCase();
      final r = c.relationship.toLowerCase();
      if (n.contains(q) || q.contains(n.split(' ').first)) {
        return c;
      }
      if (r.contains(q) || q.contains(r)) {
        return c;
      }
    }

    // Match via family connections name/relationship -> link to emergency contact
    for (final fc in familyConnections) {
      if (fc.name.toLowerCase().contains(q) ||
          fc.relationship.toLowerCase().contains(q)) {
        for (final ec in emergencyContacts) {
          if (ec.name.toLowerCase() == fc.name.toLowerCase()) {
            return ec;
          }
        }
      }
    }

    return emergencyContacts.first;
  }

  String _extractRelation(String lower) {
    if (lower.contains('daughter')) return 'Daughter';
    if (lower.contains('son')) return 'Son';
    if (lower.contains('wife') || lower.contains('husband') || lower.contains('spouse')) {
      return 'Spouse';
    }
    if (lower.contains('sister')) return 'Sister';
    if (lower.contains('brother')) return 'Brother';
    if (lower.contains('doctor')) return 'Doctor';
    return 'Family Member';
  }

  String _titleCase(String input) {
    return input
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}
