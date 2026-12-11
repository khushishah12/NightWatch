import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';

/// Elderly Activity & Routine overview screen matching Stitch `activity_and_routine/code.html`
/// connected to real activity classification summaries and routine baseline logic.
class ElderlyActivityScreen extends ConsumerWidget {
  const ElderlyActivityScreen({super.key});

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '0m';
    final hours = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${mins}m';
    if (mins > 0) return '${mins}m';
    return '${totalSeconds}s';
  }

  String _formatHourMinute(int hour, int minute) {
    final dt = DateTime(2026, 1, 1, hour, minute);
    return DateTimeUtils.formatTime12Hour(dt);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final elderlyState = ref.watch(elderlyUiProvider);
    final sensorState = ref.watch(sensorControllerProvider);
    final routineConfig = ref.watch(routineConfigProvider);
    final evaluation = ref.watch(elderlyRoutineEvaluationProvider);
    final userId = ref.watch(currentUserProvider)?.id ?? 'elderly_001';
    final realCheckIns = ref
        .watch(checkInRepositoryProvider)
        .getCheckIns(userId: userId, limit: 5);

    final isPaused = settings.monitoringPaused;
    final sensorsActive = !isPaused && sensorState.monitoringActive;

    final dataOriginBadge = evaluation.hasRealActivityData
        ? 'Real Sensor Data (${evaluation.realSummaryCount})'
        : (evaluation.simulatedSummaryCount > 0
              ? 'Simulated Sample Data (${evaluation.simulatedSummaryCount})'
              : 'Awaiting Live Sensor Data');

    final dataOriginTone = evaluation.hasRealActivityData
        ? NwBadgeTone.success
        : (evaluation.simulatedSummaryCount > 0
              ? NwBadgeTone.primary
              : NwBadgeTone.neutral);

    final routineBadgeTone = switch (evaluation.status) {
      RoutineAlignmentStatus.onTrack => NwBadgeTone.success,
      RoutineAlignmentStatus.quietPeriod => NwBadgeTone.primary,
      RoutineAlignmentStatus.watchCandidate => NwBadgeTone.warning,
      RoutineAlignmentStatus.buildingBaseline => NwBadgeTone.neutral,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.xl,
        AppSpacing.pageMargin,
        AppSpacing.xl,
      ),
      children: [
        // Header
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateTimeUtils.formatHeaderDate(DateTime.now()),
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'Your Daily Routine',
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => context.push(
                  isPaused
                      ? RoutePaths.elderlyMonitoringPaused
                      : RoutePaths.elderlyMonitoringStatus,
                ),
                child: NwStatusBadge(
                  label: isPaused
                      ? 'Monitoring Paused'
                      : (sensorsActive ? 'Monitoring On' : 'Monitoring Inactive'),
                  tone: sensorsActive
                      ? NwBadgeTone.success
                      : NwBadgeTone.warning,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: NwStatusBadge(label: dataOriginBadge, tone: dataOriginTone),
        ),
        const SizedBox(height: AppSpacing.md),

        // Explanation Banner (explicitly stating smartphone-estimated metrics)
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.primaryContainer.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                AppIcons.info,
                size: 22,
                color: AppColors.onPrimaryContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${AppConstants.activityDisclaimer} Estimated smartphone-based metrics help track your configured routine.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Today's Activity Card
        NwCard(
          borderRadius: AppRadii.xl,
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
                      'Today\'s Estimated Activity',
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    NwStatusBadge(
                      label: evaluation.hasAnyActivityData
                          ? evaluation.latestActivityLevel.displayLabel
                          : 'No readings yet',
                      tone: evaluation.latestActivityLevel ==
                              ActivityLevel.suddenMovement
                          ? NwBadgeTone.warning
                          : NwBadgeTone.primary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              for (var i = 0; i < evaluation.periodBreakdowns.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                _RoutineProgressRow(
                  period:
                      '${evaluation.periodBreakdowns[i].title} (${evaluation.periodBreakdowns[i].timeRangeLabel})',
                  status: evaluation.periodBreakdowns[i].statusLabel,
                  statusColor: evaluation.periodBreakdowns[i].hasData
                      ? AppColors.secondaryAction
                      : AppColors.onSurfaceVariant,
                  fraction: evaluation.periodBreakdowns[i].activityFraction,
                  barColor: evaluation.periodBreakdowns[i].hasData
                      ? AppColors.secondary
                      : AppColors.outlineVariant,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Active & Stationary Duration Summary Cards
        Row(
          children: [
            Expanded(
              child: NwCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      AppIcons.activity,
                      size: 24,
                      color: AppColors.secondaryAction,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Est. Active Time',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDuration(evaluation.todayActiveSeconds),
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      'Score ${evaluation.todayAverageMovementScore}',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: NwCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      AppIcons.bedtime,
                      size: 24,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Est. Stationary Time',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDuration(evaluation.todayStationarySeconds),
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      'Confidence ${(evaluation.latestConfidence * 100).round()}%',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Routine Status & Baseline Card
        NwCard(
          borderRadius: AppRadii.xl,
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
                      'Routine & Baseline Status',
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    NwStatusBadge(
                      label: evaluation.status.label,
                      tone: routineBadgeTone,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                evaluation.explanation,
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Wake-up ${_formatHourMinute(routineConfig.wakeHour, routineConfig.wakeMinute)} • Sleep ${_formatHourMinute(routineConfig.sleepHour, routineConfig.sleepMinute)} • Check-in ${_formatHourMinute(routineConfig.morningCheckInHour, routineConfig.morningCheckInMinute)}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Baseline: ${evaluation.baseline.sourceLabel}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              if (evaluation.candidates.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.warningContainer,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Text(
                    'Pattern Note: ${evaluation.candidates.first.title} — ${evaluation.candidates.first.description}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onWarningContainer,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push(RoutePaths.elderlyProfileSetup),
                  child: Text(
                    'Edit Routine Schedule',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.secondaryAction,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Check-in History (Real records first, demo fallback clearly labeled)
        NwCard(
          borderRadius: AppRadii.xl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  children: [
                    Text(
                      'Check-in History',
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          context.push(RoutePaths.elderlyDailyCheckIn),
                      child: Text(
                        'Check in now',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.secondaryAction,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (realCheckIns.isNotEmpty)
                for (var i = 0; i < realCheckIns.length; i++) ...[
                  if (i > 0) const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateTimeUtils.formatTime12Hour(
                                  realCheckIns[i].timestamp.toLocal(),
                                ),
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              Text(
                                realCheckIns[i].responseNote ??
                                    'Saved check-in (${realCheckIns[i].promptType})',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        NwStatusBadge(
                          label: realCheckIns[i].status,
                          tone: realCheckIns[i].status.toLowerCase().contains('ok')
                              ? NwBadgeTone.success
                              : NwBadgeTone.warning,
                          showDot: false,
                        ),
                      ],
                    ),
                  ),
                ]
              else if (settings.demoModeEnabled) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    'Demo preview check-ins (no real check-ins recorded yet)',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                for (var i = 0; i < elderlyState.checkInHistory.length; i++) ...[
                  if (i > 0) const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                elderlyState.checkInHistory[i].timestamp,
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              Text(
                                elderlyState.checkInHistory[i].title,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        NwStatusBadge(
                          label: elderlyState.checkInHistory[i].responseLabel,
                          tone: elderlyState.checkInHistory[i].isOkay
                              ? NwBadgeTone.success
                              : NwBadgeTone.warning,
                          showDot: false,
                        ),
                      ],
                    ),
                  ),
                ],
              ] else
                Text(
                  'No check-ins recorded yet.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: AppColors.winterFrostGradient,
            borderRadius: BorderRadius.circular(AppRadii.xl),
            border: Border.all(color: AppColors.winterFrostBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    AppIcons.winterAc,
                    size: 20,
                    color: AppColors.winterNavy,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Winter Activity & Mobility',
                    style: AppTypography.titleMd.copyWith(
                      color: AppColors.winterNavy,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Gentle indoor movement helps maintain warmth and circulation during cold hours. Take short 2–3 minute indoor walks safely.',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.tonalIcon(
                onPressed: () => context.push(RoutePaths.elderlyWinterShield),
                icon: const Icon(AppIcons.thermostat, size: 18),
                label: const Text('Open WinterShield Safety'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoutineProgressRow extends StatelessWidget {
  const _RoutineProgressRow({
    required this.period,
    required this.status,
    required this.statusColor,
    required this.fraction,
    required this.barColor,
  });

  final String period;
  final String status;
  final Color statusColor;
  final double fraction;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.sm,
            children: [
              Text(
                period,
                style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
              ),
              Text(
                status,
                style: AppTypography.labelMd.copyWith(color: statusColor),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: AppRadii.pillBorderRadius,
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 12,
            backgroundColor: AppColors.surfaceContainer,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
