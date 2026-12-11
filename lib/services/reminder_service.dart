import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/repositories/reminder_repository.dart';
import 'package:nightwatch/services/notification_service.dart';
import 'package:nightwatch/services/voice_assistant_service.dart';

/// Evaluates medicine & daily reminders created by the primary contact or user,
/// firing local reminders and speaking them aloud in the confirmed language.
class ReminderService {
  ReminderService({
    required ReminderRepository reminderRepository,
    required this._deliveryGateway,
    required this._voiceAssistant,
  }) : _repo = reminderRepository;

  final ReminderRepository _repo;
  final NotificationDeliveryGateway _deliveryGateway;
  final VoiceAssistantService _voiceAssistant;

  Future<ReminderModel> addReminder({
    required String elderlyUserId,
    required String title,
    ReminderCategory category = ReminderCategory.medicine,
    String? notes,
    required int hour,
    required int minute,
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
    );
    await _repo.saveReminder(updated);
    return updated;
  }

  Future<void> deleteReminder(String reminderId) =>
      _repo.deleteReminder(reminderId);

  /// Checks all enabled reminders for [elderlyUserId] and delivers any due at [now].
  Future<List<ReminderModel>> checkAndDeliverDueReminders({
    required String elderlyUserId,
    required AppLanguage language,
    DateTime? now,
  }) async {
    final nowLocal = (now ?? DateTime.now()).toLocal();
    final todayKey = ReminderModel.dateKeyFor(nowLocal);
    final l10n = NwL10n(language);
    final fired = <ReminderModel>[];

    for (final item in _repo.getReminders(elderlyUserId: elderlyUserId)) {
      if (!item.isDueAt(nowLocal)) continue;

      final updated = item.copyWith(lastTriggeredDateKey: todayKey);
      await _repo.saveReminder(updated);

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
      await _deliveryGateway.deliverLocally(notification);

      if (item.voiceAnnouncementEnabled) {
        await _voiceAssistant.speak(
          l10n.reminderSpokenAnnouncement(item.title, item.notes),
          language,
        );
      }

      fired.add(updated);
    }

    return fired;
  }
}
