import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/repositories/caregiver_activity_repository.dart';
import 'package:nightwatch/services/activity_analysis_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';

final activityAnalysisServiceProvider = Provider<ActivityAnalysisService>((
  ref,
) {
  return const ActivityAnalysisService();
});

final routineMonitoringServiceProvider = Provider<RoutineMonitoringService>((
  ref,
) {
  return const RoutineMonitoringService();
});

final caregiverActivityRepositoryProvider =
    Provider<CaregiverActivityRepository>((ref) {
      return CaregiverActivityRepository(
        summaryRepository: ref.watch(activitySummaryRepositoryProvider),
        checkInRepository: ref.watch(checkInRepositoryProvider),
        settingsRepository: ref.watch(settingsRepositoryProvider),
        routineMonitoringService: ref.watch(routineMonitoringServiceProvider),
      );
    });

/// Persistent elderly routine schedule & baseline configuration notifier.
class RoutineConfigNotifier extends Notifier<RoutineConfigModel> {
  @override
  RoutineConfigModel build() {
    return ref.watch(settingsRepositoryProvider).loadRoutineConfig();
  }

  Future<void> updateRoutine(RoutineConfigModel nextConfig) async {
    state = nextConfig;
    await ref.read(settingsRepositoryProvider).saveRoutineConfig(nextConfig);
  }
}

final routineConfigProvider =
    NotifierProvider<RoutineConfigNotifier, RoutineConfigModel>(
      RoutineConfigNotifier.new,
    );

/// Incrementable local revision signal bumped whenever check-ins or manual
/// aggregations change stored activity data.
class ActivityRefreshNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final activityRefreshTickProvider =
    NotifierProvider<ActivityRefreshNotifier, int>(ActivityRefreshNotifier.new);

/// Reactive Phase 5 routine & activity evaluation for the active elderly user.
final elderlyRoutineEvaluationProvider = Provider<RoutineEvaluationResult>((
  ref,
) {
  final userId = ref.watch(currentUserProvider)?.id ?? 'elderly_001';
  final routineConfig = ref.watch(routineConfigProvider);
  // Re-evaluate whenever sensor aggregation windows finish or check-ins save.
  ref.watch(
    sensorControllerProvider.select((s) => s.totalAggregatedWindows),
  );
  ref.watch(activityRefreshTickProvider);

  final summaries = ref
      .watch(activitySummaryRepositoryProvider)
      .getSummaries(userId: userId, limit: 120);
  final checkIns = ref
      .watch(checkInRepositoryProvider)
      .getCheckIns(userId: userId, limit: 30);

  return ref
      .watch(routineMonitoringServiceProvider)
      .evaluateRoutine(
        userId: userId,
        config: routineConfig,
        summaries: summaries,
        checkIns: checkIns,
      );
});

/// Processed caregiver-safe digest consuming only summarized activity records.
final caregiverActivityDigestProvider =
    Provider.family<CaregiverActivityDigest, String>((ref, elderlyUserId) {
      ref.watch(
        sensorControllerProvider.select((s) => s.totalAggregatedWindows),
      );
      ref.watch(activityRefreshTickProvider);
      ref.watch(routineConfigProvider);
      return ref
          .watch(caregiverActivityRepositoryProvider)
          .getDailyDigest(elderlyUserId: elderlyUserId);
    });
