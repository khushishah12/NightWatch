import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists and manages [SafetyEventModel] records locally.
class SafetyEventRepository {
  SafetyEventRepository({required LocalDatabaseService database})
    : _bucket = database.safetyEventsBucket;

  final StorageBucket _bucket;

  int get count => _bucket.length;

  Future<void> saveEvent(SafetyEventModel event) async {
    await _bucket.put(event.eventId, event.toJson());
  }

  Future<void> saveBatch(List<SafetyEventModel> events) async {
    if (events.isEmpty) return;
    await _bucket.putAll({
      for (final event in events) event.eventId: event.toJson(),
    });
  }

  SafetyEventModel? getById(String eventId) {
    final raw = _bucket.get(eventId);
    if (raw == null) return null;
    return SafetyEventModel.fromJson(ModelValidation.coerceMap(raw));
  }

  Future<SafetyEventModel?> acknowledgeEvent(String eventId) async {
    final existing = getById(eventId);
    if (existing == null) return null;
    final nowUtc = DateTime.now().toUtc();
    final updated = existing.copyWith(
      acknowledged: true,
      acknowledgedAt: existing.acknowledgedAt ?? nowUtc,
    );
    await saveEvent(updated);
    return updated;
  }

  Future<SafetyEventModel?> resolveEvent(String eventId) async {
    final existing = getById(eventId);
    if (existing == null) return null;
    final nowUtc = DateTime.now().toUtc();
    final updated = existing.copyWith(
      acknowledged: true,
      resolved: true,
      requiresCaregiverAttention: false,
      acknowledgedAt: existing.acknowledgedAt ?? nowUtc,
      resolvedAt: existing.resolvedAt ?? nowUtc,
    );
    await saveEvent(updated);
    return updated;
  }

  /// Returns safety events ordered newest-first.
  List<SafetyEventModel> getEvents({
    String? userId,
    bool onlyUnresolved = false,
    int limit = 100,
  }) {
    final items = LocalDatabaseService.decodeAll(
      _bucket,
      SafetyEventModel.fromJson,
    ).where((item) {
      if (userId != null && item.userId != userId) return false;
      if (onlyUnresolved && item.resolved) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return items.take(limit).toList(growable: false);
  }

  Future<void> clear() => _bucket.clear();
}
