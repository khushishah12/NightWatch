/// Preset sampling rates balancing responsiveness and Android battery usage.
enum SensorSamplingPreset {
  batterySaver('battery_saver', 'Battery Saver (1 Hz)', 1000),
  balanced('balanced', 'Balanced Safety (5 Hz)', 200),
  responsive('responsive', 'High Sensitivity (20 Hz)', 50);

  const SensorSamplingPreset(this.id, this.label, this.intervalMs);

  final String id;
  final String label;
  final int intervalMs;

  Duration get samplingPeriod => Duration(milliseconds: intervalMs);

  static SensorSamplingPreset fromIntervalMs(int ms) {
    for (final preset in values) {
      if (preset.intervalMs == ms) return preset;
    }
    return SensorSamplingPreset.balanced;
  }

  static SensorSamplingPreset fromId(String? id) {
    for (final preset in values) {
      if (preset.id == id) return preset;
    }
    return SensorSamplingPreset.balanced;
  }
}

/// Central configurable sensor collection, aggregation, and retention settings.
class SensorConfig {
  const SensorConfig({
    this.samplingIntervalMs = 200,
    this.aggregationIntervalSeconds = 30,
    this.maxReadingsPerBatch = 50,
    this.maxRetainedRawReadings = 2000,
    this.rawRetentionMinutes = 120,
    this.sensorCollectionEnabled = true,
  });

  /// Target interval between stored samples per sensor stream in milliseconds.
  final int samplingIntervalMs;

  /// Window size (in seconds) before buffered readings aggregate into an
  /// [ActivitySummaryModel] record.
  final int aggregationIntervalSeconds;

  /// Maximum number of raw readings written in a single repository batch.
  final int maxReadingsPerBatch;

  /// Hard upper bound on retained raw sensor records in Hive to bound storage.
  final int maxRetainedRawReadings;

  /// Retention horizon (minutes) for raw sensor samples after aggregation.
  final int rawRetentionMinutes;

  /// Master toggle controlling whether hardware sensor collection runs.
  final bool sensorCollectionEnabled;

  Duration get samplingPeriod => Duration(milliseconds: samplingIntervalMs);
  Duration get aggregationInterval =>
      Duration(seconds: aggregationIntervalSeconds);
  SensorSamplingPreset get preset =>
      SensorSamplingPreset.fromIntervalMs(samplingIntervalMs);

  SensorConfig copyWith({
    int? samplingIntervalMs,
    int? aggregationIntervalSeconds,
    int? maxReadingsPerBatch,
    int? maxRetainedRawReadings,
    int? rawRetentionMinutes,
    bool? sensorCollectionEnabled,
  }) {
    final nextSampling = samplingIntervalMs ?? this.samplingIntervalMs;
    final nextAggregation =
        aggregationIntervalSeconds ?? this.aggregationIntervalSeconds;
    final nextBatch = maxReadingsPerBatch ?? this.maxReadingsPerBatch;
    final nextMaxRetained =
        maxRetainedRawReadings ?? this.maxRetainedRawReadings;
    final nextRetentionMins = rawRetentionMinutes ?? this.rawRetentionMinutes;

    if (nextSampling < 20) {
      throw RangeError.value(nextSampling, 'samplingIntervalMs', 'must be >= 20');
    }
    if (nextAggregation < 5) {
      throw RangeError.value(
        nextAggregation,
        'aggregationIntervalSeconds',
        'must be >= 5',
      );
    }
    if (nextBatch < 1) {
      throw RangeError.value(nextBatch, 'maxReadingsPerBatch', 'must be >= 1');
    }

    return SensorConfig(
      samplingIntervalMs: nextSampling,
      aggregationIntervalSeconds: nextAggregation,
      maxReadingsPerBatch: nextBatch,
      maxRetainedRawReadings: nextMaxRetained,
      rawRetentionMinutes: nextRetentionMins,
      sensorCollectionEnabled:
          sensorCollectionEnabled ?? this.sensorCollectionEnabled,
    );
  }
}
