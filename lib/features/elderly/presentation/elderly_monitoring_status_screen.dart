import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Elderly Monitoring Status view explaining smartphone-based safety readiness
/// and linking to Pause Monitoring or Permissions.
class ElderlyMonitoringStatusScreen extends ConsumerWidget {
  const ElderlyMonitoringStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final permState = ref.watch(permissionsUiProvider);
    final sensorState = ref.watch(sensorControllerProvider);
    final routineEval = ref.watch(elderlyRoutineEvaluationProvider);
    final safetyState = ref.watch(safetyEngineProvider);
    final appConfig = ref.watch(appConfigProvider);
    final isPaused = settings.monitoringPaused;
    final isActivelyCollecting = !isPaused && sensorState.monitoringActive;
    final showDevTools =
        appConfig.environmentName == 'development' || settings.demoModeEnabled;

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
                    title: 'Monitoring Status',
                    trailing: NwStatusBadge(
                      label: isPaused
                          ? 'Paused'
                          : (isActivelyCollecting ? 'Active' : 'Inactive'),
                      tone: isActivelyCollecting
                          ? NwBadgeTone.success
                          : NwBadgeTone.warning,
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      children: [
                        NwCard(
                          padding: AppSpacing.cardPaddingLarge,
                          borderRadius: AppRadii.xl,
                          borderColor: isPaused
                              ? AppColors.warning.withValues(alpha: 0.5)
                              : AppColors.outlineVariant,
                          child: Column(
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: isPaused
                                      ? AppColors.warningContainer
                                      : AppColors.successContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isPaused
                                      ? AppIcons.pauseCircle
                                      : AppIcons.sensors,
                                  size: 42,
                                  color: isPaused
                                      ? AppColors.onWarningContainer
                                      : AppColors.successAction,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                isPaused
                                    ? 'Monitoring is paused'
                                    : (isActivelyCollecting
                                          ? 'Monitoring is active on this phone'
                                          : sensorState.collectionStatus.label),
                                textAlign: TextAlign.center,
                                style: AppTypography.headlineMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                isPaused
                                    ? 'Your family can see that monitoring is paused until you resume.'
                                    : (isActivelyCollecting
                                          ? 'NightWatch is actively reading real phone motion sensors and daily check-ins.'
                                          : (sensorState.lastError ??
                                                sensorState.terminationReason ??
                                                'Sensor collection is currently inactive.')),
                                textAlign: TextAlign.center,
                                style: AppTypography.bodyLg.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Phone Readiness',
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              _ReadinessRow(
                                label: 'Accelerometer Hardware',
                                status: sensorState.accelerometerAvailable
                                    ? (sensorState.accelerometerStreamAlive
                                          ? 'Streaming'
                                          : 'Available')
                                    : 'Unavailable',
                                ok: sensorState.accelerometerAvailable,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Gyroscope Hardware',
                                status: sensorState.gyroscopeAvailable
                                    ? (sensorState.gyroscopeStreamAlive
                                          ? 'Streaming'
                                          : 'Available')
                                    : 'Unavailable',
                                ok: sensorState.gyroscopeAvailable,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Motion Permission',
                                status: sensorState.activityPermission.label,
                                ok: sensorState.activityPermission.isGranted,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Notification Permission',
                                status: permState.notificationsEnabled &&
                                        sensorState.notificationPermission.isGranted
                                    ? 'Granted'
                                    : sensorState.notificationPermission.label,
                                ok: sensorState.notificationPermission.isGranted,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Background Foreground Service',
                                status: sensorState.foregroundServiceActive
                                    ? 'Active'
                                    : (sensorState.ignoringBatteryOptimizations
                                          ? 'Ready'
                                          : 'Battery Limited'),
                                ok: sensorState.foregroundServiceActive ||
                                    sensorState.ignoringBatteryOptimizations,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Last Sensor Update',
                                status: sensorState.lastSensorUpdateAt != null
                                    ? DateTimeUtils.formatTime12Hour(
                                        sensorState.lastSensorUpdateAt!.toLocal(),
                                      )
                                    : 'None yet',
                                ok: sensorState.lastSensorUpdateAt != null,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Latest Activity & Routine',
                                status: routineEval.hasAnyActivityData
                                    ? '${routineEval.latestActivityLevel.displayLabel} (${routineEval.status.label})'
                                    : routineEval.status.label,
                                ok: routineEval.candidates.isEmpty,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Safety Engine Reliability',
                                status: safetyState.reliabilityStatus.summaryLabel,
                                ok: safetyState.reliabilityStatus.isReliable,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '${safetyState.reliabilityStatus.detailMessage} Recorded safety events: ${safetyState.events.length}. Missing readings are never treated as an emergency.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        if (isPaused)
                          NwButton(
                            label: 'Open Paused Screen',
                            variant: NwButtonVariant.successAction,
                            icon: AppIcons.playCircle,
                            onPressed: () =>
                                context.push(RoutePaths.elderlyMonitoringPaused),
                          )
                        else
                          NwButton(
                            label: 'Pause Monitoring',
                            variant: NwButtonVariant.neutral,
                            icon: AppIcons.pauseCircle,
                            onPressed: () async {
                              await ref
                                  .read(appSettingsProvider.notifier)
                                  .toggleMonitoringPaused();
                              if (!context.mounted) return;
                              context.push(RoutePaths.elderlyMonitoringPaused);
                            },
                          ),
                        const SizedBox(height: AppSpacing.sm),
                        NwButton(
                          label: 'Request / Refresh Sensor Permissions',
                          variant: NwButtonVariant.primary,
                          onPressed: () => ref
                              .read(sensorControllerProvider.notifier)
                              .requestSensorPermissions(),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        NwButton(
                          label: 'Battery Optimization Settings',
                          variant: NwButtonVariant.outlined,
                          onPressed: () => ref
                              .read(sensorControllerProvider.notifier)
                              .requestBatteryOptimizationExemption(),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        NwButton(
                          label: 'Review Privacy & Permissions',
                          variant: NwButtonVariant.outlined,
                          onPressed: () => context.push(RoutePaths.permissions),
                        ),
                        if (showDevTools) ...[
                          const SizedBox(height: AppSpacing.sm),
                          NwButton(
                            label: 'Open Live Sensor Diagnostics',
                            variant: NwButtonVariant.outlined,
                            icon: AppIcons.bugReport,
                            onPressed: () => context.push(
                              RoutePaths.developerSensorDiagnostics,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            gradient: AppColors.winterFrostGradient,
                            borderRadius: BorderRadius.circular(AppRadii.xl),
                            border: Border.all(
                              color: AppColors.winterFrostBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Winter Fall Prevention',
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.winterNavy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Wear non-slip footwear indoors, keep hallway lights on, and avoid foggy outdoor steps while NightWatch fall-like motion detection stays active.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              FilledButton.tonal(
                                onPressed: () => context.push(
                                  RoutePaths.elderlyWinterShield,
                                ),
                                child: const Text(
                                  'Open Winter Fall Checklist',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({
    required this.label,
    required this.status,
    required this.ok,
  });

  final String label;
  final String status;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
          ),
          NwStatusBadge(
            label: status,
            tone: ok ? NwBadgeTone.success : NwBadgeTone.warning,
          ),
        ],
      ),
    );
  }
}
