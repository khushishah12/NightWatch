import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/device_status_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/elderly_profile_model.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/monitoring_status_model.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/services/dynamodb_schema.dart';
import 'package:nightwatch/services/json_export_service.dart';

/// Development settings screen for inspecting local Hive storage, seeding
/// explicitly simulated records, testing the local sync queue, and exporting
/// versioned JSON files via [JsonExportService].
class DeveloperDataExportScreen extends ConsumerStatefulWidget {
  const DeveloperDataExportScreen({super.key});

  @override
  ConsumerState<DeveloperDataExportScreen> createState() =>
      _DeveloperDataExportScreenState();
}

class _DeveloperDataExportScreenState
    extends ConsumerState<DeveloperDataExportScreen> {
  bool _busy = false;
  JsonExportResult? _lastExport;
  String? _statusMessage;
  String? _errorMessage;
  String? _lastSimulatedPayload;

  String get _activeUserId =>
      ref.read(currentUserProvider)?.id ?? 'elderly_001';
  static const String _deviceId = 'device_001';

  Future<void> _simulateNotification(
    SafetyEventType type,
    String label,
  ) async {
    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      await ref.read(notificationInboxProvider.notifier).simulateAlert(type);
      final payload = ref.read(notificationInboxProvider).lastStructuredPayloadJson;
      if (!mounted) return;
      setState(() {
        _lastSimulatedPayload = payload;
        _statusMessage =
            'Simulated local notification ($label). Marked as Simulated (not a real incident or remote SNS push).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Simulation failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _seedSimulatedRecords() async {
    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final now = DateTime.now().toUtc();
      final userId = _activeUserId;

      final profile = ElderlyProfileModel.create(
        userId: userId,
        fullName: ref.read(currentUserProvider)?.fullName ?? 'Arthur Miller',
        phoneNumber: ref.read(currentUserProvider)?.phoneNumber ?? '5552345678',
      );
      await ref.read(userProfileRepositoryProvider).saveElderlyProfile(profile);

      final readings = [
        SensorReadingModel.create(
          userId: userId,
          deviceId: _deviceId,
          sensorType: SensorType.accelerometer,
          timestamp: now.subtract(const Duration(seconds: 20)),
          x: 0.14,
          y: 0.21,
          z: 9.79,
          dataSource: DataSource.simulated,
        ),
        SensorReadingModel.create(
          userId: userId,
          deviceId: _deviceId,
          sensorType: SensorType.gyroscope,
          timestamp: now.subtract(const Duration(seconds: 10)),
          x: 0.02,
          y: -0.01,
          z: 0.03,
          dataSource: DataSource.simulated,
        ),
      ];
      await ref.read(sensorReadingRepositoryProvider).saveBatch(readings);

      final summary = ActivitySummaryModel.create(
        userId: userId,
        windowStart: now.subtract(const Duration(minutes: 15)),
        windowEnd: now,
        activityLevel: ActivityLevel.low,
        movementScore: 24.5,
        stationaryDurationSeconds: 720,
        activeDurationSeconds: 180,
        classificationConfidence: 0.89,
        dataSource: DataSource.simulated,
      );
      await ref.read(activitySummaryRepositoryProvider).saveSummary(summary);

      final event = SafetyEventModel.create(
        userId: userId,
        eventType: SafetyEventType.welfareCheckAnswered,
        severity: SafetyEventSeverity.info,
        timestamp: now.subtract(const Duration(minutes: 5)),
        description: 'Simulated welfare check confirmation for JSON export.',
        detectionSource: 'developer_simulator',
        acknowledged: true,
        resolved: true,
        dataSource: DataSource.simulated,
      );
      await ref.read(safetyEventRepositoryProvider).saveEvent(event);

      final checkIn = CheckInModel.create(
        userId: userId,
        timestamp: now.subtract(const Duration(minutes: 4)),
        status: 'okay',
        promptType: 'manual',
        responseNote: 'Developer sample check-in',
        dataSource: DataSource.simulated,
      );
      await ref.read(checkInRepositoryProvider).saveCheckIn(checkIn);

      final notification = NotificationModel.create(
        userId: userId,
        relatedEventId: event.eventId,
        title: 'Simulated Welfare Confirmation',
        body: 'Sample local notification entry created in development mode.',
        severity: SafetyEventSeverity.info,
      );
      await ref
          .read(notificationRepositoryProvider)
          .saveNotification(notification);

      final syncRepo = ref.read(dataSyncRepositoryProvider);
      await syncRepo.enqueueRecords(
        recordType: SyncRecordType.sensorReading,
        recordIds: readings.map((r) => r.recordId).toList(),
      );
      await syncRepo.enqueueRecords(
        recordType: SyncRecordType.activitySummary,
        recordIds: [summary.summaryId],
      );
      await syncRepo.enqueueRecords(
        recordType: SyncRecordType.safetyEvent,
        recordIds: [event.eventId],
      );
      await syncRepo.enqueueRecords(
        recordType: SyncRecordType.checkIn,
        recordIds: [checkIn.checkInId],
      );

      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Seeded simulated records and queued them in LocalDataSyncRepository.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runExport(Future<JsonExportResult> Function() task) async {
    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final result = await task();
      if (!mounted) return;
      setState(() {
        _lastExport = result;
        _statusMessage = 'Saved ${result.fileName} (${result.byteSize} bytes)';
      });
    } on JsonExportException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  MonitoringPayloadModel _buildCurrentPayload() {
    final userId = _activeUserId;
    final paused = ref.read(appSettingsProvider).monitoringPaused;
    final readings = ref
        .read(sensorReadingRepositoryProvider)
        .getRecentReadings(limit: 50);
    final summaries = ref
        .read(activitySummaryRepositoryProvider)
        .getSummaries(limit: 20);
    final events = ref.read(safetyEventRepositoryProvider).getEvents(limit: 20);
    final checkIns = ref.read(checkInRepositoryProvider).getCheckIns(limit: 20);

    return MonitoringPayloadModel.create(
      userId: userId,
      deviceId: _deviceId,
      timezone: AppConstants.defaultTimezone,
      monitoringStatus: paused ? MonitoringState.paused : MonitoringState.active,
      sensorReadings: readings,
      activitySummaries: summaries,
      safetyEvents: events,
      checkIns: checkIns,
      deviceStatus: DeviceStatusModel.create(
        deviceId: _deviceId,
        platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
        networkStatus: 'local_only',
      ),
    );
  }

  Future<void> _createAndExportBatch() async {
    await _runExport(() async {
      final userId = _activeUserId;
      final paused = ref.read(appSettingsProvider).monitoringPaused;
      final status = MonitoringStatusModel.create(
        userId: userId,
        deviceId: _deviceId,
        status: paused ? MonitoringState.paused : MonitoringState.active,
      );
      final deviceStatus = DeviceStatusModel.create(
        deviceId: _deviceId,
        platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
        networkStatus: 'local_only',
      );
      final batch = await ref
          .read(dataSyncRepositoryProvider)
          .createPayloadBatch(
            userId: userId,
            deviceId: _deviceId,
            timezone: AppConstants.defaultTimezone,
            monitoringStatus: status,
            deviceStatus: deviceStatus,
          );
      return ref
          .read(jsonExportServiceProvider)
          .exportMonitoringPayloadBatch([batch.payload]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final readingsCount = ref.watch(sensorReadingRepositoryProvider).count;
    final summariesCount = ref.watch(activitySummaryRepositoryProvider).count;
    final eventsCount = ref.watch(safetyEventRepositoryProvider).count;
    final checkInsCount = ref.watch(checkInRepositoryProvider).count;
    final notificationsCount = ref.watch(notificationRepositoryProvider).count;
    final syncSummary = ref.watch(dataSyncRepositoryProvider).getSyncSummary();
    final exporter = ref.read(jsonExportServiceProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizing.maxPhoneContentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.xl,
                    AppSpacing.pageMargin,
                    AppSpacing.sm,
                  ),
                  child: NwTopBar(
                    onBack: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(RoutePaths.settings);
                      }
                    },
                    title: 'Developer & JSON Export',
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: AppSpacing.pagePadding,
                    children: [
                      NwCard(
                        borderColor: AppColors.primary.withValues(alpha: 0.3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Icon(
                                  AppIcons.storage,
                                  color: AppColors.primary,
                                  size: 22,
                                ),
                                Text(
                                  'Local Data Architecture',
                                  style: AppTypography.titleMd.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const NwStatusBadge(
                                  label: 'AWS Sync Disabled',
                                  tone: NwBadgeTone.neutral,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Schema v${AppConstants.monitoringPayloadSchemaVersion} • Local Hive storage & JSON file export only. No cloud requests are made.',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Local record counts
                      NwCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local Repository Counts',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _CountRow(
                              label: 'Sensor Readings',
                              value: '$readingsCount',
                            ),
                            _CountRow(
                              label: 'Activity Summaries',
                              value: '$summariesCount',
                            ),
                            _CountRow(
                              label: 'Safety Events',
                              value: '$eventsCount',
                            ),
                            _CountRow(
                              label: 'Check-ins',
                              value: '$checkInsCount',
                            ),
                            _CountRow(
                              label: 'Notifications',
                              value: '$notificationsCount',
                            ),
                            const Divider(height: AppSpacing.md),
                            _CountRow(
                              label: 'Sync Queue (Pending / Batches)',
                              value:
                                  '${syncSummary.pendingCount} / ${syncSummary.totalBatches}',
                            ),
                            const SizedBox(height: AppSpacing.md),
                            NwButton(
                              label: 'Seed Sample Records (Simulated)',
                              variant: NwButtonVariant.secondaryAction,
                              icon: AppIcons.add,
                              onPressed: _busy ? null : _seedSimulatedRecords,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Local Caregiver Notification Simulator (Phase 7)
                      NwCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local Notification Simulator (Simulated)',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Triggers local-only caregiver inbox alerts & Android demo notifications. No AWS SNS requests or remote phone delivery.',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Generate Sample Notification',
                              variant: NwButtonVariant.neutral,
                              icon: AppIcons.notificationsActive,
                              onPressed: _busy
                                  ? null
                                  : () => _simulateNotification(
                                      SafetyEventType.unusualInactivity,
                                      'Sample Alert',
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Simulate SOS',
                              variant: NwButtonVariant.criticalAction,
                              icon: AppIcons.emergency,
                              onPressed: _busy
                                  ? null
                                  : () => _simulateNotification(
                                      SafetyEventType.emergencySos,
                                      'EMERGENCY_SOS',
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Simulate Unanswered Welfare Prompt',
                              variant: NwButtonVariant.outlined,
                              icon: AppIcons.notificationImportant,
                              onPressed: _busy
                                  ? null
                                  : () => _simulateNotification(
                                      SafetyEventType.unansweredWelfarePrompt,
                                      'UNANSWERED_WELFARE_PROMPT',
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Simulate Device Offline',
                              variant: NwButtonVariant.outlined,
                              icon: AppIcons.wifiOff,
                              onPressed: _busy
                                  ? null
                                  : () => _simulateNotification(
                                      SafetyEventType.deviceOffline,
                                      'DEVICE_OFFLINE',
                                    ),
                            ),
                            if (_lastSimulatedPayload != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                _lastSimulatedPayload!,
                                style: AppTypography.monoMd.copyWith(
                                  fontSize: 11,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // JSON Export Actions
                      NwCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Export Validated JSON Files',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Export Complete Monitoring Payload',
                              icon: AppIcons.dataObject,
                              onPressed: _busy
                                  ? null
                                  : () => _runExport(
                                      () => exporter.exportMonitoringPayload(
                                        _buildCurrentPayload(),
                                      ),
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Export Sensor Readings (JSON)',
                              variant: NwButtonVariant.neutral,
                              icon: AppIcons.download,
                              onPressed: _busy
                                  ? null
                                  : () => _runExport(() {
                                      final readings = ref
                                          .read(sensorReadingRepositoryProvider)
                                          .getRecentReadings(limit: 200);
                                      return exporter.exportSensorReadings(
                                        readings,
                                        userId: _activeUserId,
                                      );
                                    }),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Export Activity Summaries (JSON)',
                              variant: NwButtonVariant.neutral,
                              icon: AppIcons.download,
                              onPressed: _busy
                                  ? null
                                  : () => _runExport(() {
                                      final summaries = ref
                                          .read(
                                            activitySummaryRepositoryProvider,
                                          )
                                          .getSummaries(limit: 100);
                                      return exporter.exportActivitySummaries(
                                        summaries,
                                        userId: _activeUserId,
                                      );
                                    }),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Export Safety Events (JSON)',
                              variant: NwButtonVariant.neutral,
                              icon: AppIcons.download,
                              onPressed: _busy
                                  ? null
                                  : () => _runExport(() {
                                      final events = ref
                                          .read(safetyEventRepositoryProvider)
                                          .getEvents(limit: 100);
                                      return exporter.exportSafetyEvents(
                                        events,
                                        userId: _activeUserId,
                                      );
                                    }),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Create & Export Payload Batch',
                              variant: NwButtonVariant.outlined,
                              icon: AppIcons.download,
                              onPressed: _busy ? null : _createAndExportBatch,
                            ),
                          ],
                        ),
                      ),

                      if (_statusMessage != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.successContainer,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Text(
                            _statusMessage!,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSuccessContainer,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                      if (_errorMessage != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.criticalContainer,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onCriticalContainer,
                            ),
                          ),
                        ),
                      ],

                      if (_lastExport != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        NwCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Last Exported File',
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                _lastExport!.filePath,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Container(
                                width: double.infinity,
                                constraints: const BoxConstraints(
                                  maxHeight: 240,
                                ),
                                padding: const EdgeInsets.all(AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.sm,
                                  ),
                                  border: Border.all(
                                    color: AppColors.outlineVariant,
                                  ),
                                ),
                                child: SingleChildScrollView(
                                  child: SelectableText(
                                    _lastExport!.jsonContent,
                                    style: AppTypography.bodySm.copyWith(
                                      fontFamily: 'monospace',
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: AppSpacing.md),
                      // DynamoDB Preparation Mode Inspector (Zero live AWS calls)
                      NwCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'AWS DynamoDB Sync (Prep Mode)',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                NwStatusBadge(
                                  label: ref
                                          .watch(dynamoDbConfigProvider)
                                          .canAttemptLiveNetworkCalls
                                      ? 'Live Enabled'
                                      : 'Prep Guard Active',
                                  tone: NwBadgeTone.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Region: ${ref.watch(dynamoDbConfigProvider).region} • '
                              'Tables: ${ref.watch(dynamoDbConfigProvider).tables.recordsTable}, '
                              '${ref.watch(dynamoDbConfigProvider).tables.sensorReadingsTable}',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            NwButton(
                              label: 'Verify Offline DynamoDB Sync Guard',
                              variant: NwButtonVariant.neutral,
                              icon: AppIcons.storage,
                              onPressed: _busy
                                  ? null
                                  : () async {
                                      final sync = ref.read(
                                        dynamoDbDataSyncRepositoryProvider,
                                      );
                                      final res = await sync.syncPendingRecords(
                                        userId: _activeUserId,
                                        deviceId: _deviceId,
                                        timezone: 'Asia/Kolkata',
                                        monitoringStatus:
                                            MonitoringStatusModel.create(
                                              userId: _activeUserId,
                                              deviceId: _deviceId,
                                              status: MonitoringState.active,
                                            ),
                                        deviceStatus: DeviceStatusModel.create(
                                          deviceId: _deviceId,
                                        ),
                                      );
                                      if (!mounted) return;
                                      setState(() {
                                        _statusMessage =
                                            res.message ?? res.outcome.name;
                                      });
                                    },
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            NwButton(
                              label: 'Preview Today\'s DynamoDB Partition Keys',
                              variant: NwButtonVariant.outlined,
                              icon: AppIcons.dataObject,
                              onPressed: _busy
                                  ? null
                                  : () {
                                      final todayKeys =
                                          DynamoDbSchemaMapper
                                              .utcDateKeysForLocalDate(
                                                DateTime.now(),
                                              );
                                      setState(() {
                                        _statusMessage =
                                            'Date query PKs for $_activeUserId: '
                                            'Records=[${todayKeys.map((k) => DynamoDbSchemaMapper.userDatePk(_activeUserId, k)).join(', ')}], '
                                            'Sensors=[${todayKeys.map((k) => DynamoDbSchemaMapper.sensorDatePk(_activeUserId, k)).join(', ')}]';
                                      });
                                    },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            value,
            style: AppTypography.labelMd.copyWith(color: AppColors.onSurface),
          ),
        ],
      ),
    );
  }
}
