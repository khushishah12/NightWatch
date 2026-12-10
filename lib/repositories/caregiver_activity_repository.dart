import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:nightwatch/repositories/activity_summary_repository.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/settings_repository.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';

/// Processed activity digest prepared for Caregiver / Family consumers.
///
/// Intentionally exposes only summarized activity & routine indicators, never
/// raw high-frequency accelerometer/gyroscope streams.
class CaregiverActivityDigest {
  const CaregiverActivityDigest({
    required this.elderlyUserId,
    required this.summaries,
    required this.evaluation,
    this.latestCheckIn,
  });

  final String elderlyUserId;
  final List<ActivitySummaryModel> summaries;
  final RoutineEvaluationResult evaluation;
  final CheckInModel? latestCheckIn;

  bool get hasRealSensorData => evaluation.hasRealActivityData;
  bool get hasAnyActivityData => evaluation.hasAnyActivityData;
}

/// Repository boundary isolating caregiver consumers from raw sensor streams.
class CaregiverActivityRepository {
  CaregiverActivityRepository({
    required ActivitySummaryRepository summaryRepository,
    required CheckInRepository checkInRepository,
    required SettingsRepository settingsRepository,
    RoutineMonitoringService? routineMonitoringService,
  }) : _summaryRepo = summaryRepository,
       _checkInRepo = checkInRepository,
       _settingsRepo = settingsRepository,
       _routineService =
           routineMonitoringService ?? const RoutineMonitoringService();

  final ActivitySummaryRepository _summaryRepo;
  final CheckInRepository _checkInRepo;
  final SettingsRepository _settingsRepo;
  final RoutineMonitoringService _routineService;

  /// Returns processed [ActivitySummaryModel] windows without raw sensor samples.
  List<ActivitySummaryModel> getProcessedSummaries({
    String? elderlyUserId,
    int limit = 50,
  }) {
    return _summaryRepo.getSummaries(userId: elderlyUserId, limit: limit);
  }

  /// Evaluates daily summaries and check-ins against the stored routine config
  /// for a loved one.
  CaregiverActivityDigest getDailyDigest({
    required String elderlyUserId,
    RoutineConfigModel? routineOverride,
    DateTime? now,
  }) {
    final summaries = _summaryRepo.getSummaries(
      userId: elderlyUserId,
      limit: 120,
    );
    final checkIns = _checkInRepo.getCheckIns(
      userId: elderlyUserId,
      limit: 30,
    );
    final config = routineOverride ?? _settingsRepo.loadRoutineConfig();

    final evaluation = _routineService.evaluateRoutine(
      userId: elderlyUserId,
      config: config,
      summaries: summaries,
      checkIns: checkIns,
      now: now,
    );

    return CaregiverActivityDigest(
      elderlyUserId: elderlyUserId,
      summaries: summaries,
      evaluation: evaluation,
      latestCheckIn: checkIns.isEmpty ? null : checkIns.first,
    );
  }
}
