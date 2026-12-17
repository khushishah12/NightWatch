import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/configuration/dynamodb_config.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/connection_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/dynamodb_data_sync_repository.dart';
import 'package:nightwatch/repositories/dynamodb_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/reminder_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/repositories/user_profile_repository.dart';
import 'package:nightwatch/repositories/winter_shield_repository.dart';
import 'package:nightwatch/services/durable_ingestion_queue_service.dart';
import 'package:nightwatch/services/dynamodb_service.dart';
import 'package:nightwatch/services/json_export_service.dart';
import 'package:nightwatch/services/notification_payload_parser.dart';
import 'package:nightwatch/services/notification_service.dart';

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepository(database: ref.watch(localDatabaseServiceProvider));
});

final connectionRepositoryProvider = Provider<ConnectionRepository>((ref) {
  return LocalConnectionRepository(
    database: ref.watch(localDatabaseServiceProvider),
  );
});

final sensorReadingRepositoryProvider = Provider<SensorReadingRepository>((
  ref,
) {
  return SensorReadingRepository(
    database: ref.watch(localDatabaseServiceProvider),
  );
});

final activitySummaryRepositoryProvider = Provider<ActivitySummaryRepository>((
  ref,
) {
  return ActivitySummaryRepository(
    database: ref.watch(localDatabaseServiceProvider),
  );
});

final safetyEventRepositoryProvider = Provider<SafetyEventRepository>((ref) {
  return SafetyEventRepository(database: ref.watch(localDatabaseServiceProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return LocalNotificationRepository(
    database: ref.watch(localDatabaseServiceProvider),
  );
});

final notificationPayloadParserProvider = Provider<NotificationPayloadParser>((
  ref,
) {
  return const NotificationPayloadParser();
});

final notificationDeliveryGatewayProvider =
    Provider<NotificationDeliveryGateway>((ref) {
      return LocalFlutterNotificationGateway();
    });

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(
    notificationRepository: ref.watch(notificationRepositoryProvider),
    payloadParser: ref.watch(notificationPayloadParserProvider),
    deliveryGateway: ref.watch(notificationDeliveryGatewayProvider),
  );
});

final checkInRepositoryProvider = Provider<CheckInRepository>((ref) {
  return CheckInRepository(database: ref.watch(localDatabaseServiceProvider));
});

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return ReminderRepository(database: ref.watch(localDatabaseServiceProvider));
});

final winterShieldRepositoryProvider = Provider<WinterShieldRepository>((ref) {
  return WinterShieldRepository(database: ref.watch(localDatabaseServiceProvider));
});

final localDataSyncRepositoryProvider = Provider<LocalDataSyncRepository>((ref) {
  return LocalDataSyncRepository(
    database: ref.watch(localDatabaseServiceProvider),
    sensorReadingRepository: ref.watch(sensorReadingRepositoryProvider),
    activitySummaryRepository: ref.watch(activitySummaryRepositoryProvider),
    safetyEventRepository: ref.watch(safetyEventRepositoryProvider),
    checkInRepository: ref.watch(checkInRepositoryProvider),
  );
});

final dataSyncRepositoryProvider = Provider<DataSyncRepository>((ref) {
  return ref.watch(localDataSyncRepositoryProvider);
});

// -----------------------------------------------------------------------------
// Amazon DynamoDB-Only Preparation Mode Providers (No live AWS calls until 17 Dec)
// -----------------------------------------------------------------------------

final dynamoDbConfigProvider = Provider<DynamoDbConfig>((ref) {
  return DynamoDbConfig.preparation;
});

final dynamoDbCredentialsProvider = Provider<DynamoDbCredentialsProvider>((
  ref,
) {
  return const UnconfiguredDynamoDbCredentialsProvider();
});

final dynamoDbTransportProvider = Provider<DynamoDbTransport>((ref) {
  final config = ref.watch(dynamoDbConfigProvider);
  if (!config.canAttemptLiveNetworkCalls) {
    return const PreparationModeDynamoDbTransport();
  }
  return HttpDynamoDbTransport(
    credentialsProvider: ref.watch(dynamoDbCredentialsProvider),
  );
});

final dynamoDbServiceProvider = Provider<DynamoDBService>((ref) {
  return DynamoDBService(
    config: ref.watch(dynamoDbConfigProvider),
    transport: ref.watch(dynamoDbTransportProvider),
  );
});

final dynamoDbRepositoryProvider = Provider<DynamoDBRepository>((ref) {
  return DynamoDBRepository(service: ref.watch(dynamoDbServiceProvider));
});

final dynamoDbDataSyncRepositoryProvider =
    Provider<DynamoDBDataSyncRepository>((ref) {
      return DynamoDBDataSyncRepository(
        localSyncRepository: ref.watch(localDataSyncRepositoryProvider),
        dynamoDbRepository: ref.watch(dynamoDbRepositoryProvider),
        dynamoDbService: ref.watch(dynamoDbServiceProvider),
        connectivityProbe: ref.watch(networkConnectivityProbeProvider),
      );
    });

final jsonExportServiceProvider = Provider<JsonExportService>((ref) {
  return JsonExportService();
});

final networkConnectivityProbeProvider = Provider<NetworkConnectivityProbe>((
  ref,
) {
  return AndroidNetworkConnectivityProbe();
});

final localSqsPipelineSimulatorProvider = Provider<LocalIdempotentSqsPipeline>((
  ref,
) {
  return LocalIdempotentSqsPipeline();
});

final durableIngestionQueueServiceProvider =
    Provider<DurableIngestionQueueService>((ref) {
      return DurableIngestionQueueService(
        syncRepository: ref.watch(dataSyncRepositoryProvider),
        transportClient: ref.watch(localSqsPipelineSimulatorProvider),
        connectivityProbe: ref.watch(networkConnectivityProbeProvider),
      );
    });
