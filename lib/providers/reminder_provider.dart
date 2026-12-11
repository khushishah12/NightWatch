import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/services/reminder_service.dart';

final reminderServiceProvider = Provider<ReminderService>((ref) {
  return ReminderService(
    reminderRepository: ref.watch(reminderRepositoryProvider),
    deliveryGateway: ref.watch(notificationDeliveryGatewayProvider),
    voiceAssistant: ref.watch(voiceAssistantServiceProvider),
  );
});

class ReminderState {
  const ReminderState({
    this.reminders = const [],
    this.dueReminders = const [],
  });

  final List<ReminderModel> reminders;
  final List<ReminderModel> dueReminders;
}

class ReminderNotifier extends Notifier<ReminderState> {
  Timer? _checkTimer;

  @override
  ReminderState build() {
    ref.watch(currentUserProvider);
    _checkTimer?.cancel();
    ref.onDispose(() {
      _checkTimer?.cancel();
      _checkTimer = null;
    });

    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final items = ref.read(reminderRepositoryProvider).getReminders(
          elderlyUserId: userId,
        );
    _syncTimer(items);
    return ReminderState(reminders: items);
  }

  void _syncTimer(List<ReminderModel> items) {
    if (items.isEmpty) {
      _checkTimer?.cancel();
      _checkTimer = null;
      return;
    }
    _checkTimer ??= Timer.periodic(const Duration(seconds: 45), (_) {
      if (ref.mounted && ref.read(selectedRoleProvider) == UserRole.elderly) {
        unawaited(checkDueNow());
      }
    });
  }

  String get _userId => ref.read(currentUserProvider)?.id ?? 'elderly_001';

  Future<ReminderModel> addReminder({
    required String title,
    ReminderCategory category = ReminderCategory.medicine,
    String? notes,
    required int hour,
    required int minute,
    String createdByContactName = 'Primary Family Contact',
    bool voiceAnnouncementEnabled = true,
  }) async {
    final created = await ref.read(reminderServiceProvider).addReminder(
          elderlyUserId: _userId,
          title: title,
          category: category,
          notes: notes,
          hour: hour,
          minute: minute,
          createdByContactName: createdByContactName,
          voiceAnnouncementEnabled: voiceAnnouncementEnabled,
        );
    if (ref.mounted) _reload();
    return created;
  }

  Future<void> acknowledgeReminder(String reminderId, {DateTime? now}) async {
    await ref
        .read(reminderServiceProvider)
        .acknowledgeReminder(reminderId, now: now);
    if (ref.mounted) {
      final remainingDue = state.dueReminders
          .where((r) => r.reminderId != reminderId)
          .toList(growable: false);
      final items = ref.read(reminderRepositoryProvider).getReminders(
            elderlyUserId: _userId,
          );
      state = ReminderState(reminders: items, dueReminders: remainingDue);
    }
  }

  Future<void> deleteReminder(String reminderId) async {
    await ref.read(reminderServiceProvider).deleteReminder(reminderId);
    if (ref.mounted) _reload();
  }

  Future<List<ReminderModel>> checkDueNow({DateTime? now}) async {
    final language = ref.read(currentLanguageProvider);
    final fired = await ref
        .read(reminderServiceProvider)
        .checkAndDeliverDueReminders(
          elderlyUserId: _userId,
          language: language,
          now: now,
        );
    if (ref.mounted && fired.isNotEmpty) {
      final items = ref.read(reminderRepositoryProvider).getReminders(
            elderlyUserId: _userId,
          );
      state = ReminderState(
        reminders: items,
        dueReminders: [...fired, ...state.dueReminders],
      );
    }
    return fired;
  }

  void _reload() {
    final items = ref.read(reminderRepositoryProvider).getReminders(
          elderlyUserId: _userId,
        );
    _syncTimer(items);
    state = ReminderState(reminders: items, dueReminders: state.dueReminders);
  }
}

final reminderProvider = NotifierProvider<ReminderNotifier, ReminderState>(
  ReminderNotifier.new,
);
