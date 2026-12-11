import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists WinterShield cold-safety entries, winter checklists, and 5-question
/// winter wellness check-ins in Hive/in-memory [LocalDatabaseService.statusBucket].
class WinterShieldRepository {
  WinterShieldRepository({required LocalDatabaseService database})
    : _bucket = database.statusBucket;

  final StorageBucket _bucket;

  static const String _coldPrefix = 'wintershield:cold:';
  static const String _checklistPrefix = 'wintershield:checklist:';
  static const String _checkInPrefix = 'wintershield:checkin:';

  WinterColdSafetyRecord loadColdSafety(String userId) {
    final raw = _bucket.get('$_coldPrefix$userId');
    if (raw != null) {
      try {
        return WinterColdSafetyRecord.fromJson(
          ModelValidation.coerceMap(raw, fieldName: 'winter_cold_safety'),
        );
      } catch (_) {}
    }
    return WinterColdSafetyRecord(
      userId: userId,
      weatherScenarioId: 'dense_fog_cold_wave',
      indoorTempSource: IndoorTempSource.unavailable,
      thermalFeeling: ThermalComfortFeeling.sufficientlyWarm,
      externalSensorEnabled: false,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  Future<void> saveColdSafety(WinterColdSafetyRecord record) async {
    await _bucket.put('$_coldPrefix${record.userId}', record.toJson());
  }

  List<WinterChecklistItem> loadChecklists(
    String userId, {
    required List<WinterChecklistItem> Function() defaultFactory,
  }) {
    final raw = _bucket.get('$_checklistPrefix$userId');
    final itemsList = raw?['items'];
    if (itemsList is List && itemsList.isNotEmpty) {
      try {
        return itemsList
            .map(
              (item) => WinterChecklistItem.fromJson(
                ModelValidation.coerceMap(item, fieldName: 'winter_checklist'),
              ),
            )
            .toList(growable: false);
      } catch (_) {}
    }
    return defaultFactory();
  }

  Future<void> saveChecklists(
    String userId,
    List<WinterChecklistItem> items,
  ) async {
    await _bucket.put('$_checklistPrefix$userId', {
      'items': items.map((item) => item.toJson()).toList(growable: false),
    });
  }

  List<WinterWellnessCheckInModel> getWinterCheckIns({
    String? userId,
    int limit = 30,
  }) {
    final items = <WinterWellnessCheckInModel>[];
    for (final key in _bucket.keys.whereType<String>()) {
      if (!key.startsWith(_checkInPrefix)) continue;
      final raw = _bucket.get(key);
      if (raw == null) continue;
      try {
        final parsed = WinterWellnessCheckInModel.fromJson(
          ModelValidation.coerceMap(raw, fieldName: 'winter_checkin'),
        );
        if (userId == null || parsed.userId == userId) {
          items.add(parsed);
        }
      } catch (_) {}
    }
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return items.take(limit).toList(growable: false);
  }

  Future<void> saveWinterCheckIn(WinterWellnessCheckInModel checkIn) async {
    await _bucket.put('$_checkInPrefix${checkIn.checkInId}', checkIn.toJson());
  }
}
