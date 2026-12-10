import 'dart:math' as math;

import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/routine_models.dart';
import 'package:uuid/uuid.dart';

enum RoutineAlignmentStatus {
  onTrack('On Track'),
  quietPeriod('Quiet Period'),
  watchCandidate('Routine Deviation Candidate'),
  buildingBaseline('Building Baseline');

  const RoutineAlignmentStatus(this.label);
  final String label;
}

/// Aggregated movement summary for a part of the day (Morning/Afternoon/Evening).
class RoutinePeriodBreakdown {
  const RoutinePeriodBreakdown({
    required this.title,
    required this.timeRangeLabel,
    required this.statusLabel,
    required this.activityFraction,
    required this.windowCount,
    required this.hasData,
  });

  final String title;
  final String timeRangeLabel;
  final String statusLabel;
  final double activityFraction;
  final int windowCount;
  final bool hasData;
}

/// Result of comparing observed summaries & check-ins against an elderly user's
/// routine baseline. Phase 5 stops at routine deviation candidates without
/// caregiver escalation.
class RoutineEvaluationResult {
  const RoutineEvaluationResult({
    required this.baseline,
    required this.status,
    required this.explanation,
    required this.candidates,
    required this.periodBreakdowns,
    required this.todayActiveSeconds,
    required this.todayStationarySeconds,
    required this.todayAverageMovementScore,
    required this.latestActivityLevel,
    required this.latestConfidence,
    required this.realSummaryCount,
    required this.simulatedSummaryCount,
  });

  final RoutineBaselineModel baseline;
  final RoutineAlignmentStatus status;
  final String explanation;
  final List<RoutineDeviationCandidate> candidates;
  final List<RoutinePeriodBreakdown> periodBreakdowns;
  final int todayActiveSeconds;
  final int todayStationarySeconds;
  final double todayAverageMovementScore;
  final ActivityLevel latestActivityLevel;
  final double latestConfidence;
  final int realSummaryCount;
  final int simulatedSummaryCount;

  bool get hasAnyActivityData =>
      realSummaryCount > 0 || simulatedSummaryCount > 0;
  bool get hasRealActivityData => realSummaryCount > 0;
}

/// Compares smartphone activity summaries and check-in history against user
/// routines without triggering caregiver alerts from a single unusual period.
class RoutineMonitoringService {
  const RoutineMonitoringService({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  RoutineBaselineModel buildBaseline({
    required String userId,
    required RoutineConfigModel config,
    required List<ActivitySummaryModel> history,
    DateTime? now,
  }) {
    final pref = config.usualActivityPreference;
    final realDaytime = history.where((summary) {
      return summary.dataSource == DataSource.realSensor &&
          config.isWithinAwakeHours(summary.windowStart.toLocal()) &&
          summary.activityLevel != ActivityLevel.unknown;
    }).toList();

    var minScore = pref.minExpectedScore;
    var maxScore = pref.maxExpectedScore;
    final hasObservedReal = realDaytime.length >= 4;

    if (hasObservedReal) {
      final observedAvg =
          realDaytime.map((e) => e.movementScore).reduce((a, b) => a + b) /
          realDaytime.length;
      // Blend configured preference (50%) with observed daytime history (50%).
      minScore = math.max(
        2.0,
        ((pref.minExpectedScore + observedAvg * 0.45) / 2.0),
      );
      maxScore = math.max(
        minScore + 8.0,
        ((pref.maxExpectedScore + observedAvg * 1.65) / 2.0),
      );
    }

    return RoutineBaselineModel(
      userId: userId,
      expectedDaytimeMinScore: double.parse(minScore.toStringAsFixed(2)),
      expectedDaytimeMaxScore: double.parse(maxScore.toStringAsFixed(2)),
      expectedNighttimeMaxScore: 15.0,
      observationWindowCount: realDaytime.length,
      hasObservedRealHistory: hasObservedReal,
      generatedAt: (now ?? DateTime.now()).toUtc(),
    );
  }

  RoutineEvaluationResult evaluateRoutine({
    required String userId,
    required RoutineConfigModel config,
    required List<ActivitySummaryModel> summaries,
    required List<CheckInModel> checkIns,
    DateTime? now,
  }) {
    final referenceNow = (now ?? DateTime.now()).toUtc();
    final localNow = referenceNow.toLocal();

    final sorted = List<ActivitySummaryModel>.from(summaries)
      ..sort((a, b) => a.windowStart.compareTo(b.windowStart));

    final baseline = buildBaseline(
      userId: userId,
      config: config,
      history: sorted,
      now: referenceNow,
    );

    final todaySummaries = sorted.where((s) {
      final local = s.windowStart.toLocal();
      return local.year == localNow.year &&
          local.month == localNow.month &&
          local.day == localNow.day;
    }).toList();

    final realCount = todaySummaries
        .where((s) => s.dataSource == DataSource.realSensor)
        .length;
    final simCount = todaySummaries
        .where((s) => s.dataSource == DataSource.simulated)
        .length;

    final todayActive = todaySummaries.fold<int>(
      0,
      (sum, item) => sum + item.activeDurationSeconds,
    );
    final todayStationary = todaySummaries.fold<int>(
      0,
      (sum, item) => sum + item.stationaryDurationSeconds,
    );
    final avgScore = todaySummaries.isEmpty
        ? 0.0
        : todaySummaries.map((e) => e.movementScore).reduce((a, b) => a + b) /
              todaySummaries.length;

    final latest = todaySummaries.isNotEmpty
        ? todaySummaries.last
        : (sorted.isNotEmpty ? sorted.last : null);

    final candidates = <RoutineDeviationCandidate>[];
    final minConsecutive = config.consecutiveWindowsBeforeDeviation;

    // 1. Consecutive prolonged daytime inactivity check
    final stationaryRun = _trailingRun(
      todaySummaries,
      (s) =>
          config.isWithinAwakeHours(s.windowStart.toLocal()) &&
          s.activityLevel == ActivityLevel.stationary &&
          s.movementScore < baseline.expectedDaytimeMinScore,
    );
    if (stationaryRun.length >= minConsecutive) {
      candidates.add(
        RoutineDeviationCandidate(
          candidateId: _uuid.v4(),
          userId: userId,
          deviationType: RoutineDeviationType.prolongedDaytimeInactivity,
          detectedAt: referenceNow,
          consecutiveUnusualWindows: stationaryRun.length,
          summaryWindowIds:
              stationaryRun.map((e) => e.summaryId).toList(growable: false),
          title: 'Extended Quiet Period During Awake Hours',
          description:
              '${stationaryRun.length} consecutive daytime windows remained below usual baseline (${baseline.expectedDaytimeMinScore.toStringAsFixed(1)}).',
          confidence: _averageConfidence(stationaryRun),
          dataSource: _dominantSource(stationaryRun),
        ),
      );
    }

    // 2. Consecutive unusual nighttime activity check
    final nighttimeRun = _trailingRun(
      sorted,
      (s) =>
          !config.isWithinAwakeHours(s.windowStart.toLocal()) &&
          s.movementScore > baseline.expectedNighttimeMaxScore,
    );
    if (nighttimeRun.length >= minConsecutive) {
      candidates.add(
        RoutineDeviationCandidate(
          candidateId: _uuid.v4(),
          userId: userId,
          deviationType: RoutineDeviationType.unusualNighttimeActivity,
          detectedAt: referenceNow,
          consecutiveUnusualWindows: nighttimeRun.length,
          summaryWindowIds:
              nighttimeRun.map((e) => e.summaryId).toList(growable: false),
          title: 'Repeated Movement During Usual Sleep Hours',
          description:
              '${nighttimeRun.length} consecutive windows showed elevated activity during configured sleep hours.',
          confidence: _averageConfidence(nighttimeRun),
          dataSource: _dominantSource(nighttimeRun),
        ),
      );
    }

    // 3. Multi-window sudden movement cluster check (never from a single window/spike)
    final suddenRun = _trailingRun(
      sorted,
      (s) => s.activityLevel == ActivityLevel.suddenMovement,
    );
    if (suddenRun.length >= 2) {
      candidates.add(
        RoutineDeviationCandidate(
          candidateId: _uuid.v4(),
          userId: userId,
          deviationType: RoutineDeviationType.suddenMovementCluster,
          detectedAt: referenceNow,
          consecutiveUnusualWindows: suddenRun.length,
          summaryWindowIds:
              suddenRun.map((e) => e.summaryId).toList(growable: false),
          title: 'Repeated Sudden Phone Movement',
          description:
              '${suddenRun.length} consecutive windows registered multi-sample sudden phone movement.',
          confidence: _averageConfidence(suddenRun),
          dataSource: _dominantSource(suddenRun),
        ),
      );
    }

    // 4. Scheduled check-in adherence (when observations or check-ins exist)
    if (sorted.isNotEmpty || checkIns.isNotEmpty) {
      final morningDeadlineLocal = DateTime(
        localNow.year,
        localNow.month,
        localNow.day,
        config.morningCheckInHour,
        config.morningCheckInMinute,
      ).add(Duration(minutes: config.checkInGraceMinutes));

      final hasTodayCheckIn = checkIns.any((c) {
        final local = c.timestamp.toLocal();
        return local.year == localNow.year &&
            local.month == localNow.month &&
            local.day == localNow.day;
      });

      if (localNow.isAfter(morningDeadlineLocal) &&
          config.isWithinAwakeHours(localNow) &&
          !hasTodayCheckIn) {
        candidates.add(
          RoutineDeviationCandidate(
            candidateId: _uuid.v4(),
            userId: userId,
            deviationType: RoutineDeviationType.missedCheckInWindow,
            detectedAt: referenceNow,
            consecutiveUnusualWindows: minConsecutive,
            summaryWindowIds: const [],
            title: 'Scheduled Morning Check-in Pending',
            description:
                'No daily check-in recorded after configured morning window + ${config.checkInGraceMinutes} min grace period.',
            confidence: 0.75,
            dataSource: realCount > 0 ? DataSource.realSensor : DataSource.userAction,
          ),
        );
      }
    }

    final periods = _buildPeriodBreakdowns(config, todaySummaries);

    final RoutineAlignmentStatus status;
    final String explanation;
    if (todaySummaries.isEmpty && sorted.isEmpty) {
      status = RoutineAlignmentStatus.buildingBaseline;
      explanation =
          'Configured schedule ready. Collect smartphone sensor readings to build your personal activity baseline.';
    } else if (candidates.isNotEmpty) {
      status = RoutineAlignmentStatus.watchCandidate;
      explanation = candidates.first.description;
    } else if (latest?.activityLevel == ActivityLevel.stationary &&
        config.isWithinAwakeHours(localNow)) {
      status = RoutineAlignmentStatus.quietPeriod;
      explanation =
          'Recent window was quiet, within normal single-window tolerance.';
    } else {
      status = RoutineAlignmentStatus.onTrack;
      explanation = realCount > 0
          ? 'Estimated movement aligns with your configured daily routine.'
          : 'Routine schedule configured; awaiting live sensor windows today.';
    }

    return RoutineEvaluationResult(
      baseline: baseline,
      status: status,
      explanation: explanation,
      candidates: candidates,
      periodBreakdowns: periods,
      todayActiveSeconds: todayActive,
      todayStationarySeconds: todayStationary,
      todayAverageMovementScore: double.parse(avgScore.toStringAsFixed(1)),
      latestActivityLevel: latest?.activityLevel ?? ActivityLevel.unknown,
      latestConfidence: latest?.classificationConfidence ?? 0.0,
      realSummaryCount: realCount,
      simulatedSummaryCount: simCount,
    );
  }

  List<RoutinePeriodBreakdown> _buildPeriodBreakdowns(
    RoutineConfigModel config,
    List<ActivitySummaryModel> todaySummaries,
  ) {
    final wakeHour = config.wakeHour;
    final sleepHour = config.sleepHour;

    final morning = todaySummaries
        .where((s) => s.windowStart.toLocal().hour < 12)
        .toList();
    final afternoon = todaySummaries.where((s) {
      final h = s.windowStart.toLocal().hour;
      return h >= 12 && h < 17;
    }).toList();
    final evening = todaySummaries
        .where((s) => s.windowStart.toLocal().hour >= 17)
        .toList();

    return [
      _summarizePeriod('Morning', '$wakeHour:00 AM – 12 PM', morning),
      _summarizePeriod('Afternoon', '12 PM – 5 PM', afternoon),
      _summarizePeriod('Evening', '5 PM – $sleepHour:00', evening),
    ];
  }

  RoutinePeriodBreakdown _summarizePeriod(
    String title,
    String timeRange,
    List<ActivitySummaryModel> slice,
  ) {
    if (slice.isEmpty) {
      return RoutinePeriodBreakdown(
        title: title,
        timeRangeLabel: timeRange,
        statusLabel: 'No readings yet',
        activityFraction: 0.0,
        windowCount: 0,
        hasData: false,
      );
    }
    final avg =
        slice.map((e) => e.movementScore).reduce((a, b) => a + b) /
        slice.length;
    final fraction = (avg / 50.0).clamp(0.08, 1.0);
    final label = avg < 5.0
        ? 'Mostly Quiet'
        : (avg < 20.0 ? 'Light Activity' : 'Active');

    return RoutinePeriodBreakdown(
      title: title,
      timeRangeLabel: timeRange,
      statusLabel: '$label (${slice.length} windows)',
      activityFraction: fraction,
      windowCount: slice.length,
      hasData: true,
    );
  }

  List<ActivitySummaryModel> _trailingRun(
    List<ActivitySummaryModel> items,
    bool Function(ActivitySummaryModel) predicate,
  ) {
    final result = <ActivitySummaryModel>[];
    for (var i = items.length - 1; i >= 0; i--) {
      if (predicate(items[i])) {
        result.add(items[i]);
      } else {
        break;
      }
    }
    return result.reversed.toList(growable: false);
  }

  double _averageConfidence(List<ActivitySummaryModel> items) {
    if (items.isEmpty) return 0.0;
    final avg =
        items
            .map((e) => e.classificationConfidence)
            .reduce((a, b) => a + b) /
        items.length;
    return double.parse(avg.toStringAsFixed(2));
  }

  DataSource _dominantSource(List<ActivitySummaryModel> items) {
    return items.any((e) => e.dataSource == DataSource.realSensor)
        ? DataSource.realSensor
        : DataSource.simulated;
  }
}
