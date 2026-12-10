import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists and queries local [NotificationModel] alerts and reminders.
class NotificationRepository {
  NotificationRepository({required LocalDatabaseService database})
    : _bucket = database.notificationsBucket;

  final StorageBucket _bucket;

  int get count => _bucket.length;

  Future<void> saveNotification(NotificationModel notification) async {
    await _bucket.put(notification.notificationId, notification.toJson());
  }

  Future<void> saveBatch(List<NotificationModel> notifications) async {
    if (notifications.isEmpty) return;
    await _bucket.putAll({
      for (final item in notifications) item.notificationId: item.toJson(),
    });
  }

  NotificationModel? getById(String notificationId) {
    final raw = _bucket.get(notificationId);
    if (raw == null) return null;
    return NotificationModel.fromJson(ModelValidation.coerceMap(raw));
  }

  Future<NotificationModel?> markAsRead(String notificationId) async {
    final existing = getById(notificationId);
    if (existing == null) return null;
    final updated = existing.copyWith(read: true);
    await saveNotification(updated);
    return updated;
  }

  /// Returns notifications ordered newest-first.
  List<NotificationModel> getNotifications({
    String? userId,
    bool unreadOnly = false,
    int limit = 100,
  }) {
    final items = LocalDatabaseService.decodeAll(
      _bucket,
      NotificationModel.fromJson,
    ).where((item) {
      if (userId != null && item.userId != userId) return false;
      if (unreadOnly && item.read) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return items.take(limit).toList(growable: false);
  }

  Future<void> clear() => _bucket.clear();
}
