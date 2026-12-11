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
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';

/// Family Home Dashboard matching Stitch `family_home_dashboard/code.html`.
class CaregiverDashboardScreen extends ConsumerWidget {
  const CaregiverDashboardScreen({super.key});

  void _callLovedOne(BuildContext context, LovedOneSummary person) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Calling ${person.name} (${person.phoneNumber})...')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final caregiverState = ref.watch(caregiverUiProvider);
    final elderlyViews = ref.watch(connectedElderlyViewsProvider);
    final inboxState = ref.watch(notificationInboxProvider);
    final safetyState = ref.watch(safetyEngineProvider);
    final allAlerts = ref.watch(allSafetyAlertsProvider);
    final winterState = ref.watch(winterShieldProvider);
    final firstName = user != null && user.fullName.trim().isNotEmpty
        ? user.firstName
        : caregiverState.profileName.split(' ').first;
    final totalBadgeCount =
        inboxState.unreadCount > 0
            ? inboxState.unreadCount
            : (safetyState.caregiverAttentionCount > 0
                  ? safetyState.caregiverAttentionCount
                  : caregiverState.activeAlertCount);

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
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryContainer,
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
                          style: AppTypography.titleMd.copyWith(
                            color: AppColors.onSecondaryContainer,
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
                          'Hello, $firstName',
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
            Stack(
              clipBehavior: Clip.none,
              children: [
                InkWell(
                  onTap: () => context.go(RoutePaths.caregiverAlerts),
                  borderRadius: AppRadii.pillBorderRadius,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: const Icon(
                      AppIcons.notificationsOutlined,
                      color: AppColors.onSurface,
                      size: 22,
                    ),
                  ),
                ),
                if (totalBadgeCount > 0)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: const BoxDecoration(
                        color: AppColors.criticalAction,
                        borderRadius: AppRadii.pillBorderRadius,
                      ),
                      child: Center(
                        child: Text(
                          '$totalBadgeCount',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.onCriticalAction,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),

        // Your Loved Ones Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Your Loved Ones',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleLg.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => context.push(RoutePaths.caregiverAddLovedOne),
              icon: const Icon(
                AppIcons.personAdd,
                size: 18,
                color: AppColors.secondaryAction,
              ),
              label: Text(
                'Add',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.secondaryAction,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        for (final view in elderlyViews) ...[
          _LovedOneDashboardCard(
            person: view.summary,
            lastSensorUpdate: view.lastSensorUpdateLabel,
            monitoringAvailability: view.monitoringAvailabilityLabel,
            unresolvedCount: view.unresolvedAlertCount,
            onPrimaryAction: () {
              final person = view.summary;
              if (person.statusLevel == SafetyStatusLevel.attentionNeeded) {
                final topAlertId = view.alerts.isNotEmpty
                    ? view.alerts.first.id
                    : 'alert-1';
                ref.read(caregiverUiProvider.notifier).selectAlert(topAlertId);
                context.push(RoutePaths.caregiverIncidentDetails);
              } else {
                ref.read(caregiverUiProvider.notifier).selectLovedOne(person.id);
                context.push(RoutePaths.caregiverLovedOneDetails);
              }
            },
            onCall: () => _callLovedOne(context, view.summary),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        if (allAlerts.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Unread Inbox: ${inboxState.unreadCount} • Unresolved Alerts: ${allAlerts.where((a) => !a.resolved).length}',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go(RoutePaths.caregiverAlerts),
                  child: const Text('Open Inbox'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        Text(
          AppConstants.activityDisclaimer,
          style: AppTypography.bodySm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // WinterShield Caregiver Overview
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
                      'WinterShield Overview',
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
                'Weather (Mock): ${winterState.weather.outdoorTempCelsius.toStringAsFixed(0)}°C ${winterState.weather.fogLevel} • '
                'Check-in: ${winterState.latestCheckIn?.summaryLabel ?? 'Pending today'}',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${winterState.assessment.inactivitySummary} • Readiness: ${winterState.readinessPercentage}%',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  NwStatusBadge(
                    label: '${winterState.urgentAlerts.length} Urgent Winter',
                    tone: winterState.urgentAlerts.isNotEmpty
                        ? NwBadgeTone.critical
                        : NwBadgeTone.neutral,
                  ),
                  NwStatusBadge(
                    label:
                        '${winterState.informationalReminders.length} Info Reminders',
                    tone: NwBadgeTone.primary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.icon(
                onPressed: () =>
                    context.push(RoutePaths.caregiverWinterOverview),
                icon: const Icon(AppIcons.thermostat, size: 18),
                label: const Text('Open WinterShield Profile'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),

        // Recent Activity
        Text(
          'Recent Activity',
          style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.sm),
        NwCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              InkWell(
                onTap: () {
                  ref.read(caregiverUiProvider.notifier).selectAlert('alert-1');
                  context.push(RoutePaths.caregiverIncidentDetails);
                },
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.warning,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welfare prompt unanswered',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              'Eleanor Vance • 10:35 PM',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        AppIcons.chevronRight,
                        size: 20,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily check-in completed',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Arthur Miller • 8:15 AM',
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: AppColors.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Incident resolved',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Arthur Miller • Yesterday',
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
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
        const SizedBox(height: AppSpacing.xl),

        // Quick Actions
        Text(
          'Quick Actions',
          style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: NwCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                onTap: () => context.go(RoutePaths.caregiverAlerts),
                child: Row(
                  children: [
                    const Icon(
                      AppIcons.notificationsActive,
                      size: 22,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'View Alerts',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: NwCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                onTap: () => context.push(RoutePaths.caregiverAddLovedOne),
                child: Row(
                  children: [
                    const Icon(
                      AppIcons.personAdd,
                      size: 22,
                      color: AppColors.secondaryAction,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Add Loved One',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LovedOneDashboardCard extends StatelessWidget {
  const _LovedOneDashboardCard({
    required this.person,
    required this.lastSensorUpdate,
    required this.monitoringAvailability,
    required this.unresolvedCount,
    required this.onPrimaryAction,
    required this.onCall,
  });

  final LovedOneSummary person;
  final String lastSensorUpdate;
  final String monitoringAvailability;
  final int unresolvedCount;
  final VoidCallback onPrimaryAction;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final isAttention =
        person.statusLevel == SafetyStatusLevel.attentionNeeded;

    return NwCard(
      borderColor: isAttention
          ? AppColors.warning.withValues(alpha: 0.5)
          : AppColors.outlineVariant,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: isAttention
                          ? AppColors.warningContainer
                          : AppColors.primaryContainer,
                      child: Text(
                        person.initials,
                        style: AppTypography.titleMd.copyWith(
                          color: isAttention
                              ? AppColors.onWarningContainer
                              : AppColors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            person.name,
                            style: AppTypography.titleMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          Text(
                            person.relationship,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                NwStatusBadge(
                  label: person.statusLabel,
                  tone: isAttention ? NwBadgeTone.warning : NwBadgeTone.success,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Last check-in',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        person.lastCheckIn,
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monitoring',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        monitoringAvailability,
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  'Last sensor update: $lastSensorUpdate',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (unresolvedCount > 0)
                  Text(
                    '$unresolvedCount unresolved alert(s)',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.criticalAction,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onPrimaryAction,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonBorderRadius,
                    ),
                    textStyle: AppTypography.labelMd,
                  ),
                  child: Text(isAttention ? 'Review Alert' : 'View Details'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: onCall,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    backgroundColor: isAttention
                        ? AppColors.secondaryAction
                        : AppColors.surfaceContainer,
                    foregroundColor: isAttention
                        ? AppColors.onSecondaryAction
                        : AppColors.onSurface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonBorderRadius,
                    ),
                    textStyle: AppTypography.labelMd,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(AppIcons.call, size: 18),
                      SizedBox(width: 6),
                      Text('Call'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
