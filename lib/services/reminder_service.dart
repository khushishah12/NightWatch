import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/repositories/reminder_repository.dart';
import 'package:nightwatch/services/notification_service.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';

/// Evaluates medicine & daily reminders created by the primary contact or user,
/// firing full-screen ringing alarms and speaking them aloud in the confirmed language.
class ReminderService {
  ReminderService({
    required ReminderRepository reminderRepository,
    this.deliveryGateway,
    required this.voiceAssistant,
  }) : _repo = reminderRepository;

  final ReminderRepository _repo;
  final NotificationDeliveryGateway? deliveryGateway;
  final VoiceAssistantService voiceAssistant;

  Future<ReminderModel> addReminder({
    required String elderlyUserId,
    required String title,
    ReminderCategory category = ReminderCategory.medicine,
    String? notes,
    required int hour,
    required int minute,
    List<int> daysOfWeek = const [1, 2, 3, 4, 5, 6, 7],
    String createdByContactName = 'Primary Family Contact',
    bool voiceAnnouncementEnabled = true,
  }) async {
    final model = ReminderModel.create(
      elderlyUserId: elderlyUserId,
      title: title,
      category: category,
      notes: notes,
      hour: hour,
      minute: minute,
      daysOfWeek: daysOfWeek,
      createdByContactName: createdByContactName,
      voiceAnnouncementEnabled: voiceAnnouncementEnabled,
    );
    await _repo.saveReminder(model);
    return model;
  }

  List<ReminderModel> getReminders({String? elderlyUserId}) {
    return _repo.getReminders(elderlyUserId: elderlyUserId);
  }

  Future<ReminderModel?> acknowledgeReminder(
    String reminderId, {
    DateTime? now,
  }) async {
    final existing = _repo.getById(reminderId);
    if (existing == null) return null;
    final nowLocal = (now ?? DateTime.now()).toLocal();
    final updated = existing.copyWith(
      lastTriggeredDateKey: ReminderModel.dateKeyFor(nowLocal),
      lastAcknowledgedAt: (now ?? DateTime.now()).toUtc(),
      clearSnoozedUntil: true,
    );
    await _repo.saveReminder(updated);
    return updated;
  }

  Future<ReminderModel?> snoozeReminder(
    String reminderId, {
    int snoozeMinutes = 10,
    DateTime? now,
  }) async {
    final existing = _repo.getById(reminderId);
    if (existing == null) return null;
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final updated = existing.copyWith(
      snoozedUntil: nowUtc.add(Duration(minutes: snoozeMinutes)),
    );
    await _repo.saveReminder(updated);
    return updated;
  }

  Future<void> deleteReminder(String reminderId) =>
      _repo.deleteReminder(reminderId);

  /// Checks all enabled reminders for [elderlyUserId] and returns any due at [now].
  /// When [deliverLocalNotification] is true and a gateway is configured, posts
  /// a notification; the elderly runtime passes false to show the full-screen alarm.
  Future<List<ReminderModel>> checkAndDeliverDueReminders({
    required String elderlyUserId,
    required AppLanguage language,
    DateTime? now,
    bool speakAnnouncement = true,
    bool deliverLocalNotification = true,
  }) async {
    final nowLocal = (now ?? DateTime.now()).toLocal();
    final todayKey = ReminderModel.dateKeyFor(nowLocal);
    final l10n = NwL10n(language);
    final fired = <ReminderModel>[];

    for (final item in _repo.getReminders(elderlyUserId: elderlyUserId)) {
      if (!item.isDueAt(nowLocal)) continue;

      final updated = item.copyWith(
        lastTriggeredDateKey: todayKey,
        clearSnoozedUntil: true,
      );
      await _repo.saveReminder(updated);

      if (deliverLocalNotification && deliveryGateway != null) {
        final notification = NotificationModel.create(
          userId: elderlyUserId,
          elderlyUserId: elderlyUserId,
          caregiverUserId: elderlyUserId,
          title: '${item.category.label}: ${item.title}',
          body: item.notes?.isNotEmpty == true
              ? '${item.notes} (Set by ${item.createdByContactName})'
              : 'Scheduled for ${item.formattedTime} (Set by ${item.createdByContactName})',
          severity: SafetyEventSeverity.info,
          channel: 'nightwatch_reminders',
          createdAt: nowLocal.toUtc(),
        );
        await deliveryGateway!.deliverLocally(notification);
      }

      if (speakAnnouncement && item.voiceAnnouncementEnabled) {
        await voiceAssistant.speak(
          l10n.reminderSpokenAnnouncement(item.title, item.notes),
          language,
        );
      }

      fired.add(updated);
    }

    return fired;
  }
}
