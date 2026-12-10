import 'dart:math' as math;

import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';

/// Transparent rule-based parameters for smartphone movement classification.
class ActivityAnalysisConfig {
  const ActivityAnalysisConfig({
    this.windowDuration = const Duration(seconds: 30),
    this.gravityMetersPerSecondSq = 9.80665,
    this.minSamplesForHighConfidence = 12,
    this.minSamplesForModerateConfidence = 5,
    this.minSuddenSamplesInWindow = 2,
    this.stationaryIntensityMax = 3.5,
    this.stationaryVariationMax = 0.35,
    this.lowIntensityMax = 18.0,
    this.moderateIntensityMax = 45.0,
    this.suddenAccelDeltaThreshold = 7.0,
    this.suddenAccelJumpThreshold = 6.5,
    this.suddenGyroThreshold = 3.5,
  });

  final Duration windowDuration;
  final double gravityMetersPerSecondSq;
  final int minSamplesForHighConfidence;
  final int minSamplesForModerateConfidence;
  final int minSuddenSamplesInWindow;
  final double stationaryIntensityMax;
  final double stationaryVariationMax;
  final double lowIntensityMax;
  final double moderateIntensityMax;
  final double suddenAccelDeltaThreshold;
  final double suddenAccelJumpThreshold;
  final double suddenGyroThreshold;
}

/// Extracted mathematical movement features over one analysis time window.
class ActivityFeatures {
  const ActivityFeatures({
    required this.windowStart,
    required this.windowEnd,
    required this.sampleCount,
    required this.accelSampleCount,
    required this.gyroSampleCount,
    required this.meanAccelMagnitude,
    required this.maxAccelMagnitude,
    required this.meanDynamicAccel,
    required this.meanAccelChange,
    required this.maxAccelChange,
    required this.meanGyroMagnitude,
    required this.maxGyroMagnitude,
    required this.movementIntensity,
    required this.shortTermVariation,
    required this.suddenSampleCount,
    required this.singleSpikeFiltered,
  });

  final DateTime windowStart;
  final DateTime windowEnd;
  final int sampleCount;
  final int accelSampleCount;
  final int gyroSampleCount;
  final double meanAccelMagnitude;
  final double maxAccelMagnitude;
  final double meanDynamicAccel;
  final double meanAccelChange;
  final double maxAccelChange;
  final double meanGyroMagnitude;
  final double maxGyroMagnitude;
  final double movementIntensity;
  final double shortTermVariation;
  final int suddenSampleCount;
  final bool singleSpikeFiltered;
}

/// Complete transparent analysis result for one sensor window.
class ActivityAnalysisResult {
  const ActivityAnalysisResult({
    required this.features,
    required this.summary,
    required this.explanation,
    this.disclaimer = AppConstants.activityDisclaimer,
  });

  final ActivityFeatures features;
  final ActivitySummaryModel summary;
  final String explanation;
  final String disclaimer;
}

/// Rule-based smartphone activity analysis engine (no ML model).
///
/// Consumes raw [SensorReadingModel] streams (including Earth gravity on the
/// accelerometer), extracts magnitude, acceleration delta, angular velocity,
/// movement intensity, and short-term variation, and classifies multi-reading
/// windows without treating a single isolated spike as a fall.
class ActivityAnalysisService {
  const ActivityAnalysisService({
    this.config = const ActivityAnalysisConfig(),
  });

  final ActivityAnalysisConfig config;

  /// Analyzes a list of readings belonging to `[windowStart, windowEnd]`.
  ActivityAnalysisResult analyzeWindow({
    required String userId,
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<SensorReadingModel> readings,
  }) {
    final startUtc = windowStart.toUtc();
    final endUtc = windowEnd.toUtc();
    if (endUtc.isBefore(startUtc)) {
      throw ArgumentError('windowEnd must not precede windowStart.');
    }

    final windowReadings = readings
        .where(
          (r) => !r.timestamp.isBefore(startUtc) && !r.timestamp.isAfter(endUtc),
        )
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final accel = windowReadings
        .where((r) => r.sensorType == SensorType.accelerometer)
        .toList();
    final gyro = windowReadings
        .where((r) => r.sensorType == SensorType.gyroscope)
        .toList();

    final features = _extractFeatures(
      windowStart: startUtc,
      windowEnd: endUtc,
      accel: accel,
      gyro: gyro,
    );

    final (level, explanation) = _classify(features);
    final windowSeconds = math.max(1, endUtc.difference(startUtc).inSeconds);
    final (activeSeconds, stationarySeconds) = _estimateDurations(
      level: level,
      intensity: features.movementIntensity,
      windowSeconds: windowSeconds,
    );

    final confidence = _calculateConfidence(features);
    final reliability = confidence >= 0.80
        ? 'high'
        : (confidence >= 0.55 ? 'moderate' : 'low');

    final dataSource = windowReadings.isEmpty
        ? DataSource.simulated
        : (windowReadings.any((r) => !r.isSimulated)
              ? DataSource.realSensor
              : DataSource.simulated);

    final summary = ActivitySummaryModel.create(
      userId: userId,
      windowStart: startUtc,
      windowEnd: endUtc,
      activityLevel: level,
      movementScore: double.parse(
        features.movementIntensity.toStringAsFixed(2),
      ),
      stationaryDurationSeconds: stationarySeconds,
      activeDurationSeconds: activeSeconds,
      classificationConfidence: double.parse(confidence.toStringAsFixed(2)),
      dataSource: dataSource,
      sampleCount: features.sampleCount,
      reliabilityIndicator: reliability,
      isEstimatedMetric: true,
    );

    return ActivityAnalysisResult(
      features: features,
      summary: summary,
      explanation: explanation,
    );
  }

  /// Splits an arbitrary stream of chronological readings into configurable
  /// `[windowDuration]` windows and classifies each non-empty window.
  List<ActivityAnalysisResult> analyzeSeries({
    required String userId,
    required List<SensorReadingModel> readings,
    Duration? windowDuration,
  }) {
    if (readings.isEmpty) return const [];
    final duration = windowDuration ?? config.windowDuration;
    final sorted = List<SensorReadingModel>.from(readings)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final results = <ActivityAnalysisResult>[];
    var cursor = sorted.first.timestamp.toUtc();
    final lastTime = sorted.last.timestamp.toUtc();

    while (!cursor.isAfter(lastTime)) {
      final windowEnd = cursor.add(duration);
      final slice = sorted
          .where(
            (r) =>
                !r.timestamp.isBefore(cursor) && !r.timestamp.isAfter(windowEnd),
          )
          .toList();
      if (slice.isNotEmpty) {
        results.add(
          analyzeWindow(
            userId: userId,
            windowStart: cursor,
            windowEnd: windowEnd,
            readings: slice,
          ),
        );
      }
      cursor = windowEnd.add(const Duration(microseconds: 1));
    }

    return results;
  }

  ActivityFeatures _extractFeatures({
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<SensorReadingModel> accel,
    required List<SensorReadingModel> gyro,
  }) {
    final sampleCount = accel.length + gyro.length;
    if (sampleCount == 0) {
      return ActivityFeatures(
        windowStart: windowStart,
        windowEnd: windowEnd,
        sampleCount: 0,
        accelSampleCount: 0,
        gyroSampleCount: 0,
        meanAccelMagnitude: 0,
        maxAccelMagnitude: 0,
        meanDynamicAccel: 0,
        meanAccelChange: 0,
        maxAccelChange: 0,
        meanGyroMagnitude: 0,
        maxGyroMagnitude: 0,
        movementIntensity: 0,
        shortTermVariation: 0,
        suddenSampleCount: 0,
        singleSpikeFiltered: false,
      );
    }

    final accelMagnitudes = <double>[];
    final dynamicDeltas = <double>[];
    final accelChanges = <double>[];
    var suddenCount = 0;

    for (var i = 0; i < accel.length; i++) {
      final r = accel[i];
      final mag = math.sqrt(r.x * r.x + r.y * r.y + r.z * r.z);
      final dynDelta = (mag - config.gravityMetersPerSecondSq).abs();
      accelMagnitudes.add(mag);
      dynamicDeltas.add(dynDelta);

      var jump = 0.0;
      if (i > 0) {
        jump = (mag - accelMagnitudes[i - 1]).abs();
        accelChanges.add(jump);
      }

      if (dynDelta >= config.suddenAccelDeltaThreshold ||
          (jump >= config.suddenAccelJumpThreshold && dynDelta >= 2.0)) {
        suddenCount++;
      }
    }

    final gyroMagnitudes = <double>[];
    for (final g in gyro) {
      final mag = math.sqrt(g.x * g.x + g.y * g.y + g.z * g.z);
      gyroMagnitudes.add(mag);
      if (mag >= config.suddenGyroThreshold) {
        suddenCount++;
      }
    }

    final meanAccelMag = _mean(accelMagnitudes);
    final maxAccelMag = _max(accelMagnitudes);
    final meanDynAccel = _mean(dynamicDeltas);
    final meanAccelChange = _mean(accelChanges);
    final maxAccelChange = _max(accelChanges);
    final meanGyroMag = _mean(gyroMagnitudes);
    final maxGyroMag = _max(gyroMagnitudes);
    final variation = _stdDev(dynamicDeltas, meanDynAccel);

    // Filter out isolated single-sample spikes: if only 1 sample spiked without
    // corroboration, do not inflate intensity into SUDDEN_MOVEMENT.
    final singleSpikeFiltered = suddenCount == 1;
    final effectiveMeanDyn = singleSpikeFiltered && dynamicDeltas.length > 2
        ? _meanExcludingMax(dynamicDeltas)
        : meanDynAccel;

    final rawIntensity =
        (effectiveMeanDyn * 14.0) +
        (meanAccelChange * 10.0) +
        (meanGyroMag * 12.0) +
        (variation * 6.0);
    final boundedIntensity = rawIntensity.clamp(0.0, 100.0);

    return ActivityFeatures(
      windowStart: windowStart,
      windowEnd: windowEnd,
      sampleCount: sampleCount,
      accelSampleCount: accel.length,
      gyroSampleCount: gyro.length,
      meanAccelMagnitude: _round3(meanAccelMag),
      maxAccelMagnitude: _round3(maxAccelMag),
      meanDynamicAccel: _round3(meanDynAccel),
      meanAccelChange: _round3(meanAccelChange),
      maxAccelChange: _round3(maxAccelChange),
      meanGyroMagnitude: _round3(meanGyroMag),
      maxGyroMagnitude: _round3(maxGyroMag),
      movementIntensity: _round3(boundedIntensity),
      shortTermVariation: _round3(variation),
      suddenSampleCount: suddenCount,
      singleSpikeFiltered: singleSpikeFiltered,
    );
  }

  (ActivityLevel, String) _classify(ActivityFeatures f) {
    if (f.sampleCount == 0) {
      return (
        ActivityLevel.unknown,
        'No sensor readings available in this window.',
      );
    }

    if (f.suddenSampleCount >= config.minSuddenSamplesInWindow &&
        f.sampleCount >= config.minSamplesForModerateConfidence) {
      return (
        ActivityLevel.suddenMovement,
        'Multiple elevated motion/rotation samples (${f.suddenSampleCount}) detected across window; flagged as sudden phone movement (not a fall diagnosis).',
      );
    }

    if (f.movementIntensity <= config.stationaryIntensityMax &&
        f.shortTermVariation <= config.stationaryVariationMax) {
      return (
        ActivityLevel.stationary,
        'Phone remained still (intensity ${f.movementIntensity.toStringAsFixed(1)}, variation ${f.shortTermVariation.toStringAsFixed(2)}).',
      );
    }

    if (f.movementIntensity <= config.lowIntensityMax) {
      return (
        ActivityLevel.lowMovement,
        f.singleSpikeFiltered
            ? 'Gentle movement (filtered isolated 1-sample spike).'
            : 'Light smartphone movement observed across ${f.sampleCount} samples.',
      );
    }

    if (f.movementIntensity <= config.moderateIntensityMax) {
      return (
        ActivityLevel.moderateMovement,
        'Steady indoor/walking activity pattern (intensity ${f.movementIntensity.toStringAsFixed(1)}).',
      );
    }

    return (
      ActivityLevel.highMovement,
      'Sustained elevated movement (intensity ${f.movementIntensity.toStringAsFixed(1)}).',
    );
  }

  (int activeSeconds, int stationarySeconds) _estimateDurations({
    required ActivityLevel level,
    required double intensity,
    required int windowSeconds,
  }) {
    if (level == ActivityLevel.unknown) return (0, 0);
    if (level == ActivityLevel.stationary) return (0, windowSeconds);

    final activeRatio = switch (level) {
      ActivityLevel.lowMovement => (0.25 + intensity / 40.0).clamp(0.15, 0.55),
      ActivityLevel.moderateMovement =>
        (0.55 + intensity / 120.0).clamp(0.50, 0.85),
      ActivityLevel.highMovement ||
      ActivityLevel.suddenMovement => (0.80 + intensity / 200.0).clamp(0.75, 1.0),
      _ => 0.0,
    };

    final active = (windowSeconds * activeRatio).round().clamp(0, windowSeconds);
    final stationary = math.max(0, windowSeconds - active);
    return (active, stationary);
  }

  double _calculateConfidence(ActivityFeatures f) {
    if (f.sampleCount == 0) return 0.0;
    var score = 0.35;
    if (f.sampleCount >= config.minSamplesForHighConfidence) {
      score += 0.45;
    } else if (f.sampleCount >= config.minSamplesForModerateConfidence) {
      score += 0.30;
    } else {
      score += (f.sampleCount / config.minSamplesForModerateConfidence) * 0.20;
    }
    if (f.accelSampleCount > 0 && f.gyroSampleCount > 0) {
      score += 0.20;
    } else if (f.accelSampleCount > 0) {
      score += 0.10;
    }
    return score.clamp(0.0, 1.0);
  }

  double _mean(List<double> values) {
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double _meanExcludingMax(List<double> values) {
    if (values.length <= 1) return 0;
    final maxVal = _max(values);
    var removedMax = false;
    var sum = 0.0;
    var count = 0;
    for (final v in values) {
      if (!removedMax && v == maxVal) {
        removedMax = true;
        continue;
      }
      sum += v;
      count++;
    }
    return count == 0 ? 0 : sum / count;
  }

  double _max(List<double> values) {
    if (values.isEmpty) return 0;
    return values.reduce(math.max);
  }

  double _stdDev(List<double> values, double mean) {
    if (values.length < 2) return 0;
    var sumSq = 0.0;
    for (final v in values) {
      final d = v - mean;
      sumSq += d * d;
    }
    return math.sqrt(sumSq / values.length);
  }

  double _round3(double v) => double.parse(v.toStringAsFixed(3));
}
