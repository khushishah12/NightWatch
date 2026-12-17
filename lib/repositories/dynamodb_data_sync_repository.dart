import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/dynamodb_repository.dart';
import 'package:nightwatch/services/durable_ingestion_queue_service.dart';
import 'package:nightwatch/services/dynamodb_service.dart';

enum DynamoDbSyncOutcome {
  synced,
  noPendingRecords,
  deferredOffline,
  blockedPreparationMode,
  failedRetryable,
}

class DynamoDbSyncResult {
  const DynamoDbSyncResult({
    required this.outcome,
    this.batchId,
    this.syncedRecordCount = 0,
    required this.summary,
    this.message,
  });

  final DynamoDbSyncOutcome outcome;
  final String? batchId;
  final int syncedRecordCount;
  final SyncSummary summary;
  final String? message;
}

/// Offline-first [DataSyncRepository] wrapping durable local Hive queueing
/// ([LocalDataSyncRepository]) and synchronizing batches to [DynamoDBRepository]
/// when connectivity is available and DynamoDB execution is enabled.
class DynamoDBDataSyncRepository implements DataSyncRepository {
  DynamoDBDataSyncRepository({
    required LocalDataSyncRepository localSyncRepository,
    required DynamoDBRepository dynamoDbRepository,
    required DynamoDBService dynamoDbService,
    required this.connectivityProbe,
  }) : _local = localSyncRepository,
       _dynamoRepo = dynamoDbRepository,
       _dynamoService = dynamoDbService;

  final LocalDataSyncRepository _local;
  final DynamoDBRepository _dynamoRepo;
  final DynamoDBService _dynamoService;
  final NetworkConnectivityProbe connectivityProbe;

  /// Replays failed queue entries, checks connectivity & Preparation Mode state,
  /// batches pending local records, uploads idempotently to DynamoDB, and updates
  /// local sync status cleanly without losing offline records.
  Future<DynamoDbSyncResult> syncPendingRecords({
    required String userId,
    required String deviceId,
    required String timezone,
    required MonitoringStatusModel monitoringStatus,
    required DeviceStatusModel deviceStatus,
    String? caregiverUserId,
    int maxRecords = 100,
    bool allowTestTransportOverride = false,
  }) async {
    await _local.retryFailedRecords();
    final pending = await _local.getPendingRecords(limit: maxRecords);
    if (pending.isEmpty) {
      return DynamoDbSyncResult(
        outcome: DynamoDbSyncOutcome.noPendingRecords,
        summary: _local.getSyncSummary(),
        message: 'No pending local records to synchronize.',
      );
    }

    if (!_dynamoService.config.canAttemptLiveNetworkCalls &&
        !allowTestTransportOverride) {
      return DynamoDbSyncResult(
        outcome: DynamoDbSyncOutcome.blockedPreparationMode,
        summary: _local.getSyncSummary(),
        message:
            'Preparation Mode active: ${pending.length} local record(s) safely preserved offline until 17 December activation.',
      );
    }

    final online = await connectivityProbe.isOnline();
    if (!online) {
      return DynamoDbSyncResult(
        outcome: DynamoDbSyncOutcome.deferredOffline,
        summary: _local.getSyncSummary(),
        message:
            'Device offline: ${pending.length} record(s) kept in local Hive queue for automatic retry.',
      );
    }

    final batch = await _local.createPayloadBatch(
      userId: userId,
      deviceId: deviceId,
      timezone: timezone,
      monitoringStatus: monitoringStatus,
      deviceStatus: deviceStatus,
      maxRecords: maxRecords,
    );

    try {
      await _dynamoRepo.uploadMonitoringPayload(
        batch.payload,
        caregiverUserId: caregiverUserId,
      );
      await _local.markAsSynced(
        batchId: batch.batchId,
        recordIds: batch.recordIds,
      );
      return DynamoDbSyncResult(
        outcome: DynamoDbSyncOutcome.synced,
        batchId: batch.batchId,
        syncedRecordCount: batch.recordIds.length,
        summary: _local.getSyncSummary(),
        message:
            'Synchronized batch ${batch.batchId} (${batch.recordIds.length} record(s)) to DynamoDB.',
      );
    } on DynamoDbPreparationModeException catch (e) {
      await _local.markAsFailed(
        batchId: batch.batchId,
        errorMessage: e.message,
      );
      await _local.retryFailedRecords();
      return DynamoDbSyncResult(
        outcome: DynamoDbSyncOutcome.blockedPreparationMode,
        batchId: batch.batchId,
        summary: _local.getSyncSummary(),
        message: e.message,
      );
    } catch (e) {
      await _local.markAsFailed(
        batchId: batch.batchId,
        errorMessage: e.toString(),
      );
      return DynamoDbSyncResult(
        outcome: DynamoDbSyncOutcome.failedRetryable,
        batchId: batch.batchId,
        summary: _local.getSyncSummary(),
        message: 'DynamoDB sync failed and queued for retry: $e',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Delegate DataSyncRepository methods to durable local queue
  // ---------------------------------------------------------------------------

  @override
  Future<void> enqueueRecords({
    required SyncRecordType recordType,
    required List<String> recordIds,
  }) => _local.enqueueRecords(recordType: recordType, recordIds: recordIds);

  @override
  Future<List<SyncQueueEntry>> getPendingRecords({int limit = 100}) =>
      _local.getPendingRecords(limit: limit);

  @override
  Future<SyncBatchRecord> createPayloadBatch({
    required String userId,
    required String deviceId,
    required String timezone,
    required MonitoringStatusModel monitoringStatus,
    required DeviceStatusModel deviceStatus,
    int maxRecords = 100,
  }) => _local.createPayloadBatch(
    userId: userId,
    deviceId: deviceId,
    timezone: timezone,
    monitoringStatus: monitoringStatus,
    deviceStatus: deviceStatus,
    maxRecords: maxRecords,
  );

  @override
  Future<void> markAsSynced({
    required String batchId,
    List<String>? recordIds,
  }) => _local.markAsSynced(batchId: batchId, recordIds: recordIds);

  @override
  Future<void> markAsFailed({
    required String batchId,
    required String errorMessage,
  }) => _local.markAsFailed(batchId: batchId, errorMessage: errorMessage);

  @override
  Future<List<SyncBatchRecord>> retryFailedRecords() =>
      _local.retryFailedRecords();

  @override
  List<SyncBatchRecord> getAllBatches() => _local.getAllBatches();

  @override
  SyncSummary getSyncSummary() => _local.getSyncSummary();
}
