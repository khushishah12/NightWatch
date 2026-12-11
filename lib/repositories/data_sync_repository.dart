import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:uuid/uuid.dart';

/// Queue entry tracking local synchronization status for a stored record.
class SyncQueueEntry {
  const SyncQueueEntry({
    required this.recordId,
    required this.recordType,
    required this.status,
    this.retryCount = 0,
    this.lastError,
    this.payloadBatchId,
    required this.updatedAt,
  });

  final String recordId;
  final SyncRecordType recordType;
  final SyncStatus status;
  final int retryCount;
  final String? lastError;
  final String? payloadBatchId;
  final DateTime updatedAt;

  SyncQueueEntry copyWith({
    SyncStatus? status,
    int? retryCount,
    String? lastError,
    bool clearError = false,
    String? payloadBatchId,
    bool clearBatchId = false,
    DateTime? updatedAt,
  }) {
    return SyncQueueEntry(
      recordId: recordId,
      recordType: recordType,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
      payloadBatchId: clearBatchId
          ? null
          : (payloadBatchId ?? this.payloadBatchId),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'record_id': recordId,
      'record_type': recordType.id,
      'status': status.id,
      'retry_count': retryCount,
      'last_error': lastError,
      'payload_batch_id': payloadBatchId,
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory SyncQueueEntry.fromJson(Map<String, dynamic> json) {
    return SyncQueueEntry(
      recordId: ModelValidation.requireString(json, 'record_id'),
      recordType: SyncRecordType.fromId(
        ModelValidation.requireString(json, 'record_type'),
      ),
      status: SyncStatus.fromId(ModelValidation.requireString(json, 'status')),
      retryCount: ModelValidation.requireInt(
        json,
        'retry_count',
        min: 0,
        defaultValue: 0,
      ),
      lastError: ModelValidation.optionalString(json, 'last_error'),
      payloadBatchId: ModelValidation.optionalString(json, 'payload_batch_id'),
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}

/// Locally persisted payload batch prepared for future cloud ingestion.
class SyncBatchRecord {
  const SyncBatchRecord({
    required this.batchId,
    required this.payload,
    required this.recordIds,
    required this.status,
    this.retryCount = 0,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });

  final String batchId;
  final MonitoringPayloadModel payload;
  final List<String> recordIds;
  final SyncStatus status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  SyncBatchRecord copyWith({
    SyncStatus? status,
    int? retryCount,
    String? lastError,
    bool clearError = false,
    DateTime? updatedAt,
  }) {
    return SyncBatchRecord(
      batchId: batchId,
      payload: payload,
      recordIds: recordIds,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'batch_id': batchId,
      'payload': payload.toJson(),
      'record_ids': recordIds,
      'status': status.id,
      'retry_count': retryCount,
      'last_error': lastError,
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory SyncBatchRecord.fromJson(Map<String, dynamic> json) {
    return SyncBatchRecord(
      batchId: ModelValidation.requireString(json, 'batch_id'),
      payload: MonitoringPayloadModel.fromJson(
        ModelValidation.coerceMap(json['payload'], fieldName: 'payload'),
      ),
      recordIds: ModelValidation.stringList(json, 'record_ids'),
      status: SyncStatus.fromId(ModelValidation.requireString(json, 'status')),
      retryCount: ModelValidation.requireInt(
        json,
        'retry_count',
        min: 0,
        defaultValue: 0,
      ),
      lastError: ModelValidation.optionalString(json, 'last_error'),
      createdAt: ModelValidation.requireDateTimeUtc(json, 'created_at'),
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}

/// Summary counts of local sync queue states.
class SyncSummary {
  const SyncSummary({
    required this.pendingCount,
    required this.syncingCount,
    required this.syncedCount,
    required this.failedCount,
    this.deadLetterCount = 0,
    required this.totalBatches,
  });

  final int pendingCount;
  final int syncingCount;
  final int syncedCount;
  final int failedCount;
  final int deadLetterCount;
  final int totalBatches;
}

/// Future synchronization interface separating local queue management from
/// any future backend transport. No real HTTP or AWS calls are performed here.
abstract class DataSyncRepository {
  Future<void> enqueueRecords({
    required SyncRecordType recordType,
    required List<String> recordIds,
  });

  Future<List<SyncQueueEntry>> getPendingRecords({int limit = 100});

  Future<SyncBatchRecord> createPayloadBatch({
    required String userId,
    required String deviceId,
    required String timezone,
    required MonitoringStatusModel monitoringStatus,
    required DeviceStatusModel deviceStatus,
    int maxRecords = 100,
  });

  Future<void> markAsSynced({
    required String batchId,
    List<String>? recordIds,
  });

  Future<void> markAsFailed({
    required String batchId,
    required String errorMessage,
  });

  Future<List<SyncBatchRecord>> retryFailedRecords();

  List<SyncBatchRecord> getAllBatches();

  SyncSummary getSyncSummary();
}

/// Local-only [DataSyncRepository] backed by Hive.
///
/// AWS cloud synchronization is intentionally disabled in Phase 3; this class
/// builds and tracks versioned [MonitoringPayloadModel] batches locally.
class LocalDataSyncRepository implements DataSyncRepository {
  LocalDataSyncRepository({
    required LocalDatabaseService database,
    required SensorReadingRepository sensorReadingRepository,
    required ActivitySummaryRepository activitySummaryRepository,
    required SafetyEventRepository safetyEventRepository,
    required CheckInRepository checkInRepository,
    Uuid? uuid,
  }) : _bucket = database.syncQueueBucket,
       _sensorRepo = sensorReadingRepository,
       _summaryRepo = activitySummaryRepository,
       _eventRepo = safetyEventRepository,
       _checkInRepo = checkInRepository,
       _uuid = uuid ?? const Uuid();

  final StorageBucket _bucket;
  final SensorReadingRepository _sensorRepo;
  final ActivitySummaryRepository _summaryRepo;
  final SafetyEventRepository _eventRepo;
  final CheckInRepository _checkInRepo;
  final Uuid _uuid;

  static const String _entryPrefix = 'entry:';
  static const String _batchPrefix = 'batch:';
  static const int maxRetryAttempts = 3;

  @override
  Future<void> enqueueRecords({
    required SyncRecordType recordType,
    required List<String> recordIds,
  }) async {
    if (recordIds.isEmpty) return;
    final now = DateTime.now().toUtc();
    final writes = <String, Map<String, dynamic>>{};
    for (final id in recordIds.toSet()) {
      final entryKey = '$_entryPrefix${recordType.id}:$id';
      final existingRaw = _bucket.get(entryKey);
      if (existingRaw != null) {
        try {
          final existing = SyncQueueEntry.fromJson(
            ModelValidation.coerceMap(existingRaw),
          );
          // Prevent duplicate enqueueing for unique IDs already synced or in-flight.
          if (existing.status == SyncStatus.synced ||
              existing.status == SyncStatus.pending ||
              existing.status == SyncStatus.syncing) {
            continue;
          }
        } catch (_) {}
      }
      final entry = SyncQueueEntry(
        recordId: id,
        recordType: recordType,
        status: SyncStatus.pending,
        updatedAt: now,
      );
      writes[entryKey] = entry.toJson();
    }
    if (writes.isNotEmpty) {
      await _bucket.putAll(writes);
    }
  }

  @override
  Future<List<SyncQueueEntry>> getPendingRecords({int limit = 100}) async {
    final entries = _readEntries()
        .where((e) => e.status == SyncStatus.pending)
        .toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return entries.take(limit).toList(growable: false);
  }

  @override
  Future<SyncBatchRecord> createPayloadBatch({
    required String userId,
    required String deviceId,
    required String timezone,
    required MonitoringStatusModel monitoringStatus,
    required DeviceStatusModel deviceStatus,
    int maxRecords = 100,
  }) async {
    final pending = await getPendingRecords(limit: maxRecords);
    final batchId = _uuid.v4();
    final now = DateTime.now().toUtc();

    final sensorIds = <String>{};
    final summaryIds = <String>{};
    final eventIds = <String>{};
    final checkInIds = <String>{};

    for (final entry in pending) {
      switch (entry.recordType) {
        case SyncRecordType.sensorReading:
          sensorIds.add(entry.recordId);
        case SyncRecordType.activitySummary:
          summaryIds.add(entry.recordId);
        case SyncRecordType.safetyEvent:
          eventIds.add(entry.recordId);
        case SyncRecordType.checkIn:
          checkInIds.add(entry.recordId);
      }
    }

    final readings = _sensorRepo.getByIds(sensorIds);
    final summaries = <ActivitySummaryModel>[
      for (final id in summaryIds) ?_summaryRepo.getById(id),
    ];
    final events = <SafetyEventModel>[
      for (final id in eventIds) ?_eventRepo.getById(id),
    ];
    final checkIns = <CheckInModel>[
      for (final id in checkInIds) ?_checkInRepo.getById(id),
    ];

    final payload = MonitoringPayloadModel.create(
      messageId: batchId,
      userId: userId,
      deviceId: deviceId,
      generatedAt: now,
      timezone: timezone,
      monitoringStatus: monitoringStatus.status,
      sensorReadings: readings,
      activitySummaries: summaries,
      safetyEvents: events,
      checkIns: checkIns,
      deviceStatus: deviceStatus,
    );

    final recordIds = pending.map((e) => e.recordId).toList(growable: false);
    final batch = SyncBatchRecord(
      batchId: batchId,
      payload: payload,
      recordIds: recordIds,
      status: SyncStatus.syncing,
      createdAt: now,
      updatedAt: now,
    );

    final writes = <String, Map<String, dynamic>>{
      '$_batchPrefix$batchId': batch.toJson(),
    };
    for (final entry in pending) {
      writes['$_entryPrefix${entry.recordType.id}:${entry.recordId}'] = entry
          .copyWith(
            status: SyncStatus.syncing,
            payloadBatchId: batchId,
            clearError: true,
            updatedAt: now,
          )
          .toJson();
    }
    await _bucket.putAll(writes);
    return batch;
  }

  @override
  Future<void> markAsSynced({
    required String batchId,
    List<String>? recordIds,
  }) async {
    final now = DateTime.now().toUtc();
    final writes = <String, Map<String, dynamic>>{};

    final batch = _getBatch(batchId);
    final targetIds = (recordIds ?? batch?.recordIds ?? const []).toSet();

    if (batch != null) {
      writes['$_batchPrefix$batchId'] = batch
          .copyWith(
            status: SyncStatus.synced,
            clearError: true,
            updatedAt: now,
          )
          .toJson();
    }

    for (final entry in _readEntries()) {
      final matchesBatch = entry.payloadBatchId == batchId;
      final matchesId = targetIds.contains(entry.recordId);
      if (matchesBatch || matchesId) {
        writes['$_entryPrefix${entry.recordType.id}:${entry.recordId}'] = entry
            .copyWith(
              status: SyncStatus.synced,
              payloadBatchId: batchId,
              clearError: true,
              updatedAt: now,
            )
            .toJson();
      }
    }

    if (writes.isNotEmpty) {
      await _bucket.putAll(writes);
    }
  }

  @override
  Future<void> markAsFailed({
    required String batchId,
    required String errorMessage,
  }) async {
    final now = DateTime.now().toUtc();
    final writes = <String, Map<String, dynamic>>{};
    final batch = _getBatch(batchId);
    final targetIds = (batch?.recordIds ?? const []).toSet();

    if (batch != null) {
      final nextRetry = batch.retryCount + 1;
      writes['$_batchPrefix$batchId'] = batch
          .copyWith(
            status: nextRetry >= maxRetryAttempts
                ? SyncStatus.deadLetter
                : SyncStatus.failed,
            retryCount: nextRetry,
            lastError: errorMessage,
            updatedAt: now,
          )
          .toJson();
    }

    for (final entry in _readEntries()) {
      if (entry.payloadBatchId == batchId || targetIds.contains(entry.recordId)) {
        final nextRetry = entry.retryCount + 1;
        writes['$_entryPrefix${entry.recordType.id}:${entry.recordId}'] = entry
            .copyWith(
              status: nextRetry >= maxRetryAttempts
                  ? SyncStatus.deadLetter
                  : SyncStatus.failed,
              retryCount: nextRetry,
              lastError: errorMessage,
              updatedAt: now,
            )
            .toJson();
      }
    }

    if (writes.isNotEmpty) {
      await _bucket.putAll(writes);
    }
  }

  @override
  Future<List<SyncBatchRecord>> retryFailedRecords() async {
    final now = DateTime.now().toUtc();
    final writes = <String, Map<String, dynamic>>{};
    final retriedBatches = <SyncBatchRecord>[];

    for (final batch in getAllBatches()) {
      if (batch.status == SyncStatus.failed) {
        final updated = batch.copyWith(
          status: SyncStatus.pending,
          clearError: true,
          updatedAt: now,
        );
        retriedBatches.add(updated);
        writes['$_batchPrefix${batch.batchId}'] = updated.toJson();
      }
    }

    for (final entry in _readEntries()) {
      if (entry.status == SyncStatus.failed) {
        writes['$_entryPrefix${entry.recordType.id}:${entry.recordId}'] = entry
            .copyWith(
              status: SyncStatus.pending,
              clearError: true,
              clearBatchId: true,
              updatedAt: now,
            )
            .toJson();
      }
    }

    if (writes.isNotEmpty) {
      await _bucket.putAll(writes);
    }
    return retriedBatches;
  }

  /// Replays dead-letter entries back into [SyncStatus.pending] for manual/recovery retry.
  Future<int> requeueDeadLetterRecords() async {
    final now = DateTime.now().toUtc();
    final writes = <String, Map<String, dynamic>>{};
    var count = 0;

    for (final batch in getAllBatches()) {
      if (batch.status == SyncStatus.deadLetter) {
        writes['$_batchPrefix${batch.batchId}'] = batch
            .copyWith(
              status: SyncStatus.pending,
              retryCount: 0,
              clearError: true,
              updatedAt: now,
            )
            .toJson();
      }
    }

    for (final entry in _readEntries()) {
      if (entry.status == SyncStatus.deadLetter) {
        count++;
        writes['$_entryPrefix${entry.recordType.id}:${entry.recordId}'] = entry
            .copyWith(
              status: SyncStatus.pending,
              retryCount: 0,
              clearError: true,
              clearBatchId: true,
              updatedAt: now,
            )
            .toJson();
      }
    }

    if (writes.isNotEmpty) {
      await _bucket.putAll(writes);
    }
    return count;
  }

  @override
  List<SyncBatchRecord> getAllBatches() {
    final batches = <SyncBatchRecord>[];
    for (final key in _bucket.keys.whereType<String>()) {
      if (!key.startsWith(_batchPrefix)) continue;
      final raw = _bucket.get(key);
      if (raw == null) continue;
      batches.add(SyncBatchRecord.fromJson(ModelValidation.coerceMap(raw)));
    }
    batches.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return batches;
  }

  @override
  SyncSummary getSyncSummary() {
    final entries = _readEntries();
    return SyncSummary(
      pendingCount: entries.where((e) => e.status == SyncStatus.pending).length,
      syncingCount: entries.where((e) => e.status == SyncStatus.syncing).length,
      syncedCount: entries.where((e) => e.status == SyncStatus.synced).length,
      failedCount: entries.where((e) => e.status == SyncStatus.failed).length,
      deadLetterCount:
          entries.where((e) => e.status == SyncStatus.deadLetter).length,
      totalBatches: getAllBatches().length,
    );
  }

  SyncBatchRecord? _getBatch(String batchId) {
    final raw = _bucket.get('$_batchPrefix$batchId');
    if (raw == null) return null;
    return SyncBatchRecord.fromJson(ModelValidation.coerceMap(raw));
  }

  List<SyncQueueEntry> _readEntries() {
    final entries = <SyncQueueEntry>[];
    for (final key in _bucket.keys.whereType<String>()) {
      if (!key.startsWith(_entryPrefix)) continue;
      final raw = _bucket.get(key);
      if (raw == null) continue;
      entries.add(SyncQueueEntry.fromJson(ModelValidation.coerceMap(raw)));
    }
    return entries;
  }
}
