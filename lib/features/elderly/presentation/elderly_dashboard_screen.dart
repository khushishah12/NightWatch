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
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';
import 'package:nightwatch/services/sensor_service.dart';

/// Elderly Home Dashboard matching Stitch `elderly_home_dashboard/code.html`.
class ElderlyDashboardScreen extends ConsumerWidget {
  const ElderlyDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final settings = ref.watch(appSettingsProvider);
    final elderlyState = ref.watch(elderlyUiProvider);
    final sensorState = ref.watch(sensorControllerProvider);
    final sensorConfig = ref.watch(sensorConfigProvider);
    final routineEval = ref.watch(elderlyRoutineEvaluationProvider);
    final safetyState = ref.watch(safetyEngineProvider);
    final activePrompt = safetyState.activeWelfarePrompt;
    final l10n = ref.watch(l10nProvider);
    final isFreshAccount = ref.watch(isFreshAccountProvider);
    final connState = ref.watch(localConnectionProvider);
    final reminderState = ref.watch(reminderProvider);
    final winterState = ref.watch(winterShieldProvider);
    final firstName = user != null && user.fullName.trim().isNotEmpty
        ? user.firstName
        : elderlyState.profileName.split(' ').first;
    final isPaused = settings.monitoringPaused;
    final collectionDisabled = !sensorConfig.sensorCollectionEnabled;
    final isPermissionBlocked =
        sensorState.collectionStatus == SensorCollectionStatus.permissionDenied;
    final isUnavailable =
        sensorState.collectionStatus == SensorCollectionStatus.unavailable ||
        !sensorState.anySensorAvailable;
    final isStoppedOrErrored =
        sensorState.collectionStatus == SensorCollectionStatus.terminated ||
        sensorState.collectionStatus == SensorCollectionStatus.error;
    final sensorsCollecting =
        !isPaused &&
        !collectionDisabled &&
        sensorState.monitoringActive &&
        !isPermissionBlocked &&
        !isUnavailable &&
        !isStoppedOrErrored;

    final statusTitle = isPaused
        ? 'Monitoring is paused'
        : (collectionDisabled
              ? 'Sensor collection is off'
              : (isPermissionBlocked
                    ? 'Sensor permission needed'
                    : (isUnavailable
                          ? 'Sensors unavailable'
                          : (sensorsCollecting
                                ? 'You\'re all set!'
                                : 'Monitoring is inactive'))));

    final statusSubtitle = isPaused
        ? 'Tap here to review or resume your safety monitoring.'
        : (collectionDisabled
              ? 'Sensor collection is turned off in Monitoring Settings.'
              : (isPermissionBlocked
                    ? 'Allow motion permission so NightWatch can monitor safely.'
                    : (isUnavailable
                          ? 'No accelerometer or gyroscope was detected on this device.'
                          : (sensorsCollecting
                                ? 'Your NightWatch monitoring is active.'
                                : (sensorState.lastError ??
                                      sensorState.terminationReason ??
                                      'Tap Monitoring Status to start sensor monitoring.')))));

    final lastSensorLabel = sensorState.lastSensorUpdateAt != null
        ? 'Last sensor update ${DateTimeUtils.formatTime12Hour(sensorState.lastSensorUpdateAt!.toLocal())}'
        : (isPaused ? 'Paused by $firstName' : 'No sensor sample yet');

    final connectedNames = {
      ...connState.connectedCaregivers.map((c) => c.caregiverName),
      ...elderlyState.familyConnections.map((c) => c.name),
    };
    final familyNames = connectedNames.isEmpty
        ? 'No family connected yet'
        : connectedNames.join(', ');

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.xl,
        AppSpacing.pageMargin,
        AppSpacing.xl,
      ),
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  InkWell(
                    onTap: () => context.go(RoutePaths.roleSelection),
                    borderRadius: AppRadii.pillBorderRadius,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.surfaceCard,
                          width: 2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.shadowAmbient,
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          firstName.substring(0, 1).toUpperCase(),
                          style: AppTypography.titleLg.copyWith(
                            color: AppColors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateTimeUtils.formatHeaderDate(DateTime.now()),
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          'Good morning, $firstName',
                          style: AppTypography.headlineMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Stack(
              clipBehavior: Clip.none,
              children: [
                InkWell(
                  onTap: () => context.push(RoutePaths.elderlyAlerts),
                  borderRadius: AppRadii.pillBorderRadius,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: const Icon(
                      AppIcons.notificationsOutlined,
                      color: AppColors.onSurface,
                      size: 24,
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.secondaryAction,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Main Safety Status Card
        NwCard(
          onTap: () => context.push(
            isPaused
                ? RoutePaths.elderlyMonitoringPaused
                : RoutePaths.elderlyMonitoringStatus,
          ),
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: sensorsCollecting
              ? AppColors.outlineVariant
              : (isPermissionBlocked || isStoppedOrErrored
                    ? AppColors.criticalAction.withValues(alpha: 0.45)
                    : AppColors.warning.withValues(alpha: 0.6)),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: sensorsCollecting
                      ? AppColors.successContainer
                      : (isPermissionBlocked || isStoppedOrErrored
                            ? AppColors.criticalContainer
                            : AppColors.warningContainer),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  sensorsCollecting
                      ? AppIcons.checkCircle
                      : (isPaused
                            ? AppIcons.pauseCircle
                            : AppIcons.sensorsOff),
                  size: 44,
                  color: sensorsCollecting
                      ? AppColors.successAction
                      : (isPermissionBlocked || isStoppedOrErrored
                            ? AppColors.onCriticalContainer
                            : AppColors.onWarningContainer),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                statusTitle,
                textAlign: TextAlign.center,
                style: AppTypography.displayLgMobile.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                statusSubtitle,
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: AppRadii.pillBorderRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      AppIcons.schedule,
                      size: 16,
                      color: AppColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        lastSensorLabel,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (activePrompt != null && activePrompt.isPending) ...[
          const SizedBox(height: AppSpacing.md),
          NwCard(
            borderColor: AppColors.warning.withValues(alpha: 0.7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      AppIcons.wavingHand,
                      color: AppColors.onWarningContainer,
                      size: 24,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.welfareVoiceQuestion,
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${activePrompt.triggerEventType.displayLabel} — ${l10n.welfareVoiceInstruction}',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FilledButton(
                      onPressed: () =>
                          context.push(RoutePaths.elderlyWelfareCheck),
                      child: const Text('Respond Now'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => ref
                          .read(safetyEngineProvider.notifier)
                          .respondOkay(),
                      child: Text(l10n.imOkayLabel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        if (elderlyState.checkedInRecently) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.successContainer,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  AppIcons.verified,
                  color: AppColors.onSuccessContainer,
                  size: 24,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Thank you! Your family can see that you\'ve checked in.',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSuccessContainer,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),

        // Large Quick Actions
        NwButton(
          label: elderlyState.checkedInRecently
              ? (l10n.language.code == 'en'
                    ? 'Checked In — I\'m Okay'
                    : '${l10n.imOkayQuickAction} ✓')
              : l10n.imOkayQuickAction,
          variant: NwButtonVariant.successAction,
          icon: AppIcons.thumbUp,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () {
            ref.read(elderlyUiProvider.notifier).recordCheckIn();
            final checkInUserId = user?.id ?? 'elderly_001';
            ref.read(checkInRepositoryProvider).saveCheckIn(
              CheckInModel.create(
                userId: checkInUserId,
                status: 'okay',
                promptType: 'manual',
                responseNote: 'I\'m Okay home button',
                dataSource: DataSource.userAction,
              ),
            );
            ref.read(activityRefreshTickProvider.notifier).bump();
          },
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: l10n.sosQuickAction,
          variant: NwButtonVariant.criticalAction,
          icon: AppIcons.emergency,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () => context.push(RoutePaths.elderlySos),
        ),
        if (isFreshAccount &&
            elderlyState.emergencyContacts.isEmpty &&
            connState.connectedCaregivers.isEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          NwCard(
            borderColor: AppColors.primary.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.addFamilyPromptTitle,
                  style: AppTypography.titleMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.addFamilyPromptSubtitle,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          context.push(RoutePaths.elderlyProfileSetup),
                      icon: const Icon(AppIcons.personAdd, size: 18),
                      label: const Text('Add Family & Reminders'),
                    ),
                    OutlinedButton(
                      onPressed: () => context.go(RoutePaths.elderlyFamily),
                      child: const Text('Share Family Code'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (reminderState.dueReminders.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          for (final due in reminderState.dueReminders)
            NwCard(
              borderColor: AppColors.secondaryAction.withValues(alpha: 0.5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Due Reminder: ${due.title}',
                    style: AppTypography.titleMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${due.category.label} • ${due.formattedTime} • Set by ${due.createdByContactName}'
                    '${due.notes?.isNotEmpty == true ? '\n${due.notes}' : ''}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          ref
                              .read(reminderProvider.notifier)
                              .triggerAlarmPreview(due);
                          context.push(RoutePaths.elderlyReminderAlarm);
                        },
                        icon: const Icon(AppIcons.alarm, size: 18),
                        label: const Text('Ring Alarm Screen'),
                      ),
                      FilledButton.tonal(
                        onPressed: () => ref
                            .read(reminderProvider.notifier)
                            .acknowledgeReminder(due.reminderId),
                        child: const Text('Done / Taken'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.lg),

        // WinterShield – Protecting Elderly People During Winter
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    AppIcons.winterAc,
                    color: AppColors.winterNavy,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      l10n.winterShieldTitle,
                      style: AppTypography.titleMd.copyWith(
                        color: AppColors.winterNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  NwStatusBadge(
                    label: winterState.assessment.riskLevel.label,
                    tone: switch (winterState.assessment.riskLevel) {
                      WinterColdRiskLevel.low => NwBadgeTone.success,
                      WinterColdRiskLevel.moderate => NwBadgeTone.warning,
                      WinterColdRiskLevel.high => NwBadgeTone.critical,
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${winterState.weather.outdoorTempCelsius.toStringAsFixed(0)}°C ${winterState.weather.conditionLabel} (${winterState.weather.dataOrigin == WeatherDataOrigin.liveApi ? 'Live GPS' : 'Mock'}) • '
                'Indoor: ${winterState.coldRecord.indoorTempCelsius != null ? '${winterState.coldRecord.indoorTempCelsius!.toStringAsFixed(1)}°C' : 'Enter manually'}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${winterState.assessment.inactivitySummary} • Readiness ${winterState.readinessPercentage}%',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        context.push(RoutePaths.elderlyWinterShield),
                    icon: const Icon(AppIcons.thermostat, size: 18),
                    label: const Text('Open WinterShield'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        context.push(RoutePaths.elderlyWinterCheckIn),
                    icon: const Icon(AppIcons.warmDrink, size: 18),
                    label: const Text('Winter Check-in'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Daily Overview Cards
        _OverviewTile(
          icon: AppIcons.taskAlt,
          iconBg: AppColors.secondaryContainer,
          iconFg: AppColors.onSecondaryContainer,
          title: 'Today\'s Check-in',
          subtitle: elderlyState.lastCheckInLabel,
          onTap: () => context.push(RoutePaths.elderlyDailyCheckIn),
        ),
        const SizedBox(height: AppSpacing.md),
        _OverviewTile(
          icon: AppIcons.sensors,
          iconBg: AppColors.primaryContainer,
          iconFg: AppColors.onPrimaryContainer,
          title: 'Monitoring Status',
          subtitle: sensorsCollecting
              ? 'Active • ${sensorState.availabilitySummary}'
              : '${sensorState.collectionStatus.label} • ${sensorState.availabilitySummary}',
          onTap: () => context.push(
            isPaused
                ? RoutePaths.elderlyMonitoringPaused
                : RoutePaths.elderlyMonitoringStatus,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        NwCard(
          onTap: () => context.push(RoutePaths.elderlyMonitoringStatus),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Phone Sensors & Readiness',
                      style: AppTypography.titleMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    NwStatusBadge(
                      label: sensorsCollecting ? 'Active' : 'Inactive',
                      tone: sensorsCollecting
                          ? NwBadgeTone.success
                          : NwBadgeTone.warning,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Availability: ${sensorState.availabilitySummary}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Collection Status: ${sensorState.collectionStatus.label} • Permission: ${sensorState.activityPermission.label}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Activity: ${routineEval.hasAnyActivityData ? routineEval.latestActivityLevel.displayLabel : 'Awaiting samples'} • Routine: ${routineEval.status.label}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Reliability: ${safetyState.reliabilityStatus.summaryLabel}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              if (isPermissionBlocked) ...[
                const SizedBox(height: AppSpacing.sm),
                FilledButton.tonal(
                  onPressed: () => ref
                      .read(sensorControllerProvider.notifier)
                      .requestSensorPermissions(),
                  child: const Text('Grant Sensor Permission'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _OverviewTile(
          icon: AppIcons.notificationsActive,
          iconBg: AppColors.primaryContainer,
          iconFg: AppColors.onPrimaryContainer,
          title: l10n.remindersHeading,
          subtitle: reminderState.reminders.isEmpty
              ? 'Tap to add medicine or routine reminders'
              : '${reminderState.reminders.length} scheduled • Next: ${reminderState.reminders.first.formattedTime} (${reminderState.reminders.first.title})',
          onTap: () => context.push(RoutePaths.elderlyProfileSetup),
        ),
        const SizedBox(height: AppSpacing.md),
        _OverviewTile(
          icon: AppIcons.lovedOnesFilled,
          iconBg: AppColors.secondaryContainer,
          iconFg: AppColors.onSecondaryContainer,
          title: 'Connected Family',
          subtitle: familyNames,
          onTap: () => context.go(RoutePaths.elderlyFamily),
        ),
        const SizedBox(height: AppSpacing.md),
        _OverviewTile(
          icon: AppIcons.bedtime,
          iconBg: AppColors.surfaceContainer,
          iconFg: AppColors.onSurfaceVariant,
          title: 'Next Scheduled Check-in',
          subtitle: 'Tonight at 8:00 PM',
          onTap: () => context.push(RoutePaths.elderlyDailyCheckIn),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            AppConstants.activityDisclaimer,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewTile extends StatelessWidget {
  const _OverviewTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, size: 24, color: iconFg),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(
              AppIcons.chevronRight,
              size: 22,
              color: AppColors.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}
