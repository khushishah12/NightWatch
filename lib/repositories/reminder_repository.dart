import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/reminder_model.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists and queries elderly medicine and routine reminders in Hive.
class ReminderRepository {
  ReminderRepository({required LocalDatabaseService database})
    : _bucket = database.statusBucket;

  final StorageBucket _bucket;
  static const String _prefix = 'reminder:';

  String _key(String reminderId) => '$_prefix$reminderId';

  Future<void> saveReminder(ReminderModel reminder) async {
    await _bucket.put(_key(reminder.reminderId), reminder.toJson());
  }

  ReminderModel? getById(String reminderId) {
    final raw = _bucket.get(_key(reminderId));
    if (raw == null) return null;
    return ReminderModel.fromJson(ModelValidation.coerceMap(raw));
  }

  List<ReminderModel> getReminders({String? elderlyUserId}) {
    final list = <ReminderModel>[];
    for (final key in _bucket.keys.whereType<String>()) {
      if (!key.startsWith(_prefix)) continue;
      final raw = _bucket.get(key);
      if (raw == null) continue;
      try {
        final item = ReminderModel.fromJson(ModelValidation.coerceMap(raw));
        if (elderlyUserId == null || item.elderlyUserId == elderlyUserId) {
          list.add(item);
        }
      } catch (_) {}
    }
    list.sort((a, b) {
      final aMin = a.hour * 60 + a.minute;
      final bMin = b.hour * 60 + b.minute;
      return aMin.compareTo(bMin);
    });
    return list;
  }

  Future<void> deleteReminder(String reminderId) async {
    await _bucket.delete(_key(reminderId));
  }

  Future<void> clear() async {
    final keys = _bucket.keys
        .whereType<String>()
        .where((k) => k.startsWith(_prefix))
        .toList();
    await _bucket.deleteAll(keys);
  }
}
