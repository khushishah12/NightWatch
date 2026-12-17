import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/caregiver_profile_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/connection_models.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/elderly_profile_model.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/user_model.dart';
import 'package:nightwatch/services/dynamodb_schema.dart';
import 'package:nightwatch/services/dynamodb_service.dart';

/// Aggregated snapshot of NightWatch records for a single selected calendar date.
class DailyNightWatchRecords {
  const DailyNightWatchRecords({
    required this.userId,
    required this.date,
    required this.activitySummaries,
    required this.safetyEvents,
    required this.checkIns,
    required this.sensorReadingsPage,
  });

  final String userId;
  final DateTime date;
  final List<ActivitySummaryModel> activitySummaries;
  final List<SafetyEventModel> safetyEvents;
  final List<CheckInModel> checkIns;
  final DynamoDbPagedResult<SensorReadingModel> sensorReadingsPage;
}

/// High-level NightWatch repository backed by [DynamoDBService], handling all
/// 8 data categories, date-filtered queries, caregiver GSIs, pagination,
/// batch sensor uploads, and idempotent writes.
class DynamoDBRepository {
  DynamoDBRepository({
    required DynamoDBService service,
    DynamoDbSchemaMapper? mapper,
  }) : _service = service,
       _mapper =
           mapper ?? DynamoDbSchemaMapper(retention: service.config.retention);

  final DynamoDBService _service;
  final DynamoDbSchemaMapper _mapper;

  String get _recordsTable => _service.config.tables.recordsTable;
  String get _sensorsTable => _service.config.tables.sensorReadingsTable;

  // ---------------------------------------------------------------------------
  // 1. User Profiles (Account, Elderly, Caregiver)
  // ---------------------------------------------------------------------------

  Future<void> saveUser(UserModel user) async {
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.userToItem(user),
      onlyIfAbsent: false,
    );
  }

  Future<UserModel?> getUser(String userId) async {
    final raw = await _service.getItem(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(userId),
      sk: DynamoDbSchemaMapper.skUserAccount,
    );
    return raw == null ? null : _mapper.userFromItem(raw);
  }

  Future<void> saveElderlyProfile(ElderlyProfileModel profile) async {
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.elderlyProfileToItem(profile),
      onlyIfAbsent: false,
    );
  }

  Future<ElderlyProfileModel?> getElderlyProfile(String userId) async {
    final raw = await _service.getItem(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(userId),
      sk: DynamoDbSchemaMapper.skElderlyProfile,
    );
    return raw == null ? null : _mapper.elderlyProfileFromItem(raw);
  }

  Future<void> saveCaregiverProfile(CaregiverProfileModel profile) async {
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.caregiverProfileToItem(profile),
      onlyIfAbsent: false,
    );
  }

  Future<CaregiverProfileModel?> getCaregiverProfile(String userId) async {
    final raw = await _service.getItem(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(userId),
      sk: DynamoDbSchemaMapper.skCaregiverProfile,
    );
    return raw == null ? null : _mapper.caregiverProfileFromItem(raw);
  }

  // ---------------------------------------------------------------------------
  // 2. Elderly–Caregiver Connections & Consent
  // ---------------------------------------------------------------------------

  Future<void> saveFamilyConnection(FamilyConnectionModel connection) async {
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.connectionToItem(connection),
      onlyIfAbsent: false,
    );
  }

  Future<void> saveConnectionCode(ConnectionCodeModel codeModel) async {
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.connectionCodeToItem(codeModel),
      onlyIfAbsent: false,
    );
  }

  Future<void> updateConnectionConsent({
    required String elderlyUserId,
    required String caregiverUserId,
    required String connectionId,
    required ConnectionLinkStatus status,
    bool? shareCheckIns,
    bool? shareActivitySummaries,
    bool? shareIncidentAlerts,
    bool? shareDeviceStatus,
    DateTime? now,
  }) async {
    final tsIso = DateTimeUtils.toUtcIsoString((now ?? DateTime.now()).toUtc());
    await _service.updateFields(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(elderlyUserId),
      sk: DynamoDbSchemaMapper.connectionSk(caregiverUserId, connectionId),
      fields: {
        'status': status.id,
        'gsi1sk': 'CONN#${status.id}#$elderlyUserId#$connectionId',
        'gsi2sk': '$tsIso#$connectionId',
        'updated_at': tsIso,
        'share_check_ins': ?shareCheckIns,
        'share_activity_summaries': ?shareActivitySummaries,
        'share_incident_alerts': ?shareIncidentAlerts,
        'share_device_status': ?shareDeviceStatus,
      },
    );
  }

  Future<List<FamilyConnectionModel>> getConnectionsForElderly(
    String elderlyUserId,
  ) async {
    final res = await _service.query(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(elderlyUserId),
      skPrefix: 'CONN#',
      limit: _service.config.defaultPageSize,
    );
    return res.items.map(_mapper.connectionFromItem).toList(growable: false);
  }

  Future<List<FamilyConnectionModel>> getConnectionsForCaregiver(
    String caregiverUserId, {
    ConnectionLinkStatus? statusFilter,
  }) async {
    final res = await _service.query(
      tableName: _recordsTable,
      indexName: _service.config.tables.gsi1CaregiverIndex,
      pk: DynamoDbSchemaMapper.caregiverPk(caregiverUserId),
      skPrefix: statusFilter != null ? 'CONN#${statusFilter.id}#' : 'CONN#',
      limit: _service.config.defaultPageSize,
    );
    return res.items.map(_mapper.connectionFromItem).toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // 3. Sensor Readings (Batch Writes & Paginated Date Retrieval)
  // ---------------------------------------------------------------------------

  Future<DynamoDbBatchWriteResult> batchSaveSensorReadings(
    List<SensorReadingModel> readings,
  ) async {
    final encoded = readings.map(_mapper.sensorReadingToItem).toList(
      growable: false,
    );
    return _service.batchPutItems(tableName: _sensorsTable, items: encoded);
  }

  Future<DynamoDbPagedResult<SensorReadingModel>> getSensorReadingsForDate({
    required String userId,
    required DateTime date,
    SensorType? sensorType,
    int? pageSize,
    Map<String, dynamic>? exclusiveStartKey,
    bool matchLocalCalendarDay = true,
  }) async {
    final resolvedLimit = pageSize ?? _service.config.defaultPageSize;

    if (!matchLocalCalendarDay) {
      final dateKey = DynamoDbSchemaMapper.calendarDateKey(date);
      final pk = sensorType == null
          ? DynamoDbSchemaMapper.sensorDatePk(userId, dateKey)
          : DynamoDbSchemaMapper.sensorTypeDateGsiPk(
              userId,
              sensorType,
              dateKey,
            );
      final page = await _service.query(
        tableName: _sensorsTable,
        indexName: sensorType == null
            ? null
            : _service.config.tables.gsi1SensorTypeDateIndex,
        pk: pk,
        skPrefix: 'TS#',
        limit: resolvedLimit,
        exclusiveStartKey: exclusiveStartKey,
      );
      return DynamoDbPagedResult<SensorReadingModel>(
        items: page.items.map(_mapper.sensorReadingFromItem).toList(
          growable: false,
        ),
        lastEvaluatedKey: page.lastEvaluatedKey,
        scannedCount: page.scannedCount,
      );
    }

    // Covering 1 or 2 UTC date partitions for the local calendar day [00:00..24:00)
    final startLocal = DateTime(date.year, date.month, date.day);
    final endLocal = startLocal.add(const Duration(days: 1));
    final startIso = DateTimeUtils.toUtcIsoString(startLocal.toUtc());
    final endIso = DateTimeUtils.toUtcIsoString(endLocal.toUtc());
    final dateKeys = DynamoDbSchemaMapper.utcDateKeysForLocalDate(date);

    if (dateKeys.length == 1) {
      final dateKey = dateKeys.first;
      final pk = sensorType == null
          ? DynamoDbSchemaMapper.sensorDatePk(userId, dateKey)
          : DynamoDbSchemaMapper.sensorTypeDateGsiPk(
              userId,
              sensorType,
              dateKey,
            );
      final page = await _service.query(
        tableName: _sensorsTable,
        indexName: sensorType == null
            ? null
            : _service.config.tables.gsi1SensorTypeDateIndex,
        pk: pk,
        skStart: 'TS#$startIso',
        skEnd: 'TS#$endIso',
        limit: resolvedLimit,
        exclusiveStartKey: exclusiveStartKey,
      );
      return DynamoDbPagedResult<SensorReadingModel>(
        items: page.items
            .map(_mapper.sensorReadingFromItem)
            .where(
              (r) =>
                  !r.timestamp.toUtc().isBefore(startLocal.toUtc()) &&
                  r.timestamp.toUtc().isBefore(endLocal.toUtc()),
            )
            .toList(growable: false),
        lastEvaluatedKey: page.lastEvaluatedKey,
        scannedCount: page.scannedCount,
      );
    }

    // Two UTC date partitions overlap the local day: paginate across them cleanly.
    final collected = <SensorReadingModel>[];
    var scanned = 0;
    Map<String, dynamic>? lastKey;

    for (var i = 0; i < dateKeys.length; i++) {
      if (collected.length >= resolvedLimit) break;
      final remaining = resolvedLimit - collected.length;
      final keyForPartition = dateKeys[i];
      final pk = sensorType == null
          ? DynamoDbSchemaMapper.sensorDatePk(userId, keyForPartition)
          : DynamoDbSchemaMapper.sensorTypeDateGsiPk(
              userId,
              sensorType,
              keyForPartition,
            );

      final startKeyForCall =
          (i == 0 && exclusiveStartKey != null && exclusiveStartKey['pk'] == pk) ||
                  (i > 0 && exclusiveStartKey != null && exclusiveStartKey['pk'] == pk)
              ? exclusiveStartKey
              : null;

      final page = await _service.query(
        tableName: _sensorsTable,
        indexName: sensorType == null
            ? null
            : _service.config.tables.gsi1SensorTypeDateIndex,
        pk: pk,
        skStart: 'TS#$startIso',
        skEnd: 'TS#$endIso',
        limit: remaining,
        exclusiveStartKey: startKeyForCall,
      );
      scanned += page.scannedCount;
      collected.addAll(
        page.items
            .map(_mapper.sensorReadingFromItem)
            .where(
              (r) =>
                  !r.timestamp.toUtc().isBefore(startLocal.toUtc()) &&
                  r.timestamp.toUtc().isBefore(endLocal.toUtc()),
            ),
      );
      if (page.hasMore) {
        lastKey = page.lastEvaluatedKey;
        break;
      }
    }

    return DynamoDbPagedResult<SensorReadingModel>(
      items: collected,
      lastEvaluatedKey: lastKey,
      scannedCount: scanned,
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Activity Summaries
  // ---------------------------------------------------------------------------

  Future<bool> saveActivitySummary(ActivitySummaryModel summary) {
    return _service.putItem(
      tableName: _recordsTable,
      item: _mapper.activitySummaryToItem(summary),
      onlyIfAbsent: true,
    );
  }

  Future<List<ActivitySummaryModel>> getActivitySummariesForDate({
    required String userId,
    required DateTime date,
  }) async {
    final items = await _queryDailyRecordsByPrefix(
      userId: userId,
      date: date,
      skPrefix: 'ACTIVITY#',
    );
    final startLocal = DateTime(date.year, date.month, date.day).toUtc();
    final endLocal = DateTime(date.year, date.month, date.day)
        .add(const Duration(days: 1))
        .toUtc();
    return items
        .map(_mapper.activitySummaryFromItem)
        .where(
          (s) =>
              !s.windowStart.toUtc().isBefore(startLocal) &&
              s.windowStart.toUtc().isBefore(endLocal),
        )
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // 5. Safety Events & Incident Acknowledgement / Resolution
  // ---------------------------------------------------------------------------

  Future<bool> saveSafetyEvent(
    SafetyEventModel event, {
    String? caregiverUserId,
  }) {
    return _service.putItem(
      tableName: _recordsTable,
      item: _mapper.safetyEventToItem(event, caregiverUserId: caregiverUserId),
      onlyIfAbsent: true,
    );
  }

  Future<void> updateSafetyEventIncidentStatus(SafetyEventModel event) async {
    final dateKey = DynamoDbSchemaMapper.utcDateKey(event.timestamp);
    await _service.updateFields(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userDatePk(event.userId, dateKey),
      sk: DynamoDbSchemaMapper.safetyEventSk(event.timestamp, event.eventId),
      fields: {
        'acknowledged': event.acknowledged,
        'resolved': event.resolved,
        'requires_caregiver_attention': event.requiresCaregiverAttention,
        if (event.welfareCheckResponse != null)
          'welfare_check_response': event.welfareCheckResponse,
        if (event.welfareCheckRespondedAt != null)
          'welfare_check_responded_at': DateTimeUtils.toUtcIsoString(
            event.welfareCheckRespondedAt!,
          ),
        if (event.acknowledgedAt != null)
          'acknowledged_at': DateTimeUtils.toUtcIsoString(event.acknowledgedAt!),
        if (event.resolvedAt != null)
          'resolved_at': DateTimeUtils.toUtcIsoString(event.resolvedAt!),
      },
    );
  }

  Future<List<SafetyEventModel>> getSafetyEventsForDate({
    required String userId,
    required DateTime date,
  }) async {
    final items = await _queryDailyRecordsByPrefix(
      userId: userId,
      date: date,
      skPrefix: 'EVENT#',
    );
    final startLocal = DateTime(date.year, date.month, date.day).toUtc();
    final endLocal = DateTime(date.year, date.month, date.day)
        .add(const Duration(days: 1))
        .toUtc();
    return items
        .map(_mapper.safetyEventFromItem)
        .where(
          (e) =>
              !e.timestamp.toUtc().isBefore(startLocal) &&
              e.timestamp.toUtc().isBefore(endLocal),
        )
        .toList(growable: false);
  }

  Future<DynamoDbPagedResult<SafetyEventModel>> getRecentSafetyEvents({
    required String userId,
    int limit = 25,
    Map<String, dynamic>? exclusiveStartKey,
  }) async {
    final page = await _service.query(
      tableName: _recordsTable,
      indexName: _service.config.tables.gsi2UserTimelineIndex,
      pk: DynamoDbSchemaMapper.userTimelineGsiPk(userId, 'SAFETY_EVENT'),
      limit: limit,
      exclusiveStartKey: exclusiveStartKey,
      scanIndexForward: false,
    );
    return DynamoDbPagedResult<SafetyEventModel>(
      items: page.items.map(_mapper.safetyEventFromItem).toList(growable: false),
      lastEvaluatedKey: page.lastEvaluatedKey,
      scannedCount: page.scannedCount,
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Welfare Check-ins
  // ---------------------------------------------------------------------------

  Future<bool> saveCheckIn(CheckInModel checkIn) {
    return _service.putItem(
      tableName: _recordsTable,
      item: _mapper.checkInToItem(checkIn),
      onlyIfAbsent: true,
    );
  }

  Future<List<CheckInModel>> getCheckInsForDate({
    required String userId,
    required DateTime date,
  }) async {
    final items = await _queryDailyRecordsByPrefix(
      userId: userId,
      date: date,
      skPrefix: 'CHECKIN#',
    );
    final startLocal = DateTime(date.year, date.month, date.day).toUtc();
    final endLocal = DateTime(date.year, date.month, date.day)
        .add(const Duration(days: 1))
        .toUtc();
    return items
        .map(_mapper.checkInFromItem)
        .where(
          (c) =>
              !c.timestamp.toUtc().isBefore(startLocal) &&
              c.timestamp.toUtc().isBefore(endLocal),
        )
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // 7. Device & Monitoring Status
  // ---------------------------------------------------------------------------

  Future<void> saveDeviceAndMonitoringStatus({
    required String userId,
    required DeviceStatusModel deviceStatus,
    required MonitoringStatusModel monitoringStatus,
    DateTime? lastSyncedAt,
  }) async {
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.deviceStatusToItem(
        userId: userId,
        deviceStatus: deviceStatus,
        lastSyncedAt: lastSyncedAt,
      ),
      onlyIfAbsent: false,
    );
    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.monitoringStatusToItem(monitoringStatus),
      onlyIfAbsent: false,
    );
  }

  Future<DeviceStatusModel?> getDeviceStatus({
    required String userId,
    required String deviceId,
  }) async {
    final raw = await _service.getItem(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(userId),
      sk: DynamoDbSchemaMapper.deviceStatusSk(deviceId),
    );
    return raw == null ? null : _mapper.deviceStatusFromItem(raw);
  }

  Future<MonitoringStatusModel?> getMonitoringStatus({
    required String userId,
    required String deviceId,
  }) async {
    final raw = await _service.getItem(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.userPk(userId),
      sk: DynamoDbSchemaMapper.monitoringStatusSk(deviceId),
    );
    return raw == null ? null : _mapper.monitoringStatusFromItem(raw);
  }

  // ---------------------------------------------------------------------------
  // 8. Notifications
  // ---------------------------------------------------------------------------

  Future<bool> saveNotification(NotificationModel notification) {
    return _service.putItem(
      tableName: _recordsTable,
      item: _mapper.notificationToItem(notification),
      onlyIfAbsent: true,
    );
  }

  Future<void> markNotificationRead(NotificationModel notification) async {
    final caregiverId = notification.resolvedCaregiverUserId;
    final tsIso = DateTimeUtils.toUtcIsoString(notification.createdAt);
    await _service.updateFields(
      tableName: _recordsTable,
      pk: DynamoDbSchemaMapper.caregiverPk(caregiverId),
      sk: DynamoDbSchemaMapper.notificationSk(
        notification.createdAt,
        notification.notificationId,
      ),
      fields: {
        'read': true,
        'gsi1sk': 'NOTIF#1#$tsIso#${notification.notificationId}',
      },
    );
  }

  Future<DynamoDbPagedResult<NotificationModel>> getCaregiverNotifications({
    required String caregiverUserId,
    bool unreadOnly = false,
    int limit = 50,
    Map<String, dynamic>? exclusiveStartKey,
  }) async {
    final page = await _service.query(
      tableName: _recordsTable,
      indexName: unreadOnly ? _service.config.tables.gsi1CaregiverIndex : null,
      pk: DynamoDbSchemaMapper.caregiverPk(caregiverUserId),
      skPrefix: unreadOnly ? 'NOTIF#0#' : 'NOTIF#',
      limit: limit,
      exclusiveStartKey: exclusiveStartKey,
      scanIndexForward: false,
    );
    return DynamoDbPagedResult<NotificationModel>(
      items: page.items.map(_mapper.notificationFromItem).toList(growable: false),
      lastEvaluatedKey: page.lastEvaluatedKey,
      scannedCount: page.scannedCount,
    );
  }

  // ---------------------------------------------------------------------------
  // Full Daily Snapshot & MonitoringPayload Batch Upload
  // ---------------------------------------------------------------------------

  Future<DailyNightWatchRecords> getDailyBundleForDate({
    required String userId,
    required DateTime date,
    int sensorPageSize = 50,
  }) async {
    final summaries = await getActivitySummariesForDate(
      userId: userId,
      date: date,
    );
    final events = await getSafetyEventsForDate(userId: userId, date: date);
    final checkIns = await getCheckInsForDate(userId: userId, date: date);
    final sensors = await getSensorReadingsForDate(
      userId: userId,
      date: date,
      pageSize: sensorPageSize,
    );
    return DailyNightWatchRecords(
      userId: userId,
      date: date,
      activitySummaries: summaries,
      safetyEvents: events,
      checkIns: checkIns,
      sensorReadingsPage: sensors,
    );
  }

  /// Persists a complete [MonitoringPayloadModel] into DynamoDB using bounded
  /// batch writes for sensor readings and idempotent conditional puts for events,
  /// summaries, check-ins, and payload receipt, plus latest device/monitoring state.
  Future<void> uploadMonitoringPayload(
    MonitoringPayloadModel payload, {
    String? caregiverUserId,
  }) async {
    if (payload.sensorReadings.isNotEmpty) {
      final batchResult = await batchSaveSensorReadings(payload.sensorReadings);
      if (!batchResult.allWritten) {
        throw DynamoDbOperationException(
          '${batchResult.unprocessedItems.length} sensor readings remained unprocessed.',
          isRetryable: true,
        );
      }
    }

    for (final summary in payload.activitySummaries) {
      await saveActivitySummary(summary);
    }

    for (final event in payload.safetyEvents) {
      await saveSafetyEvent(event, caregiverUserId: caregiverUserId);
    }

    for (final checkIn in payload.checkIns) {
      await saveCheckIn(checkIn);
    }

    await saveDeviceAndMonitoringStatus(
      userId: payload.userId,
      deviceStatus: payload.deviceStatus,
      monitoringStatus: MonitoringStatusModel.create(
        userId: payload.userId,
        deviceId: payload.deviceId,
        status: payload.monitoringStatus,
        updatedAt: payload.generatedAt,
      ),
      lastSyncedAt: DateTime.now().toUtc(),
    );

    await _service.putItem(
      tableName: _recordsTable,
      item: _mapper.monitoringPayloadSummaryToItem(payload),
      onlyIfAbsent: true,
    );
  }

  Future<List<Map<String, dynamic>>> _queryDailyRecordsByPrefix({
    required String userId,
    required DateTime date,
    required String skPrefix,
  }) async {
    final dateKeys = DynamoDbSchemaMapper.utcDateKeysForLocalDate(date);
    final results = <Map<String, dynamic>>[];

    for (final key in dateKeys) {
      Map<String, dynamic>? cursor;
      do {
        final page = await _service.query(
          tableName: _recordsTable,
          pk: DynamoDbSchemaMapper.userDatePk(userId, key),
          skPrefix: skPrefix,
          limit: _service.config.defaultPageSize,
          exclusiveStartKey: cursor,
        );
        results.addAll(page.items);
        cursor = page.lastEvaluatedKey;
      } while (cursor != null && cursor.isNotEmpty);
    }
    return results;
  }
}
