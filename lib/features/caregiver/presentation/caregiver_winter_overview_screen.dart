import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';

/// Detailed Caregiver WinterShield Overview screen showing cold-safety risk,
/// indoor/outdoor temperature provenance, last winter wellness check-in,
/// prolonged inactivity indicators, fog advisories, preparedness progress,
/// and Urgent vs Informational alert separation.
class CaregiverWinterOverviewScreen extends ConsumerWidget {
  const CaregiverWinterOverviewScreen({super.key});

  NwBadgeTone _riskTone(WinterColdRiskLevel level) {
    return switch (level) {
      WinterColdRiskLevel.low => NwBadgeTone.success,
      WinterColdRiskLevel.moderate => NwBadgeTone.warning,
      WinterColdRiskLevel.high => NwBadgeTone.critical,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final winter = ref.watch(winterShieldProvider);
    final selectedView = ref.watch(selectedConnectedElderlyProvider);
    final allAlerts = ref.watch(allSafetyAlertsProvider);
    final personName = selectedView?.summary.name ?? 'Elderly Member';
    final latestCheckIn = winter.latestCheckIn;
    final urgentSafetyAlerts =
        allAlerts.where((a) => !a.resolved).take(3).toList(growable: false);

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
                    AppSpacing.lg,
                    AppSpacing.pageMargin,
                    AppSpacing.sm,
                  ),
                  child: NwTopBar(
                    onBack: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(RoutePaths.caregiverDashboard);
                      }
                    },
                    title: 'WinterShield Caregiver View',
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: AppSpacing.pagePadding,
                    children: [
                      // Header Profile Banner
                      Container(
                        padding: AppSpacing.cardPaddingLarge,
                        decoration: BoxDecoration(
                          gradient: AppColors.winterHeaderGradient,
                          borderRadius: BorderRadius.circular(AppRadii.xl),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    personName,
                                    style: AppTypography.headlineMd.copyWith(
                                      color: AppColors.onPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label: winter.assessment.riskLevel.label,
                                  tone: _riskTone(winter.assessment.riskLevel),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'NightWatch WinterShield • ${winter.assessment.riskLevel.summary}',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.winterFrostEnd,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Cold-Safety & Weather Overview
                      Container(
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
                              'Cold-Safety & Weather Conditions',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.winterNavy,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Outdoor (${winter.weather.dataOrigin.label}): ${winter.weather.outdoorTempCelsius.toStringAsFixed(1)}°C • ${winter.weather.conditionLabel} (${winter.weather.fogLevel})',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Indoor: ${winter.coldRecord.indoorTempCelsius != null ? '${winter.coldRecord.indoorTempCelsius!.toStringAsFixed(1)}°C' : 'Not recorded'} (${winter.coldRecord.indoorTempSource.label})',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Self-Reported Thermal Comfort: ${winter.coldRecord.thermalFeeling.label}',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              winter.weather.advisoryDetail,
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Winter Wellness Check-In & Unusual Inactivity
                      NwCard(
                        borderRadius: AppRadii.xl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Winter Wellness Check-in',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label: latestCheckIn == null
                                      ? 'Pending'
                                      : (latestCheckIn.isConcerning
                                            ? 'Needs Attention'
                                            : 'Completed'),
                                  tone: latestCheckIn == null
                                      ? NwBadgeTone.neutral
                                      : (latestCheckIn.isConcerning
                                            ? NwBadgeTone.warning
                                            : NwBadgeTone.success),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (latestCheckIn == null)
                              Text(
                                'No Winter Wellness check-in submitted yet today.',
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              )
                            else ...[
                              Text(
                                'Submitted at ${DateTimeUtils.formatTime12Hour(latestCheckIn.timestamp.toLocal())} • ${latestCheckIn.summaryLabel}',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              _CheckInRow(
                                label: 'Warm enough',
                                value: latestCheckIn.feelingWarmEnough,
                              ),
                              _CheckInRow(
                                label: 'Had warm drink',
                                value: latestCheckIn.hadWarmDrink,
                              ),
                              _CheckInRow(
                                label: 'Eaten properly today',
                                value: latestCheckIn.eatenProperlyToday,
                              ),
                              _CheckInRow(
                                label: 'Feeling okay',
                                value: latestCheckIn.feelingOkay,
                              ),
                              _CheckInRow(
                                label: 'Needs assistance',
                                value: latestCheckIn.needsAssistance,
                                alertOnTrue: true,
                              ),
                            ],
                            const Divider(height: AppSpacing.lg),
                            Row(
                              children: [
                                Icon(
                                  AppIcons.directionsWalk,
                                  color: winter
                                          .assessment
                                          .prolongedInactivityDetected
                                      ? AppColors.warning
                                      : AppColors.secondaryAction,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'Mobility / Inactivity: ${winter.assessment.inactivitySummary}',
                                    style: AppTypography.bodySm.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Preparedness Checklist Progress
                      NwCard(
                        borderRadius: AppRadii.xl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Winter Emergency Preparedness',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                NwStatusBadge(
                                  label:
                                      '${winter.readinessCompletedCount}/${winter.readinessChecklist.length} (${winter.readinessPercentage}%)',
                                  tone: winter.readinessPercentage >= 80
                                      ? NwBadgeTone.success
                                      : NwBadgeTone.warning,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            LinearProgressIndicator(
                              value: winter.readinessPercentage / 100.0,
                              minHeight: 8,
                              borderRadius: AppRadii.pillBorderRadius,
                              backgroundColor: AppColors.surfaceContainer,
                              color: AppColors.winterIce,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            for (final item in winter.readinessChecklist)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      item.completed
                                          ? AppIcons.checkCircle
                                          : AppIcons.radioUnchecked,
                                      size: 18,
                                      color: item.completed
                                          ? AppColors.success
                                          : AppColors.mutedGrey,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Urgent Alerts vs Informational Winter Reminders
                      NwCard(
                        borderRadius: AppRadii.xl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Urgent Alerts vs Winter Reminders',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Urgent Safety & Cold Alerts',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.criticalAction,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (winter.urgentAlerts.isEmpty &&
                                urgentSafetyAlerts.isEmpty)
                              Text(
                                'No urgent fall, SOS, or cold alerts active.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              )
                            else ...[
                              for (final alert in winter.urgentAlerts)
                                _AlertTile(
                                  title: alert.title,
                                  detail: alert.detail,
                                  isUrgent: true,
                                ),
                              for (final sAlert in urgentSafetyAlerts)
                                _AlertTile(
                                  title: sAlert.title,
                                  detail:
                                      '${sAlert.badgeLabel} • ${sAlert.timestampLabel}',
                                  isUrgent: true,
                                ),
                            ],
                            const Divider(height: AppSpacing.lg),
                            Text(
                              'Informational Winter Reminders',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.winterNavy,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (winter.informationalReminders.isEmpty)
                              Text(
                                'No informational reminders right now.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              )
                            else
                              for (final rem in winter.informationalReminders)
                                _AlertTile(
                                  title: rem.title,
                                  detail: rem.detail,
                                  isUrgent: false,
                                ),
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.go(RoutePaths.caregiverAlerts),
                              icon: const Icon(
                                AppIcons.notificationsOutlined,
                                size: 18,
                              ),
                              label: const Text('Open Full Alerts Inbox'),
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

class _CheckInRow extends StatelessWidget {
  const _CheckInRow({
    required this.label,
    required this.value,
    this.alertOnTrue = false,
  });

  final String label;
  final bool value;
  final bool alertOnTrue;

  @override
  Widget build(BuildContext context) {
    final isWarning = alertOnTrue ? value : !value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySm.copyWith(color: AppColors.onSurface),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          NwStatusBadge(
            label: value ? 'Yes' : 'No',
            tone: isWarning ? NwBadgeTone.warning : NwBadgeTone.success,
          ),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.title,
    required this.detail,
    required this.isUrgent,
  });

  final String title;
  final String detail;
  final bool isUrgent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: isUrgent
            ? AppColors.criticalContainer
            : AppColors.winterFrostStart,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: isUrgent
              ? AppColors.critical.withValues(alpha: 0.4)
              : AppColors.winterFrostBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.labelMd.copyWith(
              color: isUrgent
                  ? AppColors.onCriticalContainer
                  : AppColors.winterNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            style: AppTypography.bodySm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
