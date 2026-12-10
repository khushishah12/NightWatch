import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/notification_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/sensor_reading_repository.dart';
import 'package:nightwatch/repositories/user_profile_repository.dart';
import 'package:nightwatch/services/json_export_service.dart';

final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepository(database: ref.watch(localDatabaseServiceProvider));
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
  return NotificationRepository(
    database: ref.watch(localDatabaseServiceProvider),
  );
});

final checkInRepositoryProvider = Provider<CheckInRepository>((ref) {
  return CheckInRepository(database: ref.watch(localDatabaseServiceProvider));
});

final dataSyncRepositoryProvider = Provider<DataSyncRepository>((ref) {
  return LocalDataSyncRepository(
    database: ref.watch(localDatabaseServiceProvider),
    sensorReadingRepository: ref.watch(sensorReadingRepositoryProvider),
    activitySummaryRepository: ref.watch(activitySummaryRepositoryProvider),
    safetyEventRepository: ref.watch(safetyEventRepositoryProvider),
    checkInRepository: ref.watch(checkInRepositoryProvider),
  );
});

final jsonExportServiceProvider = Provider<JsonExportService>((ref) {
  return JsonExportService();
});
