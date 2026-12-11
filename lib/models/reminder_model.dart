import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Categories of elderly reminders created by a primary family contact or user.
enum ReminderCategory {
  medicine('medicine', 'Medicine'),
  hydration('hydration', 'Water / Hydration'),
  meal('meal', 'Meal'),
  checkIn('check_in', 'Safety Check-in'),
  other('other', 'Other Reminder');

  const ReminderCategory(this.id, this.label);
  final String id;
  final String label;

  static ReminderCategory fromId(String? id) {
    final normalized = id?.trim().toLowerCase();
    for (final cat in values) {
      if (cat.id == normalized) return cat;
    }
    return ReminderCategory.other;
  }
}

/// Persisted medicine or routine reminder configured by the primary family contact
/// or elderly user during onboarding / setup.
class ReminderModel {
  const ReminderModel({
    required this.reminderId,
    required this.elderlyUserId,
    required this.title,
    this.category = ReminderCategory.medicine,
    this.notes,
    required this.hour,
    required this.minute,
    this.daysOfWeek = const [1, 2, 3, 4, 5, 6, 7],
    this.snoozedUntil,
    this.createdByContactName = 'Primary Family Contact',
    this.voiceAnnouncementEnabled = true,
    this.enabled = true,
    this.lastTriggeredDateKey,
    this.lastAcknowledgedAt,
    required this.createdAt,
  });

  factory ReminderModel.create({
    String? reminderId,
    required String elderlyUserId,
    required String title,
    ReminderCategory category = ReminderCategory.medicine,
    String? notes,
    required int hour,
    required int minute,
    List<int> daysOfWeek = const [1, 2, 3, 4, 5, 6, 7],
    String createdByContactName = 'Primary Family Contact',
    bool voiceAnnouncementEnabled = true,
    bool enabled = true,
    DateTime? createdAt,
  }) {
    final normalizedDays = daysOfWeek
        .where((d) => d >= 1 && d <= 7)
        .toSet()
        .toList()
      ..sort();
    return ReminderModel(
      reminderId: ModelValidation.ensureUniqueId(reminderId),
      elderlyUserId: ModelValidation.assertNonEmpty(
        elderlyUserId,
        'elderly_user_id',
      ),
      title: ModelValidation.assertNonEmpty(title, 'title'),
      category: category,
      notes: notes?.trim(),
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
      daysOfWeek: normalizedDays.isEmpty
          ? const [1, 2, 3, 4, 5, 6, 7]
          : normalizedDays,
      createdByContactName: createdByContactName.trim().isEmpty
          ? 'Primary Family Contact'
          : createdByContactName.trim(),
      voiceAnnouncementEnabled: voiceAnnouncementEnabled,
      enabled: enabled,
      createdAt: (createdAt ?? DateTime.now()).toUtc(),
    );
  }

  final String reminderId;
  final String elderlyUserId;
  final String title;
  final ReminderCategory category;
  final String? notes;
  final int hour;
  final int minute;
  /// ISO weekday numbers: 1=Monday .. 7=Sunday.
  final List<int> daysOfWeek;
  final DateTime? snoozedUntil;
  final String createdByContactName;
  final bool voiceAnnouncementEnabled;
  final bool enabled;
  final String? lastTriggeredDateKey;
  final DateTime? lastAcknowledgedAt;
  final DateTime createdAt;

  String get formattedTime {
    final period = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    final minStr = minute.toString().padLeft(2, '0');
    return '$hour12:$minStr $period';
  }

  static String dateKeyFor(DateTime localTime) {
    final m = localTime.month.toString().padLeft(2, '0');
    final d = localTime.day.toString().padLeft(2, '0');
    return '${localTime.year}-$m-$d';
  }

  static const Map<int, String> shortDayNames = {
    DateTime.monday: 'Mon',
    DateTime.tuesday: 'Tue',
    DateTime.wednesday: 'Wed',
    DateTime.thursday: 'Thu',
    DateTime.friday: 'Fri',
    DateTime.saturday: 'Sat',
    DateTime.sunday: 'Sun',
  };

  String get scheduleDaysLabel {
    final sorted = daysOfWeek.toSet().toList()..sort();
    if (sorted.length == 7) return 'Every day';
    if (sorted.length == 5 &&
        sorted.every((d) => d >= DateTime.monday && d <= DateTime.friday)) {
      return 'Mon–Fri';
    }
    if (sorted.length == 2 &&
        sorted.contains(DateTime.saturday) &&
        sorted.contains(DateTime.sunday)) {
      return 'Sat–Sun';
    }
    return sorted.map((d) => shortDayNames[d] ?? '').join(', ');
  }

  /// Returns true if [localNow] has reached the reminder's scheduled HH:mm
  /// on an active day of week (or a snoozed alarm has expired), and has not
  /// been acknowledged for the current window.
  bool isDueAt(DateTime localNow) {
    if (!enabled) return false;
    final utcNow = localNow.toUtc();
    if (snoozedUntil != null) {
      return !utcNow.isBefore(snoozedUntil!);
    }
    if (!daysOfWeek.contains(localNow.weekday)) return false;

    final todayKey = dateKeyFor(localNow);
    if (lastTriggeredDateKey == todayKey) return false;

    final nowMinutes = localNow.hour * 60 + localNow.minute;
    final schedMinutes = hour * 60 + minute;
    final diff = nowMinutes - schedMinutes;
    return diff >= 0 && diff <= 15;
  }

  ReminderModel copyWith({
    String? title,
    ReminderCategory? category,
    String? notes,
    int? hour,
    int? minute,
    List<int>? daysOfWeek,
    DateTime? snoozedUntil,
    bool clearSnoozedUntil = false,
    bool? voiceAnnouncementEnabled,
    bool? enabled,
    String? lastTriggeredDateKey,
    DateTime? lastAcknowledgedAt,
  }) {
    return ReminderModel(
      reminderId: reminderId,
      elderlyUserId: elderlyUserId,
      title: title ?? this.title,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      snoozedUntil:
          clearSnoozedUntil ? null : (snoozedUntil ?? this.snoozedUntil),
      createdByContactName: createdByContactName,
      voiceAnnouncementEnabled:
          voiceAnnouncementEnabled ?? this.voiceAnnouncementEnabled,
      enabled: enabled ?? this.enabled,
      lastTriggeredDateKey: lastTriggeredDateKey ?? this.lastTriggeredDateKey,
      lastAcknowledgedAt: lastAcknowledgedAt ?? this.lastAcknowledgedAt,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder_id': reminderId,
      'elderly_user_id': elderlyUserId,
      'title': title,
      'category': category.id,
      'notes': notes,
      'hour': hour,
      'minute': minute,
      'days_of_week': daysOfWeek,
      'snoozed_until': snoozedUntil == null
          ? null
          : DateTimeUtils.toUtcIsoString(snoozedUntil!),
      'created_by_contact_name': createdByContactName,
      'voice_announcement_enabled': voiceAnnouncementEnabled,
      'enabled': enabled,
      'last_triggered_date_key': lastTriggeredDateKey,
      'last_acknowledged_at': lastAcknowledgedAt == null
          ? null
          : DateTimeUtils.toUtcIsoString(lastAcknowledgedAt!),
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
    };
  }

  factory ReminderModel.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days_of_week'];
    final parsedDays = <int>[];
    if (rawDays is List) {
      for (final d in rawDays) {
        if (d is num) {
          final v = d.toInt();
          if (v >= 1 && v <= 7 && !parsedDays.contains(v)) {
            parsedDays.add(v);
          }
        }
      }
      parsedDays.sort();
    }
    return ReminderModel(
      reminderId: ModelValidation.requireString(json, 'reminder_id'),
      elderlyUserId: ModelValidation.requireString(json, 'elderly_user_id'),
      title: ModelValidation.requireString(json, 'title'),
      category: ReminderCategory.fromId(
        ModelValidation.optionalString(json, 'category'),
      ),
      notes: ModelValidation.optionalString(json, 'notes'),
      hour: ModelValidation.requireInt(
        json,
        'hour',
        min: 0,
        max: 23,
        defaultValue: 9,
      ),
      minute: ModelValidation.requireInt(
        json,
        'minute',
        min: 0,
        max: 59,
        defaultValue: 0,
      ),
      daysOfWeek: parsedDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : parsedDays,
      snoozedUntil: ModelValidation.optionalDateTimeUtc(
        json,
        'snoozed_until',
      ),
      createdByContactName:
          ModelValidation.optionalString(json, 'created_by_contact_name') ??
          'Primary Family Contact',
      voiceAnnouncementEnabled: ModelValidation.requireBool(
        json,
        'voice_announcement_enabled',
        defaultValue: true,
      ),
      enabled: ModelValidation.requireBool(
        json,
        'enabled',
        defaultValue: true,
      ),
      lastTriggeredDateKey: ModelValidation.optionalString(
        json,
        'last_triggered_date_key',
      ),
      lastAcknowledgedAt: ModelValidation.optionalDateTimeUtc(
        json,
        'last_acknowledged_at',
      ),
      createdAt: ModelValidation.requireDateTimeUtc(json, 'created_at'),
    );
  }
}
