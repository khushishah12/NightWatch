import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Efficient Hive-backed repository for [SensorReadingModel] records.
///
/// Each reading is stored under a time-ordered key so single inserts (`O(1)`),
/// batch writes (`putAll`), chronological queries, and retention pruning do not
/// rewrite earlier samples.
class SensorReadingRepository {
  SensorReadingRepository({
    required LocalDatabaseService database,
    this.maxCachedReadings = AppConstants.maxCachedSensorReadings,
  }) : _bucket = database.sensorReadingsBucket;

  final StorageBucket _bucket;
  final int maxCachedReadings;

  int get count => _bucket.length;

  Future<void> saveReading(SensorReadingModel reading) async {
    final key = LocalDatabaseService.timeOrderedKey(
      reading.timestamp,
      reading.recordId,
    );
    await _bucket.put(key, reading.toJson());
    await _trimExcessIfNeeded();
  }

  Future<void> saveBatch(List<SensorReadingModel> readings) async {
    if (readings.isEmpty) return;
    final entries = <String, Map<String, dynamic>>{};
    for (final reading in readings) {
      final key = LocalDatabaseService.timeOrderedKey(
        reading.timestamp,
        reading.recordId,
      );
      entries[key] = reading.toJson();
    }
    await _bucket.putAll(entries);
    await _trimExcessIfNeeded();
  }

  /// Returns recent sensor readings ordered newest-first, optionally filtered.
  List<SensorReadingModel> getRecentReadings({
    String? userId,
    SensorType? sensorType,
    DataSource? dataSource,
    int limit = 100,
  }) {
    final sortedKeys = _bucket.keys.whereType<String>().toList()..sort();
    final results = <SensorReadingModel>[];
    for (var i = sortedKeys.length - 1; i >= 0; i--) {
      final raw = _bucket.get(sortedKeys[i]);
      if (raw == null) continue;
      final item = SensorReadingModel.fromJson(ModelValidation.coerceMap(raw));
      if (userId != null && item.userId != userId) continue;
      if (sensorType != null && item.sensorType != sensorType) continue;
      if (dataSource != null && item.dataSource != dataSource) continue;
      results.add(item);
      if (results.length >= limit) break;
    }
    return results;
  }

  /// Returns readings inside `[start, end]` ordered oldest-first.
  List<SensorReadingModel> getReadingsInRange({
    required DateTime start,
    required DateTime end,
    String? userId,
    SensorType? sensorType,
  }) {
    final startUtc = start.toUtc();
    final endUtc = end.toUtc();
    final sortedKeys = _bucket.keys.whereType<String>().toList()..sort();
    final results = <SensorReadingModel>[];
    for (final key in sortedKeys) {
      final raw = _bucket.get(key);
      if (raw == null) continue;
      final item = SensorReadingModel.fromJson(ModelValidation.coerceMap(raw));
      if (item.timestamp.isBefore(startUtc) || item.timestamp.isAfter(endUtc)) {
        continue;
      }
      if (userId != null && item.userId != userId) continue;
      if (sensorType != null && item.sensorType != sensorType) continue;
      results.add(item);
    }
    return results;
  }

  List<SensorReadingModel> getByIds(Set<String> recordIds) {
    if (recordIds.isEmpty) return const [];
    final results = <SensorReadingModel>[];
    for (final raw in _bucket.values) {
      final item = SensorReadingModel.fromJson(ModelValidation.coerceMap(raw));
      if (recordIds.contains(item.recordId)) {
        results.add(item);
      }
    }
    results.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return results;
  }

  Future<int> pruneOlderThan(DateTime cutoff) async {
    final cutoffUtc = cutoff.toUtc();
    final toDelete = <String>[];
    for (final key in _bucket.keys.whereType<String>()) {
      final raw = _bucket.get(key);
      if (raw == null) continue;
      final item = SensorReadingModel.fromJson(ModelValidation.coerceMap(raw));
      if (item.timestamp.isBefore(cutoffUtc)) {
        toDelete.add(key);
      }
    }
    if (toDelete.isNotEmpty) {
      await _bucket.deleteAll(toDelete);
    }
    return toDelete.length;
  }

  Future<void> clear() => _bucket.clear();

  Future<void> _trimExcessIfNeeded() async {
    if (_bucket.length <= maxCachedReadings) return;
    final sortedKeys = _bucket.keys.whereType<String>().toList()..sort();
    final overflow = sortedKeys.length - maxCachedReadings;
    if (overflow > 0) {
      await _bucket.deleteAll(sortedKeys.take(overflow));
    }
  }
}
