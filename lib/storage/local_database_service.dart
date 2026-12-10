import 'package:hive_flutter/hive_flutter.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Thin key-value bucket interface backed by Hive in runtime/database tests
/// or an in-memory map fallback when widget tests omit DB overrides.
abstract class StorageBucket {
  Iterable<dynamic> get keys;
  Iterable<dynamic> get values;
  int get length;

  dynamic get(String key);
  Future<void> put(String key, Map<String, dynamic> value);
  Future<void> putAll(Map<String, Map<String, dynamic>> entries);
  Future<void> delete(String key);
  Future<void> deleteAll(Iterable<String> keys);
  Future<void> clear();
}

/// Production Hive-backed [StorageBucket] implementation.
class HiveStorageBucket implements StorageBucket {
  HiveStorageBucket(this._box);

  final Box<dynamic> _box;

  @override
  Iterable<dynamic> get keys => _box.keys;

  @override
  Iterable<dynamic> get values => _box.values;

  @override
  int get length => _box.length;

  @override
  dynamic get(String key) => _box.get(key);

  @override
  Future<void> put(String key, Map<String, dynamic> value) =>
      _box.put(key, value);

  @override
  Future<void> putAll(Map<String, Map<String, dynamic>> entries) =>
      _box.putAll(entries);

  @override
  Future<void> delete(String key) => _box.delete(key);

  @override
  Future<void> deleteAll(Iterable<String> keys) => _box.deleteAll(keys);

  @override
  Future<void> clear() => _box.clear();
}

/// Lightweight in-memory fallback bucket used only if a widget test does not
/// initialize Hive data boxes explicitly.
class InMemoryStorageBucket implements StorageBucket {
  final Map<String, Map<String, dynamic>> _store = {};

  @override
  Iterable<dynamic> get keys => _store.keys;

  @override
  Iterable<dynamic> get values => _store.values;

  @override
  int get length => _store.length;

  @override
  dynamic get(String key) => _store[key];

  @override
  Future<void> put(String key, Map<String, dynamic> value) async {
    _store[key] = value;
  }

  @override
  Future<void> putAll(Map<String, Map<String, dynamic>> entries) async {
    _store.addAll(entries);
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }

  @override
  Future<void> deleteAll(Iterable<String> keys) async {
    for (final key in keys) {
      _store.remove(key);
    }
  }

  @override
  Future<void> clear() async {
    _store.clear();
  }
}

/// Coordinates structured Hive persistence boxes for NightWatch Phase 3.
class LocalDatabaseService {
  LocalDatabaseService({
    required this.profilesBucket,
    required this.sensorReadingsBucket,
    required this.activitySummariesBucket,
    required this.safetyEventsBucket,
    required this.notificationsBucket,
    required this.checkInsBucket,
    required this.syncQueueBucket,
    required this.statusBucket,
  });

  factory LocalDatabaseService.fromHiveBoxes({
    required Box<dynamic> profilesBox,
    required Box<dynamic> sensorReadingsBox,
    required Box<dynamic> activitySummariesBox,
    required Box<dynamic> safetyEventsBox,
    required Box<dynamic> notificationsBox,
    required Box<dynamic> checkInsBox,
    required Box<dynamic> syncQueueBox,
    required Box<dynamic> statusBox,
  }) {
    return LocalDatabaseService(
      profilesBucket: HiveStorageBucket(profilesBox),
      sensorReadingsBucket: HiveStorageBucket(sensorReadingsBox),
      activitySummariesBucket: HiveStorageBucket(activitySummariesBox),
      safetyEventsBucket: HiveStorageBucket(safetyEventsBox),
      notificationsBucket: HiveStorageBucket(notificationsBox),
      checkInsBucket: HiveStorageBucket(checkInsBox),
      syncQueueBucket: HiveStorageBucket(syncQueueBox),
      statusBucket: HiveStorageBucket(statusBox),
    );
  }

  factory LocalDatabaseService.inMemory() {
    return LocalDatabaseService(
      profilesBucket: InMemoryStorageBucket(),
      sensorReadingsBucket: InMemoryStorageBucket(),
      activitySummariesBucket: InMemoryStorageBucket(),
      safetyEventsBucket: InMemoryStorageBucket(),
      notificationsBucket: InMemoryStorageBucket(),
      checkInsBucket: InMemoryStorageBucket(),
      syncQueueBucket: InMemoryStorageBucket(),
      statusBucket: InMemoryStorageBucket(),
    );
  }

  final StorageBucket profilesBucket;
  final StorageBucket sensorReadingsBucket;
  final StorageBucket activitySummariesBucket;
  final StorageBucket safetyEventsBucket;
  final StorageBucket notificationsBucket;
  final StorageBucket checkInsBucket;
  final StorageBucket syncQueueBucket;
  final StorageBucket statusBucket;

  /// Opens all structured NightWatch Hive boxes. Assumes [Hive.initFlutter]
  /// or [Hive.init] has already been called.
  static Future<LocalDatabaseService> initialize() async {
    final profilesBox = await Hive.openBox<dynamic>(
      AppConstants.profilesBoxName,
    );
    final sensorReadingsBox = await Hive.openBox<dynamic>(
      AppConstants.sensorReadingsBoxName,
    );
    final activitySummariesBox = await Hive.openBox<dynamic>(
      AppConstants.activitySummariesBoxName,
    );
    final safetyEventsBox = await Hive.openBox<dynamic>(
      AppConstants.safetyEventsBoxName,
    );
    final notificationsBox = await Hive.openBox<dynamic>(
      AppConstants.notificationsBoxName,
    );
    final checkInsBox = await Hive.openBox<dynamic>(
      AppConstants.checkInsBoxName,
    );
    final syncQueueBox = await Hive.openBox<dynamic>(
      AppConstants.syncQueueBoxName,
    );
    final statusBox = await Hive.openBox<dynamic>(AppConstants.statusBoxName);

    return LocalDatabaseService.fromHiveBoxes(
      profilesBox: profilesBox,
      sensorReadingsBox: sensorReadingsBox,
      activitySummariesBox: activitySummariesBox,
      safetyEventsBox: safetyEventsBox,
      notificationsBox: notificationsBox,
      checkInsBox: checkInsBox,
      syncQueueBox: syncQueueBox,
      statusBox: statusBox,
    );
  }

  /// Generates a lexicographically sortable key using UTC microseconds + [id].
  static String timeOrderedKey(DateTime timestamp, String id) {
    final micros = timestamp.toUtc().microsecondsSinceEpoch.toString().padLeft(
      20,
      '0',
    );
    return '${micros}_$id';
  }

  /// Safely decodes stored bucket values via [fromJson], skipping malformed rows.
  static List<T> decodeAll<T>(
    StorageBucket bucket,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final items = <T>[];
    for (final raw in bucket.values) {
      try {
        items.add(fromJson(ModelValidation.coerceMap(raw)));
      } catch (_) {
        // Ignore corrupted or incompatible legacy entries safely.
      }
    }
    return items;
  }

  Future<void> clearAll() async {
    await Future.wait([
      profilesBucket.clear(),
      sensorReadingsBucket.clear(),
      activitySummariesBucket.clear(),
      safetyEventsBucket.clear(),
      notificationsBucket.clear(),
      checkInsBucket.clear(),
      syncQueueBucket.clear(),
      statusBucket.clear(),
    ]);
  }
}
