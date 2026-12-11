import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/configuration/sensor_config.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Collection lifecycle states exposed to Elderly dashboard & diagnostics.
enum SensorCollectionStatus {
  idle('Idle'),
  starting('Starting'),
  collecting('Collecting'),
  paused('Paused'),
  permissionDenied('Permission Needed'),
  unavailable('Sensors Unavailable'),
  terminated('Stream Stopped'),
  error('Sensor Error');

  const SensorCollectionStatus(this.label);
  final String label;
}

/// Live snapshot of real smartphone sensor readiness, foreground monitoring,
/// and latest X/Y/Z axis samples.
class SensorRuntimeSnapshot {
  const SensorRuntimeSnapshot({
    this.collectionStatus = SensorCollectionStatus.idle,
    this.monitoringActive = false,
    this.accelerometerAvailable = false,
    this.gyroscopeAvailable = false,
    this.accelerometerStreamAlive = false,
    this.gyroscopeStreamAlive = false,
    this.activityPermission = SensorPermissionState.unknown,
    this.notificationPermission = SensorPermissionState.unknown,
    this.ignoringBatteryOptimizations = false,
    this.foregroundServiceActive = false,
    this.bootRecoveryPending = false,
    this.latestAccelerometer,
    this.latestGyroscope,
    this.lastSensorUpdateAt,
    this.totalCapturedSamples = 0,
    this.totalPersistedBatches = 0,
    this.totalAggregatedWindows = 0,
    this.lastError,
    this.terminationReason,
  });

  final SensorCollectionStatus collectionStatus;
  final bool monitoringActive;
  final bool accelerometerAvailable;
  final bool gyroscopeAvailable;
  final bool accelerometerStreamAlive;
  final bool gyroscopeStreamAlive;
  final SensorPermissionState activityPermission;
  final SensorPermissionState notificationPermission;
  final bool ignoringBatteryOptimizations;
  final bool foregroundServiceActive;
  final bool bootRecoveryPending;
  final SensorReadingModel? latestAccelerometer;
  final SensorReadingModel? latestGyroscope;
  final DateTime? lastSensorUpdateAt;
  final int totalCapturedSamples;
  final int totalPersistedBatches;
  final int totalAggregatedWindows;
  final String? lastError;
  final String? terminationReason;

  bool get anySensorAvailable => accelerometerAvailable || gyroscopeAvailable;

  String get availabilitySummary {
    if (accelerometerAvailable && gyroscopeAvailable) {
      return 'Accelerometer & Gyroscope ready';
    }
    if (accelerometerAvailable) {
      return 'Accelerometer ready (Gyroscope unavailable)';
    }
    if (gyroscopeAvailable) {
      return 'Gyroscope ready (Accelerometer unavailable)';
    }
    return 'No motion sensors detected on this device';
  }

  SensorRuntimeSnapshot copyWith({
    SensorCollectionStatus? collectionStatus,
    bool? monitoringActive,
    bool? accelerometerAvailable,
    bool? gyroscopeAvailable,
    bool? accelerometerStreamAlive,
    bool? gyroscopeStreamAlive,
    SensorPermissionState? activityPermission,
    SensorPermissionState? notificationPermission,
    bool? ignoringBatteryOptimizations,
    bool? foregroundServiceActive,
    bool? bootRecoveryPending,
    SensorReadingModel? latestAccelerometer,
    SensorReadingModel? latestGyroscope,
    DateTime? lastSensorUpdateAt,
    int? totalCapturedSamples,
    int? totalPersistedBatches,
    int? totalAggregatedWindows,
    String? lastError,
    bool clearError = false,
    String? terminationReason,
    bool clearTerminationReason = false,
  }) {
    return SensorRuntimeSnapshot(
      collectionStatus: collectionStatus ?? this.collectionStatus,
      monitoringActive: monitoringActive ?? this.monitoringActive,
      accelerometerAvailable:
          accelerometerAvailable ?? this.accelerometerAvailable,
      gyroscopeAvailable: gyroscopeAvailable ?? this.gyroscopeAvailable,
      accelerometerStreamAlive:
          accelerometerStreamAlive ?? this.accelerometerStreamAlive,
      gyroscopeStreamAlive: gyroscopeStreamAlive ?? this.gyroscopeStreamAlive,
      activityPermission: activityPermission ?? this.activityPermission,
      notificationPermission:
          notificationPermission ?? this.notificationPermission,
      ignoringBatteryOptimizations:
          ignoringBatteryOptimizations ?? this.ignoringBatteryOptimizations,
      foregroundServiceActive:
          foregroundServiceActive ?? this.foregroundServiceActive,
      bootRecoveryPending: bootRecoveryPending ?? this.bootRecoveryPending,
      latestAccelerometer: latestAccelerometer ?? this.latestAccelerometer,
      latestGyroscope: latestGyroscope ?? this.latestGyroscope,
      lastSensorUpdateAt: lastSensorUpdateAt ?? this.lastSensorUpdateAt,
      totalCapturedSamples: totalCapturedSamples ?? this.totalCapturedSamples,
      totalPersistedBatches:
          totalPersistedBatches ?? this.totalPersistedBatches,
      totalAggregatedWindows:
          totalAggregatedWindows ?? this.totalAggregatedWindows,
      lastError: clearError ? null : (lastError ?? this.lastError),
      terminationReason: clearTerminationReason
          ? null
          : (terminationReason ?? this.terminationReason),
    );
  }
}

/// Manages real Android accelerometer & gyroscope collection via `sensors_plus`.
///
/// Gravity behavior:
/// - **Accelerometer** uses `accelerometerEventStream`, which **includes Earth
///   gravity** (~9.81 m/s^2 on the vertical axis at rest). Keeping gravity
///   enables both device orientation/posture sensing and sudden movement checks.
/// - **Gyroscope** uses `gyroscopeEventStream` (`rad/s`). Unavailable gyroscopes
///   are handled gracefully without blocking accelerometer monitoring.
class SensorService {
  SensorService({
    SensorStreamSource? streamSource,
    SensorPlatformGateway? platformGateway,
    BackgroundMonitoringGateway? backgroundGateway,
    this.onBatchReady,
    this.onAggregationTick,
    SensorConfig? initialConfig,
    this.deviceId = 'device_001',
  }) : _streamSource = streamSource ?? const SensorsPlusStreamSource(),
       _platformGateway = platformGateway ?? AndroidSensorPlatformGateway(),
       _backgroundGateway =
           backgroundGateway ?? AndroidBackgroundMonitoringService(),
       _config = initialConfig ?? const SensorConfig();

  final SensorStreamSource _streamSource;
  final SensorPlatformGateway _platformGateway;
  final BackgroundMonitoringGateway _backgroundGateway;
  final Future<void> Function(List<SensorReadingModel> batch)? onBatchReady;
  final Future<void> Function(DateTime windowStart, DateTime windowEnd)?
  onAggregationTick;
  final String deviceId;

  final _snapshotController =
      StreamController<SensorRuntimeSnapshot>.broadcast();
  SensorRuntimeSnapshot _snapshot = const SensorRuntimeSnapshot();
  SensorConfig _config;

  StreamSubscription<AccelerometerEvent>? _accelSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroSubscription;
  Timer? _aggregationTimer;

  bool _isStarting = false;
  bool _isDisposed = false;
  bool _manualStopRequested = false;
  bool _shouldMonitorOnResume = false;
  String _activeUserId = 'elderly_001';

  DateTime? _lastAccelAcceptedAt;
  DateTime? _lastGyroAcceptedAt;
  DateTime? _currentWindowStart;
  DateTime? _lastBurstFlushAt;
  final List<SensorReadingModel> _pendingBuffer = [];
  Future<void> _flushChain = Future<void>.value();

  SensorRuntimeSnapshot get snapshot => _snapshot;
  Stream<SensorRuntimeSnapshot> get snapshotStream => _snapshotController.stream;
  SensorConfig get config => _config;
  bool get hasActiveSubscriptions =>
      _accelSubscription != null || _gyroSubscription != null;

  /// Checks hardware availability, current permission status, and boot recovery flags.
  Future<SensorRuntimeSnapshot> initializeDiagnostics() async {
    final caps = await _platformGateway.queryCapabilities();
    final perms = await _platformGateway.checkPermissions();
    final bootPending = await _platformGateway.consumePendingBootRecovery();

    _emit(
      _snapshot.copyWith(
        accelerometerAvailable: caps.accelerometerAvailable,
        gyroscopeAvailable: caps.gyroscopeAvailable,
        ignoringBatteryOptimizations:
            caps.ignoringBatteryOptimizations ||
            perms.ignoringBatteryOptimizations,
        activityPermission: perms.activityRecognition,
        notificationPermission: perms.notification,
        bootRecoveryPending: bootPending,
      ),
    );
    return _snapshot;
  }

  Future<SensorPermissionBundle> requestPermissions() async {
    final perms = await _platformGateway.requestPermissions();
    _emit(
      _snapshot.copyWith(
        activityPermission: perms.activityRecognition,
        notificationPermission: perms.notification,
        ignoringBatteryOptimizations: perms.ignoringBatteryOptimizations,
        collectionStatus: perms.isMotionPermissionGranted
            ? (_snapshot.monitoringActive
                  ? SensorCollectionStatus.collecting
                  : SensorCollectionStatus.idle)
            : SensorCollectionStatus.permissionDenied,
      ),
    );
    return perms;
  }

  Future<bool> requestBatteryOptimizationExemption() async {
    final opened = await _platformGateway.requestIgnoreBatteryOptimizations();
    final caps = await _platformGateway.queryCapabilities();
    _emit(
      _snapshot.copyWith(
        ignoringBatteryOptimizations: caps.ignoringBatteryOptimizations,
      ),
    );
    return opened;
  }

  Future<bool> openPermissionSettings() {
    return _platformGateway.openAppNotificationOrPermissionSettings();
  }

  Future<void> updateConfig(SensorConfig nextConfig) async {
    final samplingChanged =
        nextConfig.samplingIntervalMs != _config.samplingIntervalMs;
    final aggregationChanged =
        nextConfig.aggregationIntervalSeconds !=
        _config.aggregationIntervalSeconds;
    final disabledNow =
        !nextConfig.sensorCollectionEnabled && _config.sensorCollectionEnabled;
    _config = nextConfig;

    if (disabledNow) {
      await stopMonitoring(
        reason: 'Sensor collection disabled in configuration.',
        status: SensorCollectionStatus.paused,
      );
      return;
    }

    if (_snapshot.monitoringActive && (samplingChanged || aggregationChanged)) {
      await stopMonitoring(status: SensorCollectionStatus.idle);
      await startMonitoring(
        userId: _activeUserId,
        requestMissingPermissions: false,
      );
    }
  }

  /// Starts real `sensors_plus` accelerometer and gyroscope monitoring while
  /// preventing duplicate subscriptions and tracking stream health accurately.
  Future<SensorRuntimeSnapshot> startMonitoring({
    required String userId,
    bool requestMissingPermissions = true,
  }) async {
    if (_isDisposed || _isStarting) return _snapshot;
    if (_snapshot.monitoringActive && hasActiveSubscriptions) {
      return _snapshot;
    }

    _activeUserId = userId;
    _manualStopRequested = false;
    _isStarting = true;
    _emit(
      _snapshot.copyWith(
        collectionStatus: SensorCollectionStatus.starting,
        clearError: true,
        clearTerminationReason: true,
      ),
    );

    try {
      if (!_config.sensorCollectionEnabled) {
        _emit(
          _snapshot.copyWith(
            monitoringActive: false,
            collectionStatus: SensorCollectionStatus.paused,
            terminationReason: 'Sensor collection is disabled in settings.',
          ),
        );
        return _snapshot;
      }

      var perms = await _platformGateway.checkPermissions();
      if (requestMissingPermissions &&
          (perms.activityRecognition == SensorPermissionState.denied ||
              perms.activityRecognition == SensorPermissionState.unknown ||
              perms.notification == SensorPermissionState.denied)) {
        perms = await _platformGateway.requestPermissions();
      }

      final caps = await _platformGateway.queryCapabilities();
      final accelAvailable = caps.accelerometerAvailable;
      final gyroAvailable = caps.gyroscopeAvailable;

      if (perms.activityRecognition == SensorPermissionState.denied ||
          perms.activityRecognition == SensorPermissionState.permanentlyDenied) {
        _emit(
          _snapshot.copyWith(
            monitoringActive: false,
            accelerometerAvailable: accelAvailable,
            gyroscopeAvailable: gyroAvailable,
            activityPermission: perms.activityRecognition,
            notificationPermission: perms.notification,
            ignoringBatteryOptimizations:
                caps.ignoringBatteryOptimizations ||
                perms.ignoringBatteryOptimizations,
            collectionStatus: SensorCollectionStatus.permissionDenied,
            lastError:
                'Activity recognition permission is required to start safety sensor monitoring.',
          ),
        );
        return _snapshot;
      }

      if (!accelAvailable && !gyroAvailable) {
        _emit(
          _snapshot.copyWith(
            monitoringActive: false,
            accelerometerAvailable: false,
            gyroscopeAvailable: false,
            activityPermission: perms.activityRecognition,
            notificationPermission: perms.notification,
            ignoringBatteryOptimizations:
                caps.ignoringBatteryOptimizations ||
                perms.ignoringBatteryOptimizations,
            collectionStatus: SensorCollectionStatus.unavailable,
            lastError: 'Required accelerometer/gyroscope hardware not found.',
          ),
        );
        return _snapshot;
      }

      // Always cancel prior subscriptions cleanly before subscribing anew.
      await _cancelSubscriptionsOnly();

      var accelAlive = false;
      var gyroAlive = false;

      if (accelAvailable) {
        try {
          _accelSubscription = _streamSource
              .accelerometerStream(_config.samplingPeriod)
              .listen(
                (event) => _handleAccelerometerEvent(event),
                onError: (Object error, StackTrace stack) =>
                    _handleStreamError(SensorType.accelerometer, error),
                onDone: () => _handleStreamDone(SensorType.accelerometer),
                cancelOnError: false,
              );
          accelAlive = true;
        } catch (e) {
          _emit(
            _snapshot.copyWith(
              accelerometerAvailable: false,
              lastError: 'Accelerometer stream failed to attach: $e',
            ),
          );
        }
      }

      if (gyroAvailable) {
        try {
          _gyroSubscription = _streamSource
              .gyroscopeStream(_config.samplingPeriod)
              .listen(
                (event) => _handleGyroscopeEvent(event),
                onError: (Object error, StackTrace stack) =>
                    _handleStreamError(SensorType.gyroscope, error),
                onDone: () => _handleStreamDone(SensorType.gyroscope),
                cancelOnError: false,
              );
          gyroAlive = true;
        } catch (e) {
          // Graceful degradation when gyroscope is unavailable at runtime.
          _emit(
            _snapshot.copyWith(
              gyroscopeAvailable: false,
              lastError: 'Gyroscope unavailable: $e',
            ),
          );
        }
      }

      if (!accelAlive && !gyroAlive) {
        _emit(
          _snapshot.copyWith(
            monitoringActive: false,
            accelerometerStreamAlive: false,
            gyroscopeStreamAlive: false,
            collectionStatus: SensorCollectionStatus.unavailable,
          ),
        );
        return _snapshot;
      }

      final fgResult = await _backgroundGateway.startForegroundMonitoring(
        activityRecognitionGranted: perms.isMotionPermissionGranted,
        statusSubtitle: accelAlive && gyroAlive
            ? 'Monitoring accelerometer & gyroscope at ${_config.preset.label}'
            : 'Monitoring accelerometer (${_config.preset.label})',
      );

      _currentWindowStart = DateTime.now().toUtc();
      _startAggregationTimer();
      _shouldMonitorOnResume = true;

      _emit(
        _snapshot.copyWith(
          monitoringActive: true,
          accelerometerAvailable: accelAvailable,
          gyroscopeAvailable: gyroAvailable && gyroAlive,
          accelerometerStreamAlive: accelAlive,
          gyroscopeStreamAlive: gyroAlive,
          activityPermission: perms.activityRecognition,
          notificationPermission: perms.notification,
          ignoringBatteryOptimizations:
              caps.ignoringBatteryOptimizations ||
              perms.ignoringBatteryOptimizations,
          foregroundServiceActive: fgResult.active,
          bootRecoveryPending: false,
          collectionStatus: SensorCollectionStatus.collecting,
          clearError: true,
          clearTerminationReason: true,
        ),
      );
      return _snapshot;
    } finally {
      _isStarting = false;
    }
  }

  /// Stops active sensor subscriptions, flushes buffered readings, and shuts
  /// down the foreground service cleanly.
  Future<void> stopMonitoring({
    String? reason,
    SensorCollectionStatus status = SensorCollectionStatus.paused,
    bool runAggregation = true,
  }) async {
    _manualStopRequested = true;
    _shouldMonitorOnResume = false;
    _aggregationTimer?.cancel();
    _aggregationTimer = null;

    await _cancelSubscriptionsOnly();
    await flushPendingReadings();
    if (runAggregation) {
      await _runAggregationCycle();
    }
    await _backgroundGateway.stopForegroundMonitoring();

    _emit(
      _snapshot.copyWith(
        monitoringActive: false,
        accelerometerStreamAlive: false,
        gyroscopeStreamAlive: false,
        foregroundServiceActive: false,
        collectionStatus: status,
        terminationReason: reason,
      ),
    );
  }

  /// Handles app lifecycle changes so pending samples are persisted on background
  /// transitions and terminated streams can be detected/recovered on resume.
  Future<void> handleAppLifecycleState(
    AppLifecycleState state, {
    required bool isElderlyRole,
    required bool isMonitoringPaused,
  }) async {
    if (_isDisposed) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      await flushPendingReadings();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      await initializeDiagnostics();
      if (isElderlyRole &&
          !isMonitoringPaused &&
          _config.sensorCollectionEnabled &&
          (_shouldMonitorOnResume || _snapshot.bootRecoveryPending) &&
          !hasActiveSubscriptions) {
        await startMonitoring(
          userId: _activeUserId,
          requestMissingPermissions: false,
        );
      }
    }
  }

  /// Forces an immediate flush of buffered readings + window aggregation.
  Future<void> flushAndAggregateNow() async {
    await flushPendingReadings();
    await _runAggregationCycle();
  }

  Future<void> flushPendingReadings() {
    if (_pendingBuffer.isEmpty) return _flushChain;
    final batch = List<SensorReadingModel>.from(_pendingBuffer);
    _pendingBuffer.clear();
    _flushChain = _flushChain.then((_) async {
      if (onBatchReady != null) {
        await onBatchReady!(batch);
      }
      _emit(
        _snapshot.copyWith(
          totalPersistedBatches: _snapshot.totalPersistedBatches + 1,
        ),
      );
    });
    return _flushChain;
  }

  void _handleAccelerometerEvent(AccelerometerEvent event) {
    final nowUtc = DateTime.now().toUtc();
    if (!_shouldAcceptSample(_lastAccelAcceptedAt, nowUtc)) return;
    _lastAccelAcceptedAt = nowUtc;

    final reading = SensorReadingModel.create(
      userId: _activeUserId,
      deviceId: deviceId,
      sensorType: SensorType.accelerometer,
      timestamp: nowUtc,
      x: event.x,
      y: event.y,
      z: event.z,
      unit: SensorType.accelerometer.defaultUnit,
      dataSource: DataSource.realSensor,
    );

    _recordSample(reading, isAccel: true);
  }

  void _handleGyroscopeEvent(GyroscopeEvent event) {
    final nowUtc = DateTime.now().toUtc();
    if (!_shouldAcceptSample(_lastGyroAcceptedAt, nowUtc)) return;
    _lastGyroAcceptedAt = nowUtc;

    final reading = SensorReadingModel.create(
      userId: _activeUserId,
      deviceId: deviceId,
      sensorType: SensorType.gyroscope,
      timestamp: nowUtc,
      x: event.x,
      y: event.y,
      z: event.z,
      unit: SensorType.gyroscope.defaultUnit,
      dataSource: DataSource.realSensor,
    );

    _recordSample(reading, isAccel: false);
  }

  bool _shouldAcceptSample(DateTime? lastAccepted, DateTime nowUtc) {
    if (lastAccepted == null) return true;
    // Allow slight jitter tolerance while preventing hardware burst flooding.
    final elapsedMs = nowUtc.difference(lastAccepted).inMilliseconds;
    return elapsedMs >= (_config.samplingIntervalMs - 10).clamp(0, 10000);
  }

  void _recordSample(SensorReadingModel reading, {required bool isAccel}) {
    _pendingBuffer.add(reading);
    _emit(
      _snapshot.copyWith(
        latestAccelerometer: isAccel ? reading : null,
        latestGyroscope: isAccel ? null : reading,
        lastSensorUpdateAt: reading.timestamp,
        totalCapturedSamples: _snapshot.totalCapturedSamples + 1,
        clearError: true,
      ),
    );

    if (_pendingBuffer.length >= _config.maxReadingsPerBatch) {
      unawaited(flushPendingReadings());
      return;
    }

    // Immediate burst flush for abrupt shaking / sharp rotational jolts so the
    // real-time safety engine can launch voice assistant immediately.
    final mag = math.sqrt(
      reading.x * reading.x + reading.y * reading.y + reading.z * reading.z,
    );
    final isSpike = isAccel ? (mag - 9.80665).abs() >= 7.2 : mag >= 3.0;
    if (isSpike && _pendingBuffer.length >= 2) {
      final now = reading.timestamp;
      if (_lastBurstFlushAt == null ||
          now.difference(_lastBurstFlushAt!).inMilliseconds >= 1200) {
        _lastBurstFlushAt = now;
        unawaited(flushPendingReadings());
      }
    }
  }

  void _handleStreamError(SensorType sensorType, Object error) {
    if (sensorType == SensorType.accelerometer) {
      unawaited(_accelSubscription?.cancel());
      _accelSubscription = null;
    } else {
      unawaited(_gyroSubscription?.cancel());
      _gyroSubscription = null;
    }

    final accelAlive =
        sensorType == SensorType.accelerometer
            ? false
            : _snapshot.accelerometerStreamAlive;
    final gyroAlive =
        sensorType == SensorType.gyroscope
            ? false
            : _snapshot.gyroscopeStreamAlive;
    final stillActive = accelAlive || gyroAlive;

    if (!stillActive) {
      _aggregationTimer?.cancel();
      _aggregationTimer = null;
      unawaited(flushPendingReadings());
      unawaited(_backgroundGateway.stopForegroundMonitoring());
    }

    _emit(
      _snapshot.copyWith(
        accelerometerAvailable:
            sensorType == SensorType.accelerometer ? false : null,
        gyroscopeAvailable: sensorType == SensorType.gyroscope ? false : null,
        accelerometerStreamAlive: accelAlive,
        gyroscopeStreamAlive: gyroAlive,
        monitoringActive: stillActive,
        foregroundServiceActive: stillActive ? _snapshot.foregroundServiceActive : false,
        collectionStatus: stillActive
            ? SensorCollectionStatus.collecting
            : SensorCollectionStatus.error,
        lastError: '${sensorType.id} stream error: $error',
      ),
    );
  }

  void _handleStreamDone(SensorType sensorType) {
    if (_manualStopRequested) return;

    if (sensorType == SensorType.accelerometer) {
      _accelSubscription = null;
    } else {
      _gyroSubscription = null;
    }

    final accelAlive =
        sensorType == SensorType.accelerometer
            ? false
            : _snapshot.accelerometerStreamAlive;
    final gyroAlive =
        sensorType == SensorType.gyroscope
            ? false
            : _snapshot.gyroscopeStreamAlive;
    final stillActive = accelAlive || gyroAlive;

    if (!stillActive) {
      _aggregationTimer?.cancel();
      _aggregationTimer = null;
      unawaited(flushPendingReadings());
      unawaited(_backgroundGateway.stopForegroundMonitoring());
    }

    _emit(
      _snapshot.copyWith(
        accelerometerStreamAlive: accelAlive,
        gyroscopeStreamAlive: gyroAlive,
        monitoringActive: stillActive,
        foregroundServiceActive: stillActive ? _snapshot.foregroundServiceActive : false,
        collectionStatus: stillActive
            ? SensorCollectionStatus.collecting
            : SensorCollectionStatus.terminated,
        terminationReason: stillActive
            ? null
            : '${sensorType.id} sensor stream terminated unexpectedly.',
      ),
    );
  }

  void _startAggregationTimer() {
    _aggregationTimer?.cancel();
    _aggregationTimer = Timer.periodic(_config.aggregationInterval, (_) {
      unawaited(_flushAndAggregateSafe());
    });
  }

  Future<void> _flushAndAggregateSafe() async {
    await flushPendingReadings();
    await _runAggregationCycle();
  }

  Future<void> _runAggregationCycle() async {
    final endUtc = DateTime.now().toUtc();
    final startUtc =
        _currentWindowStart ?? endUtc.subtract(_config.aggregationInterval);
    _currentWindowStart = endUtc;

    if (!endUtc.isAfter(startUtc)) return;
    if (onAggregationTick != null) {
      await onAggregationTick!(startUtc, endUtc);
      _emit(
        _snapshot.copyWith(
          totalAggregatedWindows: _snapshot.totalAggregatedWindows + 1,
        ),
      );
    }
  }

  Future<void> _cancelSubscriptionsOnly() async {
    final accel = _accelSubscription;
    final gyro = _gyroSubscription;
    _accelSubscription = null;
    _gyroSubscription = null;
    await Future.wait([
      ?accel?.cancel(),
      ?gyro?.cancel(),
    ]);
  }

  void _emit(SensorRuntimeSnapshot next) {
    _snapshot = next;
    if (!_isDisposed && !_snapshotController.isClosed) {
      _snapshotController.add(next);
    }
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await stopMonitoring(
      status: SensorCollectionStatus.idle,
      runAggregation: false,
    );
    await _snapshotController.close();
  }
}
