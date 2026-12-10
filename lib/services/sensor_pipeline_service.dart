import 'package:nightwatch/core/configuration/app_config.dart';
import 'package:nightwatch/core/configuration/sensor_config.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_data_repository.dart';
import 'package:nightwatch/services/activity_analysis_service.dart';
import 'package:nightwatch/services/json_export_service.dart';

/// Connects raw [SensorReadingModel] batches from `SensorService` to local
/// storage, periodic activity aggregation, retention pruning, and JSON export:
///
/// `SensorService -> SensorReadingModel -> SensorDataRepository -> Local Storage -> JsonExportService`
class SensorPipelineService {
  SensorPipelineService({
    required SensorDataRepository sensorDataRepository,
    required ActivitySummaryRepository activitySummaryRepository,
    required SafetyEventRepository safetyEventRepository,
    required CheckInRepository checkInRepository,
    required DataSyncRepository dataSyncRepository,
    required JsonExportService jsonExportService,
    ActivityAnalysisService? activityAnalysisService,
    this.deviceId = 'device_001',
  }) : _sensorRepo = sensorDataRepository,
       _summaryRepo = activitySummaryRepository,
       _eventRepo = safetyEventRepository,
       _checkInRepo = checkInRepository,
       _syncRepo = dataSyncRepository,
       _exportService = jsonExportService,
       _activityAnalysisService =
           activityAnalysisService ?? const ActivityAnalysisService();

  final SensorDataRepository _sensorRepo;
  final ActivitySummaryRepository _summaryRepo;
  final SafetyEventRepository _eventRepo;
  final CheckInRepository _checkInRepo;
  final DataSyncRepository _syncRepo;
  final JsonExportService _exportService;
  final ActivityAnalysisService _activityAnalysisService;
  final String deviceId;

  /// Persists a batch of real/structured sensor readings into Hive and marks
  /// their IDs in the local sync queue.
  Future<void> ingestBatch(List<SensorReadingModel> batch) async {
    if (batch.isEmpty) return;
    await _sensorRepo.saveBatch(batch);
    await _syncRepo.enqueueRecords(
      recordType: SyncRecordType.sensorReading,
      recordIds: batch.map((r) => r.recordId).toList(growable: false),
    );
  }

  /// Aggregates raw sensor samples within `[windowStart, windowEnd]` into an
  /// [ActivitySummaryModel] and enforces retention limits so raw high-frequency
  /// samples do not grow unbounded on the phone.
  Future<ActivitySummaryModel?> aggregateAndPrune({
    required String userId,
    required DateTime windowStart,
    required DateTime windowEnd,
    required SensorConfig config,
  }) async {
    final readings = _sensorRepo.getReadingsInRange(
      start: windowStart,
      end: windowEnd,
      userId: userId,
    );

    ActivitySummaryModel? summary;
    if (readings.isNotEmpty) {
      final analysis = _activityAnalysisService.analyzeWindow(
        userId: userId,
        windowStart: windowStart,
        windowEnd: windowEnd,
        readings: readings,
      );
      summary = analysis.summary;
      await _summaryRepo.saveSummary(summary);
      await _syncRepo.enqueueRecords(
        recordType: SyncRecordType.activitySummary,
        recordIds: [summary.summaryId],
      );
    }

    // Retention control: remove expired raw samples outside retention horizon.
    final cutoff = DateTime.now().toUtc().subtract(
      Duration(minutes: config.rawRetentionMinutes),
    );
    await _sensorRepo.pruneOlderThan(cutoff);

    return summary;
  }

  Future<JsonExportResult> exportStoredSensorReadings({
    required String userId,
    int limit = 200,
  }) {
    final readings = _sensorRepo.getRecentReadings(
      userId: userId,
      limit: limit,
    );
    return _exportService.exportSensorReadings(readings, userId: userId);
  }

  Future<JsonExportResult> exportCompleteMonitoringPayload({
    required String userId,
    required MonitoringState monitoringState,
    String platform = 'android',
    String networkStatus = 'online',
  }) {
    final readings = _sensorRepo.getRecentReadings(userId: userId, limit: 100);
    final summaries = _summaryRepo.getSummaries(userId: userId, limit: 25);
    final events = _eventRepo.getEvents(userId: userId, limit: 25);
    final checkIns = _checkInRepo.getCheckIns(userId: userId, limit: 25);

    final payload = MonitoringPayloadModel.create(
      userId: userId,
      deviceId: deviceId,
      timezone: AppConstants.defaultTimezone,
      monitoringStatus: monitoringState,
      sensorReadings: readings,
      activitySummaries: summaries,
      safetyEvents: events,
      checkIns: checkIns,
      deviceStatus: DeviceStatusModel.create(
        deviceId: deviceId,
        platform: platform,
        appVersion: AppConfig.development.environmentName == 'development'
            ? '1.0.0+1'
            : '1.0.0',
        networkStatus: networkStatus,
      ),
    );
    return _exportService.exportMonitoringPayload(payload);
  }
}
