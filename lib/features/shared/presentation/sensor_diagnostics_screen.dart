import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/configuration/sensor_config.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/services/sensor_service.dart';

/// Development-only diagnostics view displaying live X, Y, Z values from
/// `sensors_plus`, hardware availability, permission/battery state, and
/// [SensorConfig] controls.
class SensorDiagnosticsScreen extends ConsumerStatefulWidget {
  const SensorDiagnosticsScreen({super.key});

  @override
  ConsumerState<SensorDiagnosticsScreen> createState() =>
      _SensorDiagnosticsScreenState();
}

class _SensorDiagnosticsScreenState
    extends ConsumerState<SensorDiagnosticsScreen> {
  String? _feedback;
  String? _error;

  String _formatTimestamp(DateTime? dt) {
    if (dt == null) return 'No sample yet';
    return DateTimeUtils.toUtcIsoString(dt);
  }

  Future<void> _exportRealReadings() async {
    setState(() {
      _feedback = null;
      _error = null;
    });
    try {
      final result = await ref
          .read(sensorControllerProvider.notifier)
          .exportSensorReadingsJson();
      if (!mounted) return;
      setState(() {
        _feedback =
            'Exported ${result.recordCount} readings to ${result.fileName}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(sensorControllerProvider);
    final config = ref.watch(sensorConfigProvider);
    final storedReadings = ref.watch(sensorReadingRepositoryProvider).count;
    final storedSummaries = ref.watch(activitySummaryRepositoryProvider).count;

    final badgeTone = snapshot.monitoringActive
        ? NwBadgeTone.success
        : (snapshot.collectionStatus == SensorCollectionStatus.error ||
                  snapshot.collectionStatus ==
                      SensorCollectionStatus.permissionDenied
              ? NwBadgeTone.critical
              : NwBadgeTone.warning);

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
                        context.go(RoutePaths.elderlyDashboard);
                      }
                    },
                    title: 'Sensor Diagnostics',
                    trailing: NwStatusBadge(
                      label: snapshot.collectionStatus.label,
                      tone: badgeTone,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: AppSpacing.pagePadding,
                    children: [
                      // Live Accelerometer Card
                      _AxisLiveCard(
                        title: 'Accelerometer (with Gravity)',
                        subtitle:
                            'Raw hardware stream in m/s^2 (stationary ~9.81 on vertical axis)',
                        available: snapshot.accelerometerAvailable,
                        streamAlive: snapshot.accelerometerStreamAlive,
                        reading: snapshot.latestAccelerometer,
                        timestampLabel: _formatTimestamp(
                          snapshot.latestAccelerometer?.timestamp,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Live Gyroscope Card
                      _AxisLiveCard(
                        title: 'Gyroscope',
                        subtitle: 'Angular velocity around X, Y, Z in rad/s',
                        available: snapshot.gyroscopeAvailable,
                        streamAlive: snapshot.gyroscopeStreamAlive,
                        reading: snapshot.latestGyroscope,
                        timestampLabel: _formatTimestamp(
                          snapshot.latestGyroscope?.timestamp,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // System Readiness & Counters
                      NwCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Android Background & Permissions',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _DiagRow(
                              label: 'Monitoring Active',
                              value: snapshot.monitoringActive ? 'Yes' : 'No',
                            ),
                            _DiagRow(
                              label: 'Activity Permission',
                              value: snapshot.activityPermission.label,
                            ),
                            _DiagRow(
                              label: 'Notification Permission',
                              value: snapshot.notificationPermission.label,
                            ),
                            _DiagRow(
                              label: 'Foreground Service',
                              value: snapshot.foregroundServiceActive
                                  ? 'Running'
                                  : 'Inactive',
                            ),
                            _DiagRow(
                              label: 'Battery Exemption',
                              value: snapshot.ignoringBatteryOptimizations
                                  ? 'Exempted'
                                  : 'Restricted',
                            ),
                            _DiagRow(
                              label: 'Captured Samples (Session)',
                              value: '${snapshot.totalCapturedSamples}',
                            ),
                            _DiagRow(
                              label: 'Stored Raw / Summaries',
                              value: '$storedReadings / $storedSummaries',
                            ),
                            if (snapshot.lastError != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'Error: ${snapshot.lastError}',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.criticalAction,
                                ),
                              ),
                            ],
                            if (snapshot.terminationReason != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Status note: ${snapshot.terminationReason}',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onWarningContainer,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                FilledButton.tonal(
                                  onPressed: () => ref
                                      .read(sensorControllerProvider.notifier)
                                      .requestSensorPermissions(),
                                  child: const Text('Request Permissions'),
                                ),
                                FilledButton.tonal(
                                  onPressed: () => ref
                                      .read(sensorControllerProvider.notifier)
                                      .requestBatteryOptimizationExemption(),
                                  child: const Text('Battery Exemption'),
                                ),
                                OutlinedButton(
                                  onPressed: () => ref
                                      .read(sensorControllerProvider.notifier)
                                      .openPermissionSettings(),
                                  child: const Text('App Settings'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Configurable Sensor Settings
                      NwCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sampling & Retention Config',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Sensor Collection Enabled',
                                    style: AppTypography.bodyMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                Switch.adaptive(
                                  value: config.sensorCollectionEnabled,
                                  onChanged: (val) => ref
                                      .read(sensorConfigProvider.notifier)
                                      .setSensorCollectionEnabled(val),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Sampling Frequency',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                for (final preset
                                    in SensorSamplingPreset.values)
                                  ChoiceChip(
                                    label: Text(preset.label),
                                    selected:
                                        config.samplingIntervalMs ==
                                        preset.intervalMs,
                                    onSelected: (_) => ref
                                        .read(sensorConfigProvider.notifier)
                                        .setSamplingPreset(preset),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Aggregation Interval (${config.aggregationIntervalSeconds}s)',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              children: [
                                for (final sec in [15, 30, 60, 300])
                                  ChoiceChip(
                                    label: Text('${sec}s'),
                                    selected:
                                        config.aggregationIntervalSeconds ==
                                        sec,
                                    onSelected: (_) => ref
                                        .read(sensorConfigProvider.notifier)
                                        .setAggregationIntervalSeconds(sec),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Max Readings Per Batch (${config.maxReadingsPerBatch})',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              children: [
                                for (final batchSize in [25, 50, 100])
                                  ChoiceChip(
                                    label: Text('$batchSize'),
                                    selected:
                                        config.maxReadingsPerBatch == batchSize,
                                    onSelected: (_) => ref
                                        .read(sensorConfigProvider.notifier)
                                        .setMaxReadingsPerBatch(batchSize),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Controls & Export
                      NwButton(
                        label: snapshot.monitoringActive
                            ? 'Stop Sensor Monitoring'
                            : 'Start Sensor Monitoring',
                        variant: snapshot.monitoringActive
                            ? NwButtonVariant.criticalAction
                            : NwButtonVariant.successAction,
                        icon: snapshot.monitoringActive
                            ? AppIcons.pauseCircle
                            : AppIcons.playCircle,
                        onPressed: () {
                          final notifier = ref.read(
                            sensorControllerProvider.notifier,
                          );
                          if (snapshot.monitoringActive) {
                            notifier.stopMonitoring();
                          } else {
                            notifier.startMonitoring();
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      NwButton(
                        label: 'Flush, Aggregate & Export Sensor JSON',
                        variant: NwButtonVariant.primary,
                        icon: AppIcons.download,
                        onPressed: _exportRealReadings,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      NwButton(
                        label: 'Open Developer & Payload Export',
                        variant: NwButtonVariant.outlined,
                        icon: AppIcons.dataObject,
                        onPressed: () =>
                            context.push(RoutePaths.developerDataExport),
                      ),

                      if (_feedback != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.successContainer,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Text(
                            _feedback!,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSuccessContainer,
                            ),
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.criticalContainer,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Text(
                            _error!,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onCriticalContainer,
                            ),
                          ),
                        ),
                      ],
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

class _AxisLiveCard extends StatelessWidget {
  const _AxisLiveCard({
    required this.title,
    required this.subtitle,
    required this.available,
    required this.streamAlive,
    required this.reading,
    required this.timestampLabel,
  });

  final String title;
  final String subtitle;
  final bool available;
  final bool streamAlive;
  final SensorReadingModel? reading;
  final String timestampLabel;

  @override
  Widget build(BuildContext context) {
    final x = reading != null ? reading!.x.toStringAsFixed(3) : '--';
    final y = reading != null ? reading!.y.toStringAsFixed(3) : '--';
    final z = reading != null ? reading!.z.toStringAsFixed(3) : '--';

    return NwCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  title,
                  style: AppTypography.titleMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                NwStatusBadge(
                  label: !available
                      ? 'Unavailable'
                      : (streamAlive ? 'Streaming' : 'Ready'),
                  tone: !available
                      ? NwBadgeTone.neutral
                      : (streamAlive
                            ? NwBadgeTone.success
                            : NwBadgeTone.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppTypography.bodySm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _AxisTile(axis: 'X', value: x)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _AxisTile(axis: 'Y', value: y)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _AxisTile(axis: 'Z', value: z)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Timestamp (UTC): $timestampLabel',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AxisTile extends StatelessWidget {
  const _AxisTile({required this.axis, required this.value});

  final String axis;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            axis,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTypography.titleMd.copyWith(
                fontFamily: 'monospace',
                color: AppColors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagRow extends StatelessWidget {
  const _DiagRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySm.copyWith(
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
