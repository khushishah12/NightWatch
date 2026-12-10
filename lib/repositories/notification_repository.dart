import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Repository abstraction for storing and querying NightWatch notifications.
abstract class NotificationRepository {
  factory NotificationRepository({required LocalDatabaseService database}) =>
      LocalNotificationRepository(database: database);

  int get count;

  Future<void> saveNotification(NotificationModel notification);

  Future<void> saveBatch(List<NotificationModel> notifications);

  NotificationModel? getById(String notificationId);

  Future<NotificationModel?> markAsRead(String notificationId);

  Future<void> markAllAsRead({String? userId});

  List<NotificationModel> getNotifications({
    String? userId,
    bool unreadOnly = false,
    int limit = 100,
  });

  Future<void> clear();
}

/// Local Hive-backed [NotificationRepository] implementation.
class LocalNotificationRepository implements NotificationRepository {
  LocalNotificationRepository({required LocalDatabaseService database})
    : _bucket = database.notificationsBucket;

  final StorageBucket _bucket;

  @override
  int get count => _bucket.length;

  @override
  Future<void> saveNotification(NotificationModel notification) async {
    await _bucket.put(notification.notificationId, notification.toJson());
  }

  @override
  Future<void> saveBatch(List<NotificationModel> notifications) async {
    if (notifications.isEmpty) return;
    await _bucket.putAll({
      for (final item in notifications) item.notificationId: item.toJson(),
    });
  }

  @override
  NotificationModel? getById(String notificationId) {
    final raw = _bucket.get(notificationId);
    if (raw == null) return null;
    return NotificationModel.fromJson(ModelValidation.coerceMap(raw));
  }

  @override
  Future<NotificationModel?> markAsRead(String notificationId) async {
    final existing = getById(notificationId);
    if (existing == null) return null;
    final updated = existing.copyWith(read: true);
    await saveNotification(updated);
    return updated;
  }

  @override
  Future<void> markAllAsRead({String? userId}) async {
    final unread = getNotifications(userId: userId, unreadOnly: true);
    if (unread.isEmpty) return;
    await saveBatch(
      unread.map((n) => n.copyWith(read: true)).toList(growable: false),
    );
  }

  /// Returns notifications ordered newest-first.
  @override
  List<NotificationModel> getNotifications({
    String? userId,
    bool unreadOnly = false,
    int limit = 100,
  }) {
    final items = LocalDatabaseService.decodeAll(
      _bucket,
      NotificationModel.fromJson,
    ).where((item) {
      if (userId != null &&
          item.userId != userId &&
          item.resolvedCaregiverUserId != userId) {
        return false;
      }
      if (unreadOnly && item.read) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return items.take(limit).toList(growable: false);
  }

  @override
  Future<void> clear() => _bucket.clear();
}
