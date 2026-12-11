import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';

/// Response returned by the ingestion API only after durable storage acceptance.
class IngestionAckResponse {
  const IngestionAckResponse({
    required this.accepted,
    required this.durablyStored,
    this.duplicateIgnored = false,
    this.acceptedRecordIds = const [],
    this.sqsMessageId,
    this.errorMessage,
  });

  final bool accepted;
  final bool durablyStored;
  final bool duplicateIgnored;
  final List<String> acceptedRecordIds;
  final String? sqsMessageId;
  final String? errorMessage;

  bool get isDurableSuccess => accepted && durablyStored;
}

/// Checks whether network connectivity has returned so queued records can retry.
abstract class NetworkConnectivityProbe {
  Future<bool> isOnline();
}

class AndroidNetworkConnectivityProbe implements NetworkConnectivityProbe {
  AndroidNetworkConnectivityProbe({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('com.nightwatch.nightwatch/sensors');

  final MethodChannel _channel;

  @override
  Future<bool> isOnline() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('isNetworkConnected') ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// Boundary for submitting versioned payload batches to an ingestion backend.
abstract class IngestionTransportClient {
  Future<IngestionAckResponse> submitBatch(SyncBatchRecord batch);
}

/// Local in-process simulator modeling the Idempotent API -> SQS -> S3/DLQ
/// guarantees without making unauthorized remote HTTP requests.
class LocalIdempotentSqsPipeline implements IngestionTransportClient {
  final Set<String> _acceptedUniqueIds = <String>{};
  final List<Map<String, dynamic>> sqsBuffer = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> s3StoredRecords = <Map<String, dynamic>>[];
  bool simulateTransientFailure = false;

  Set<String> get acceptedUniqueIds => Set.unmodifiable(_acceptedUniqueIds);

  @override
  Future<IngestionAckResponse> submitBatch(SyncBatchRecord batch) async {
    if (simulateTransientFailure) {
      return const IngestionAckResponse(
        accepted: false,
        durablyStored: false,
        errorMessage: 'Simulated ingestion failure before durable SQS write.',
      );
    }

    final newlyAccepted = <String>[];
    var duplicateCount = 0;

    for (final event in batch.payload.safetyEvents) {
      if (_acceptedUniqueIds.contains(event.eventId)) {
        duplicateCount++;
      } else {
        _acceptedUniqueIds.add(event.eventId);
        newlyAccepted.add(event.eventId);
        sqsBuffer.add({
          'sqs_message_id': 'sqs_${batch.batchId}_${event.eventId}',
          'event_id': event.eventId,
          'payload': event.toJson(),
        });
        s3StoredRecords.add(event.toJson());
      }
    }

    for (final id in batch.recordIds) {
      if (_acceptedUniqueIds.add(id)) {
        newlyAccepted.add(id);
      }
    }

    return IngestionAckResponse(
      accepted: true,
      durablyStored: true,
      duplicateIgnored: duplicateCount > 0 && newlyAccepted.isEmpty,
      acceptedRecordIds: newlyAccepted,
      sqsMessageId: 'sqs-${batch.batchId}',
    );
  }
}

/// Durable Android local queue orchestrator guaranteeing:
/// 1) Unique event IDs prevent duplicate storage/enqueues.
/// 2) Offline records stay durably in Hive until connectivity returns.
/// 3) Local records are marked synced ONLY when the API confirms durable storage.
/// 4) Repeated failures transition into a Dead-Letter state (`dead_letter`)
///    while retryable failed batches retry automatically when connectivity returns.
class DurableIngestionQueueService {
  DurableIngestionQueueService({
    required DataSyncRepository syncRepository,
    required IngestionTransportClient transportClient,
    required NetworkConnectivityProbe connectivityProbe,
  }) : _syncRepo = syncRepository,
       _client = transportClient,
       _connectivity = connectivityProbe;

  final DataSyncRepository _syncRepo;
  final IngestionTransportClient _client;
  final NetworkConnectivityProbe _connectivity;

  Future<void> enqueueUniqueEvent(SafetyEventModel event) {
    return _syncRepo.enqueueRecords(
      recordType: SyncRecordType.safetyEvent,
      recordIds: [event.eventId],
    );
  }

  /// Retries failed records and flushes pending records when connectivity returns.
  /// Marks a batch synced ONLY if [IngestionAckResponse.isDurableSuccess] is true.
  Future<IngestionFlushReport> flushWhenConnected({
    required String userId,
    String deviceId = 'device_001',
    String timezone = AppConstants.defaultTimezone,
    MonitoringState monitoringState = MonitoringState.active,
  }) async {
    final online = await _connectivity.isOnline();
    if (!online) {
      return IngestionFlushReport(
        online: false,
        syncedBatchCount: 0,
        failedBatchCount: 0,
        summary: _syncRepo.getSyncSummary(),
      );
    }

    // Re-queue transient failures for retry when connectivity is available.
    await _syncRepo.retryFailedRecords();

    final pending = await _syncRepo.getPendingRecords(limit: 100);
    if (pending.isEmpty) {
      return IngestionFlushReport(
        online: true,
        syncedBatchCount: 0,
        failedBatchCount: 0,
        summary: _syncRepo.getSyncSummary(),
      );
    }

    final batch = await _syncRepo.createPayloadBatch(
      userId: userId,
      deviceId: deviceId,
      timezone: timezone,
      monitoringStatus: MonitoringStatusModel.create(
        userId: userId,
        deviceId: deviceId,
        status: monitoringState,
      ),
      deviceStatus: DeviceStatusModel.create(
        deviceId: deviceId,
        networkStatus: 'online',
      ),
    );

    final ack = await _client.submitBatch(batch);
    if (ack.isDurableSuccess) {
      await _syncRepo.markAsSynced(
        batchId: batch.batchId,
        recordIds: batch.recordIds,
      );
      return IngestionFlushReport(
        online: true,
        syncedBatchCount: 1,
        failedBatchCount: 0,
        lastAck: ack,
        summary: _syncRepo.getSyncSummary(),
      );
    } else {
      await _syncRepo.markAsFailed(
        batchId: batch.batchId,
        errorMessage:
            ack.errorMessage ?? 'API did not confirm durable storage.',
      );
      return IngestionFlushReport(
        online: true,
        syncedBatchCount: 0,
        failedBatchCount: 1,
        lastAck: ack,
        summary: _syncRepo.getSyncSummary(),
      );
    }
  }
}

class IngestionFlushReport {
  const IngestionFlushReport({
    required this.online,
    required this.syncedBatchCount,
    required this.failedBatchCount,
    this.lastAck,
    required this.summary,
  });

  final bool online;
  final int syncedBatchCount;
  final int failedBatchCount;
  final IngestionAckResponse? lastAck;
  final SyncSummary summary;
}
