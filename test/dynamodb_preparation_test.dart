import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nightwatch/core/configuration/dynamodb_config.dart';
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
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/dynamodb_data_sync_repository.dart';
import 'package:nightwatch/repositories/dynamodb_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/services/durable_ingestion_queue_service.dart';
import 'package:nightwatch/services/dynamodb_attribute_codec.dart';
import 'package:nightwatch/services/dynamodb_service.dart';
import 'package:nightwatch/storage/local_database_service.dart';

class _TestConnectivityProbe implements NetworkConnectivityProbe {
  bool online = true;

  @override
  Future<bool> isOnline() async => online;
}

class _TestCredentialsProvider implements DynamoDbCredentialsProvider {
  @override
  Future<DynamoDbRuntimeCredentials?> getCredentials() async =>
      const DynamoDbRuntimeCredentials(
        accessKeyId: 'TEST_ONLY_NON_REAL_KEY',
        secretAccessKey: 'TEST_ONLY_NON_REAL_SECRET',
        sessionToken: 'TEST_SESSION_TOKEN',
      );
}

void main() {
  late Directory hiveDir;
  late LocalDatabaseService db;

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('nightwatch_ddb_test_');
    Hive.init(hiveDir.path);
    db = LocalDatabaseService.inMemory();
  });

  tearDownAll(() async {
    try {
      await Hive.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      if (hiveDir.existsSync()) {
        await hiveDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  setUp(() async {
    await db.clearAll();
  });

  group('DynamoDB Preparation Guard, Codec & SigV4 Signer', () {
    test(
      'Preparation Mode blocks live AWS calls cleanly without embedded credentials',
      () async {
        final defaultService = DynamoDBService(config: DynamoDbConfig.preparation);
        expect(DynamoDbConfig.preparation.enabled, isFalse);
        expect(DynamoDbConfig.preparation.preparationMode, isTrue);
        expect(
          await const UnconfiguredDynamoDbCredentialsProvider().getCredentials(),
          isNull,
        );

        await expectLater(
          defaultService.putItem(
            tableName: 'nightwatch_records',
            item: {'pk': 'USER#u1', 'sk': 'PROFILE#ACCOUNT'},
          ),
          throwsA(isA<DynamoDbPreparationModeException>()),
        );

        final httpTransport = HttpDynamoDbTransport(
          credentialsProvider: _TestCredentialsProvider(),
        );
        await expectLater(
          httpTransport.execute(
            config: DynamoDbConfig.preparation,
            action: 'Query',
            requestBody: const {},
          ),
          throwsA(isA<DynamoDbPreparationModeException>()),
        );
      },
    );

    test(
      'AttributeValue codec round-trips nested types and SigV4 builds signed headers',
      () {
        final raw = <String, dynamic>{
          'record_id': 'rec_001',
          'x': 9.81,
          'count': 42,
          'active': true,
          'tags': ['elderly', 'winter'],
          'meta': {'device': 'android', 'battery': 88},
        };
        final encoded = DynamoDbAttributeCodec.encodeItem(raw);
        expect(encoded['x'], {'N': '9.81'});
        expect(encoded['count'], {'N': '42'});
        expect(encoded['active'], {'BOOL': true});

        final decoded = DynamoDbAttributeCodec.decodeItem(encoded);
        expect(decoded['record_id'], 'rec_001');
        expect(decoded['x'], 9.81);
        expect(decoded['count'], 42);
        expect(decoded['active'], isTrue);
        expect(decoded['tags'], ['elderly', 'winter']);
        expect((decoded['meta'] as Map)['device'], 'android');

        final headers = DynamoDbSigV4Signer.signRequest(
          credentials: const DynamoDbRuntimeCredentials(
            accessKeyId: 'TESTKEY123',
            secretAccessKey: 'TESTSECRET456',
            sessionToken: 'TESTTOKEN789',
          ),
          region: 'ap-south-1',
          host: 'dynamodb.ap-south-1.amazonaws.com',
          targetOperation: 'DynamoDB_20120810.PutItem',
          bodyJson: '{"TableName":"nightwatch_records"}',
          timestampUtc: DateTime.utc(2026, 12, 17, 6, 0, 0),
        );
        expect(headers['X-Amz-Target'], 'DynamoDB_20120810.PutItem');
        expect(headers['X-Amz-Date'], '20261217T060000Z');
        expect(headers['X-Amz-Security-Token'], 'TESTTOKEN789');
        expect(
          headers['Authorization'],
          startsWith(
            'AWS4-HMAC-SHA256 Credential=TESTKEY123/20261217/ap-south-1/dynamodb/aws4_request',
          ),
        );
      },
    );
  });

  group('DynamoDBRepository Storage, Batching, GSIs, Pagination & Date Queries', () {
    late InMemoryDynamoDbTransport mockTransport;
    late DynamoDBService service;
    late DynamoDBRepository repo;

    setUp(() {
      mockTransport = InMemoryDynamoDbTransport();
      service = DynamoDBService(
        config: DynamoDbConfig.preparation,
        transport: mockTransport,
      );
      repo = DynamoDBRepository(service: service);
    });

    test(
      'Stores and retrieves profiles, caregiver connections (GSI1), notifications, and device/monitoring status',
      () async {
        final user = UserModel.create(
          id: 'elderly_101',
          fullName: 'Ramesh Patel',
          phoneNumber: '+91 98200 11223',
          email: 'ramesh@example.com',
          role: UserRole.elderly,
        );
        final elderlyProfile = ElderlyProfileModel.create(
          userId: user.id,
          fullName: user.fullName,
          phoneNumber: user.phoneNumber,
          address: 'Ahmedabad, Gujarat',
        );
        final caregiverProfile = CaregiverProfileModel.create(
          userId: 'cg_201',
          fullName: 'Priya Patel',
          relationshipToElderly: 'Daughter',
          phoneNumber: '+91 98111 22334',
          connectedElderlyIds: [user.id],
        );

        await repo.saveUser(user);
        await repo.saveElderlyProfile(elderlyProfile);
        await repo.saveCaregiverProfile(caregiverProfile);

        expect((await repo.getUser(user.id))?.fullName, 'Ramesh Patel');
        expect(
          (await repo.getElderlyProfile(user.id))?.address,
          'Ahmedabad, Gujarat',
        );
        expect(
          (await repo.getCaregiverProfile('cg_201'))?.relationshipToElderly,
          'Daughter',
        );

        final conn = FamilyConnectionModel.create(
          connectionId: 'conn_001',
          elderlyUserId: user.id,
          elderlyName: user.fullName,
          caregiverUserId: 'cg_201',
          caregiverName: 'Priya Patel',
          status: ConnectionLinkStatus.pending,
          isLocalDemo: false,
        );
        await repo.saveFamilyConnection(conn);
        await repo.updateConnectionConsent(
          elderlyUserId: user.id,
          caregiverUserId: 'cg_201',
          connectionId: 'conn_001',
          status: ConnectionLinkStatus.approved,
          shareActivitySummaries: true,
        );

        final cgApproved = await repo.getConnectionsForCaregiver(
          'cg_201',
          statusFilter: ConnectionLinkStatus.approved,
        );
        expect(cgApproved, hasLength(1));
        expect(cgApproved.first.elderlyName, 'Ramesh Patel');
        expect(cgApproved.first.isApproved, isTrue);

        final devStatus = DeviceStatusModel.create(
          deviceId: 'android_01',
          batteryLevel: 84,
          networkStatus: 'online',
        );
        final monStatus = MonitoringStatusModel.create(
          userId: user.id,
          deviceId: 'android_01',
          status: MonitoringState.active,
        );
        await repo.saveDeviceAndMonitoringStatus(
          userId: user.id,
          deviceStatus: devStatus,
          monitoringStatus: monStatus,
          lastSyncedAt: DateTime.utc(2026, 12, 17, 10, 0),
        );
        expect(
          (await repo.getDeviceStatus(userId: user.id, deviceId: 'android_01'))
              ?.batteryLevel,
          84,
        );
        expect(
          (await repo.getMonitoringStatus(
            userId: user.id,
            deviceId: 'android_01',
          ))?.status,
          MonitoringState.active,
        );

        final notif = NotificationModel.create(
          notificationId: 'notif_01',
          userId: 'cg_201',
          elderlyUserId: user.id,
          caregiverUserId: 'cg_201',
          eventType: SafetyEventType.unansweredWelfarePrompt,
          title: 'Welfare Check Unanswered',
          body: 'Please check in on Ramesh Patel.',
          severity: SafetyEventSeverity.high,
        );
        expect(await repo.saveNotification(notif), isTrue);
        expect(await repo.saveNotification(notif), isFalse); // Idempotent!

        final unread = await repo.getCaregiverNotifications(
          caregiverUserId: 'cg_201',
          unreadOnly: true,
        );
        expect(unread.items, hasLength(1));

        await repo.markNotificationRead(notif);
        final unreadAfter = await repo.getCaregiverNotifications(
          caregiverUserId: 'cg_201',
          unreadOnly: true,
        );
        expect(unreadAfter.items, isEmpty);
      },
    );

    test(
      'Batches >25 sensor readings, retries UnprocessedItems, paginates, and filters by selected date & sensorType',
      () async {
        mockTransport.simulateUnprocessedFirstBatchCount = 1;
        final targetDay = DateTime(2026, 12, 17);
        final otherDay = DateTime(2026, 12, 18);

        final readings = <SensorReadingModel>[
          for (var i = 0; i < 30; i++)
            SensorReadingModel.create(
              recordId: 'r_17_$i',
              userId: 'elderly_101',
              deviceId: 'dev_01',
              sensorType:
                  i.isEven ? SensorType.accelerometer : SensorType.gyroscope,
              timestamp: DateTime(2026, 12, 17, 9, i).toUtc(),
              x: i.toDouble(),
              y: 1.0,
              z: 9.8,
              dataSource: DataSource.realSensor,
            ),
          SensorReadingModel.create(
            recordId: 'r_18_0',
            userId: 'elderly_101',
            deviceId: 'dev_01',
            sensorType: SensorType.accelerometer,
            timestamp: DateTime(2026, 12, 18, 9, 0).toUtc(),
            x: 5.0,
            y: 0.0,
            z: 9.8,
            dataSource: DataSource.realSensor,
          ),
        ];

        final batchResult = await repo.batchSaveSensorReadings(readings);
        expect(batchResult.totalSubmitted, 31);
        expect(batchResult.writtenCount, 31);
        expect(batchResult.retriedChunks, greaterThanOrEqualTo(1));
        expect(batchResult.allWritten, isTrue);

        // Verify TTL attribute stored on raw sensor reading item
        final sampleRaw = mockTransport
                .tables[service.config.tables.sensorReadingsTable]?.values.first;
        expect(sampleRaw?['ttl_epoch'], isNotNull);

        // Pagination across Dec 17 readings (pageSize = 12)
        final page1 = await repo.getSensorReadingsForDate(
          userId: 'elderly_101',
          date: targetDay,
          pageSize: 12,
          matchLocalCalendarDay: false,
        );
        expect(page1.items, hasLength(12));
        expect(page1.hasMore, isTrue);

        final page2 = await repo.getSensorReadingsForDate(
          userId: 'elderly_101',
          date: targetDay,
          pageSize: 20,
          exclusiveStartKey: page1.lastEvaluatedKey,
          matchLocalCalendarDay: false,
        );
        expect(page2.items, hasLength(18));
        expect(page2.hasMore, isFalse);

        // Filter by SensorType via GSI1
        final gyroOnly = await repo.getSensorReadingsForDate(
          userId: 'elderly_101',
          date: targetDay,
          sensorType: SensorType.gyroscope,
          pageSize: 50,
          matchLocalCalendarDay: false,
        );
        expect(gyroOnly.items, hasLength(15));
        expect(
          gyroOnly.items.every((r) => r.sensorType == SensorType.gyroscope),
          isTrue,
        );

        // Ensure Dec 18 query excludes Dec 17 items
        final dec18 = await repo.getSensorReadingsForDate(
          userId: 'elderly_101',
          date: otherDay,
          matchLocalCalendarDay: false,
        );
        expect(dec18.items.map((e) => e.recordId), ['r_18_0']);
      },
    );

    test(
      'Supports date-filtered bundles & idempotent incident acknowledgement/resolution updates',
      () async {
        final d17 = DateTime(2026, 12, 17, 14, 0).toUtc();
        final d16 = DateTime(2026, 12, 16, 14, 0).toUtc();

        final summary17 = ActivitySummaryModel.create(
          summaryId: 'sum_17',
          userId: 'u_date',
          windowStart: d17,
          windowEnd: d17.add(const Duration(minutes: 1)),
          activityLevel: ActivityLevel.moderateMovement,
          movementScore: 22.0,
          stationaryDurationSeconds: 10,
          activeDurationSeconds: 50,
          classificationConfidence: 0.9,
          dataSource: DataSource.realSensor,
        );
        final event17 = SafetyEventModel.create(
          eventId: 'evt_17',
          userId: 'u_date',
          eventType: SafetyEventType.possibleFallLikeEvent,
          severity: SafetyEventSeverity.high,
          timestamp: d17,
          description: 'Sudden movement followed by stillness',
          detectionSource: 'safety_engine',
          dataSource: DataSource.realSensor,
        );
        final checkIn17 = CheckInModel.create(
          checkInId: 'chk_17',
          userId: 'u_date',
          timestamp: d17,
          status: 'okay',
        );
        final summary16 = ActivitySummaryModel.create(
          summaryId: 'sum_16',
          userId: 'u_date',
          windowStart: d16,
          windowEnd: d16.add(const Duration(minutes: 1)),
          activityLevel: ActivityLevel.stationary,
          movementScore: 1.0,
          stationaryDurationSeconds: 60,
          activeDurationSeconds: 0,
          classificationConfidence: 0.95,
          dataSource: DataSource.realSensor,
        );

        expect(await repo.saveActivitySummary(summary17), isTrue);
        expect(await repo.saveActivitySummary(summary17), isFalse); // Idempotent
        expect(await repo.saveSafetyEvent(event17), isTrue);
        expect(await repo.saveCheckIn(checkIn17), isTrue);
        expect(await repo.saveActivitySummary(summary16), isTrue);

        // Update incident ack & resolved status in DynamoDB
        final resolvedEvent = event17.copyWith(
          acknowledged: true,
          resolved: true,
          acknowledgedAt: d17.add(const Duration(minutes: 1)),
          resolvedAt: d17.add(const Duration(minutes: 3)),
        );
        await repo.updateSafetyEventIncidentStatus(resolvedEvent);

        final bundle17 = await repo.getDailyBundleForDate(
          userId: 'u_date',
          date: DateTime(2026, 12, 17),
        );
        expect(bundle17.activitySummaries.map((s) => s.summaryId), ['sum_17']);
        expect(bundle17.safetyEvents, hasLength(1));
        expect(bundle17.safetyEvents.first.acknowledged, isTrue);
        expect(bundle17.safetyEvents.first.resolved, isTrue);
        expect(bundle17.checkIns.map((c) => c.checkInId), ['chk_17']);

        final timeline = await repo.getRecentSafetyEvents(userId: 'u_date');
        expect(timeline.items.map((e) => e.eventId), ['evt_17']);
      },
    );
  });

  group('Offline-First DynamoDBDataSyncRepository Queue, Offline Deferral & Retry', () {
    test(
      'Preserves records offline in Hive, queues failed uploads, and retries into DynamoDB',
      () async {
        final sensorRepo = SensorReadingRepository(database: db);
        final summaryRepo = ActivitySummaryRepository(database: db);
        final eventRepo = SafetyEventRepository(database: db);
        final checkInRepo = CheckInRepository(database: db);
        final localSync = LocalDataSyncRepository(
          database: db,
          sensorReadingRepository: sensorRepo,
          activitySummaryRepository: summaryRepo,
          safetyEventRepository: eventRepo,
          checkInRepository: checkInRepo,
        );
        final mockTransport = InMemoryDynamoDbTransport();
        final ddbService = DynamoDBService(
          config: DynamoDbConfig.preparation,
          transport: mockTransport,
        );
        final ddbRepo = DynamoDBRepository(service: ddbService);
        final probe = _TestConnectivityProbe()..online = false;

        final syncRepo = DynamoDBDataSyncRepository(
          localSyncRepository: localSync,
          dynamoDbRepository: ddbRepo,
          dynamoDbService: ddbService,
          connectivityProbe: probe,
        );

        final ts = DateTime.utc(2026, 12, 17, 11, 0);
        final evt = SafetyEventModel.create(
          eventId: 'evt_sync_01',
          userId: 'elderly_sync',
          eventType: SafetyEventType.unusualInactivity,
          severity: SafetyEventSeverity.medium,
          timestamp: ts,
          description: 'Offline inactivity candidate',
          detectionSource: 'routine_monitor',
          dataSource: DataSource.realSensor,
        );
        await eventRepo.saveEvent(evt);
        await syncRepo.enqueueRecords(
          recordType: SyncRecordType.safetyEvent,
          recordIds: [evt.eventId],
        );

        final monStatus = MonitoringStatusModel.create(
          userId: 'elderly_sync',
          deviceId: 'dev_sync',
          status: MonitoringState.active,
        );
        final devStatus = DeviceStatusModel.create(deviceId: 'dev_sync');

        // 1. Preparation mode blocks without losing local record
        final prepBlocked = await syncRepo.syncPendingRecords(
          userId: 'elderly_sync',
          deviceId: 'dev_sync',
          timezone: 'Asia/Kolkata',
          monitoringStatus: monStatus,
          deviceStatus: devStatus,
        );
        expect(prepBlocked.outcome, DynamoDbSyncOutcome.blockedPreparationMode);
        expect(prepBlocked.summary.pendingCount, 1);

        // 2. Offline when activated defers safely in Hive
        final offlineRes = await syncRepo.syncPendingRecords(
          userId: 'elderly_sync',
          deviceId: 'dev_sync',
          timezone: 'Asia/Kolkata',
          monitoringStatus: monStatus,
          deviceStatus: devStatus,
          allowTestTransportOverride: true,
        );
        expect(offlineRes.outcome, DynamoDbSyncOutcome.deferredOffline);
        expect(offlineRes.summary.pendingCount, 1);

        // 3. Online + transient failure -> marked failed for retry
        probe.online = true;
        mockTransport.simulateTransientError = true;
        final failRes = await syncRepo.syncPendingRecords(
          userId: 'elderly_sync',
          deviceId: 'dev_sync',
          timezone: 'Asia/Kolkata',
          monitoringStatus: monStatus,
          deviceStatus: devStatus,
          allowTestTransportOverride: true,
        );
        expect(failRes.outcome, DynamoDbSyncOutcome.failedRetryable);
        expect(failRes.summary.failedCount, 1);

        // 4. Online + recovered -> automatic retry succeeds and marks synced
        mockTransport.simulateTransientError = false;
        final okRes = await syncRepo.syncPendingRecords(
          userId: 'elderly_sync',
          deviceId: 'dev_sync',
          timezone: 'Asia/Kolkata',
          monitoringStatus: monStatus,
          deviceStatus: devStatus,
          allowTestTransportOverride: true,
        );
        expect(okRes.outcome, DynamoDbSyncOutcome.synced);
        expect(okRes.syncedRecordCount, 1);
        expect(okRes.summary.syncedCount, 1);

        final uploaded = await ddbRepo.getSafetyEventsForDate(
          userId: 'elderly_sync',
          date: DateTime(2026, 12, 17),
        );
        expect(uploaded.map((e) => e.eventId), ['evt_sync_01']);

        // Confirm MonitoringPayloadModel receipt written
        final payloadReceipt = await ddbService.getItem(
          tableName: ddbService.config.tables.recordsTable,
          pk: 'USER#elderly_sync#DATE#2026-12-17',
          sk: 'PAYLOAD#${MonitoringPayloadModel(schemaVersion: '1.0', messageId: okRes.batchId!, userId: 'elderly_sync', deviceId: 'dev_sync', generatedAt: mockTransport.tables['nightwatch_records']!.values.where((v) => v['entity_type']?['S'] == 'PAYLOAD_BATCH_RECEIPT').map((v) => DynamoDbAttributeCodec.decodeItem(v)['generated_at'] as String).first.let(DateTime.parse), timezone: 'Asia/Kolkata', monitoringStatus: MonitoringState.active, sensorReadings: const [], activitySummaries: const [], safetyEvents: const [], checkIns: const [], deviceStatus: devStatus).generatedAt.toUtc().toIso8601String()}#${okRes.batchId}',
        );
        expect(payloadReceipt, isNotNull);
      },
    );
  });
}

extension _LetExt<T> on T {
  R let<R>(R Function(T value) block) => block(this);
}
