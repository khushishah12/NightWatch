import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/configuration/sensor_config.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/json_export_service.dart';
import 'package:nightwatch/services/sensor_pipeline_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/services/sensor_service.dart';

/// Overridable stream source provider for `sensors_plus` (injectable in tests).
final sensorStreamSourceProvider = Provider<SensorStreamSource>((ref) {
  return const SensorsPlusStreamSource();
});

/// Overridable native capability & permission bridge (injectable in tests).
final sensorPlatformGatewayProvider = Provider<SensorPlatformGateway>((ref) {
  return AndroidSensorPlatformGateway();
});

/// Overridable foreground monitoring notification gateway (injectable in tests).
final backgroundMonitoringGatewayProvider =
    Provider<BackgroundMonitoringGateway>((ref) {
      return AndroidBackgroundMonitoringService();
    });

/// Connects [SensorService] -> repositories -> [JsonExportService].
final sensorPipelineServiceProvider = Provider<SensorPipelineService>((ref) {
  return SensorPipelineService(
    sensorDataRepository: ref.watch(sensorReadingRepositoryProvider),
    activitySummaryRepository: ref.watch(activitySummaryRepositoryProvider),
    safetyEventRepository: ref.watch(safetyEventRepositoryProvider),
    checkInRepository: ref.watch(checkInRepositoryProvider),
    dataSyncRepository: ref.watch(dataSyncRepositoryProvider),
    jsonExportService: ref.watch(jsonExportServiceProvider),
  );
});

/// Configurable [SensorConfig] notifier backed by [SettingsRepository].
class SensorConfigNotifier extends Notifier<SensorConfig> {
  @override
  SensorConfig build() {
    return ref.watch(settingsRepositoryProvider).loadSensorConfig();
  }

  Future<void> setSamplingPreset(SensorSamplingPreset preset) async {
    final next = state.copyWith(samplingIntervalMs: preset.intervalMs);
    state = next;
    await ref.read(settingsRepositoryProvider).saveSensorConfig(next);
  }

  Future<void> setAggregationIntervalSeconds(int seconds) async {
    final next = state.copyWith(aggregationIntervalSeconds: seconds);
    state = next;
    await ref.read(settingsRepositoryProvider).saveSensorConfig(next);
  }

  Future<void> setMaxReadingsPerBatch(int maxBatch) async {
    final next = state.copyWith(maxReadingsPerBatch: maxBatch);
    state = next;
    await ref.read(settingsRepositoryProvider).saveSensorConfig(next);
  }

  Future<void> setSensorCollectionEnabled(bool enabled) async {
    final next = state.copyWith(sensorCollectionEnabled: enabled);
    state = next;
    await ref.read(settingsRepositoryProvider).saveSensorConfig(next);
  }
}

final sensorConfigProvider =
    NotifierProvider<SensorConfigNotifier, SensorConfig>(
      SensorConfigNotifier.new,
    );

/// Broadcast stream of freshly captured sensor batches for real-time abrupt
/// shake & unusual-activity evaluation without creating provider cycles.
final realtimeSensorBatchStreamProvider =
    Provider<StreamController<List<SensorReadingModel>>>((ref) {
      final controller = StreamController<List<SensorReadingModel>>.broadcast();
      ref.onDispose(() {
        unawaited(controller.close());
      });
      return controller;
    });

/// Dedicated [SensorService] instance wired into the NightWatch data pipeline.
final sensorServiceProvider = Provider<SensorService>((ref) {
  final pipeline = ref.watch(sensorPipelineServiceProvider);
  final batchStream = ref.watch(realtimeSensorBatchStreamProvider);
  final initialConfig = ref.read(sensorConfigProvider);
  final service = SensorService(
    streamSource: ref.watch(sensorStreamSourceProvider),
    platformGateway: ref.watch(sensorPlatformGatewayProvider),
    backgroundGateway: ref.watch(backgroundMonitoringGatewayProvider),
    initialConfig: initialConfig,
    onBatchReady: (batch) async {
      await pipeline.ingestBatch(batch);
      if (!batchStream.isClosed) {
        batchStream.add(batch);
      }
    },
    onAggregationTick: (start, end) async {
      if (!ref.mounted) return;
      final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
      final config = ref.read(sensorConfigProvider);
      await pipeline.aggregateAndPrune(
        userId: userId,
        windowStart: start,
        windowEnd: end,
        config: config,
      );
    },
  );

  ref.listen<SensorConfig>(sensorConfigProvider, (prev, next) {
    unawaited(service.updateConfig(next));
  });

  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Reactive [SensorRuntimeSnapshot] controller coordinating elderly role state,
/// monitoring pause state, app lifecycle transitions, and live diagnostics.
class SensorControllerNotifier extends Notifier<SensorRuntimeSnapshot> {
  StreamSubscription<SensorRuntimeSnapshot>? _snapshotSub;

  @override
  SensorRuntimeSnapshot build() {
    final service = ref.watch(sensorServiceProvider);

    _snapshotSub?.cancel();
    _snapshotSub = service.snapshotStream.listen((snapshot) {
      state = snapshot;
    });
    ref.onDispose(() {
      _snapshotSub?.cancel();
      _snapshotSub = null;
    });

    // React to role, authentication, or monitoring pause state changes.
    ref.listen<UserRole?>(selectedRoleProvider, (prev, next) {
      unawaited(_reconcileRoleAndSettings());
    });
    ref.listen(authProvider, (prev, next) {
      unawaited(_reconcileRoleAndSettings());
    });
    ref.listen(appSettingsProvider, (prev, next) {
      if (prev?.monitoringPaused != next.monitoringPaused) {
        unawaited(_reconcileRoleAndSettings());
      }
    });

    unawaited(_initializeAndReconcile());
    return service.snapshot;
  }

  Future<void> _initializeAndReconcile() async {
    if (!ref.mounted) return;
    final service = ref.read(sensorServiceProvider);
    await service.initializeDiagnostics();
    if (!ref.mounted) return;
    await _reconcileRoleAndSettings();
  }

  Future<void> _reconcileRoleAndSettings() async {
    if (!ref.mounted) return;
    final service = ref.read(sensorServiceProvider);
    final auth = ref.read(authProvider);
    final role = ref.read(selectedRoleProvider);
    final settings = ref.read(appSettingsProvider);
    final config = ref.read(sensorConfigProvider);

    final shouldCollect =
        auth.isAuthenticated &&
        role == UserRole.elderly &&
        !settings.monitoringPaused &&
        config.sensorCollectionEnabled;

    if (shouldCollect) {
      final userId = auth.user?.id ?? 'elderly_001';
      await service.startMonitoring(
        userId: userId,
        requestMissingPermissions: false,
      );
    } else if (service.snapshot.monitoringActive ||
        service.hasActiveSubscriptions) {
      await service.stopMonitoring(
        reason: settings.monitoringPaused
            ? 'Monitoring paused by user.'
            : 'Elderly monitoring not active.',
        status: settings.monitoringPaused
            ? SensorCollectionStatus.paused
            : SensorCollectionStatus.idle,
      );
    }
  }

  Future<void> refreshDiagnostics() {
    return ref.read(sensorServiceProvider).initializeDiagnostics();
  }

  Future<SensorPermissionBundle> requestSensorPermissions() async {
    final service = ref.read(sensorServiceProvider);
    final perms = await service.requestPermissions();
    if (perms.isMotionPermissionGranted) {
      await _reconcileRoleAndSettings();
    }
    return perms;
  }

  Future<void> startMonitoring({bool requestPermissions = true}) async {
    final auth = ref.read(authProvider);
    final userId = auth.user?.id ?? 'elderly_001';
    if (ref.read(appSettingsProvider).monitoringPaused) {
      await ref.read(appSettingsProvider.notifier).toggleMonitoringPaused();
    }
    if (!ref.read(sensorConfigProvider).sensorCollectionEnabled) {
      await ref
          .read(sensorConfigProvider.notifier)
          .setSensorCollectionEnabled(true);
    }
    await ref
        .read(sensorServiceProvider)
        .startMonitoring(
          userId: userId,
          requestMissingPermissions: requestPermissions,
        );
  }

  Future<void> stopMonitoring() async {
    await ref
        .read(sensorServiceProvider)
        .stopMonitoring(
          reason: 'Stopped manually.',
          status: SensorCollectionStatus.paused,
        );
  }

  Future<void> requestBatteryOptimizationExemption() {
    return ref
        .read(sensorServiceProvider)
        .requestBatteryOptimizationExemption();
  }

  Future<void> openPermissionSettings() {
    return ref.read(sensorServiceProvider).openPermissionSettings();
  }

  Future<void> handleLifecycleChange(AppLifecycleState lifecycleState) {
    final role = ref.read(selectedRoleProvider);
    final paused = ref.read(appSettingsProvider).monitoringPaused;
    return ref
        .read(sensorServiceProvider)
        .handleAppLifecycleState(
          lifecycleState,
          isElderlyRole: role == UserRole.elderly,
          isMonitoringPaused: paused,
        );
  }

  Future<void> flushAndAggregate() {
    return ref.read(sensorServiceProvider).flushAndAggregateNow();
  }

  Future<JsonExportResult> exportSensorReadingsJson() async {
    await flushAndAggregate();
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    return ref
        .read(sensorPipelineServiceProvider)
        .exportStoredSensorReadings(userId: userId);
  }

  Future<JsonExportResult> exportCompletePayloadJson() async {
    await flushAndAggregate();
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    final snapshot = state;
    final paused = ref.read(appSettingsProvider).monitoringPaused;
    final monitoringState = paused
        ? MonitoringState.paused
        : (snapshot.monitoringActive
              ? MonitoringState.active
              : (!snapshot.anySensorAvailable ||
                        !snapshot.activityPermission.isGranted
                    ? MonitoringState.unavailable
                    : MonitoringState.offline));

    return ref
        .read(sensorPipelineServiceProvider)
        .exportCompleteMonitoringPayload(
          userId: userId,
          monitoringState: monitoringState,
          platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
        );
  }
}

final sensorControllerProvider =
    NotifierProvider<SensorControllerNotifier, SensorRuntimeSnapshot>(
      SensorControllerNotifier.new,
    );
