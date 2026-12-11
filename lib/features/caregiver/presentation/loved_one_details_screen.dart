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
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';

/// Loved One Details screen matching Stitch `loved_one_details/code.html`.
class LovedOneDetailsScreen extends ConsumerStatefulWidget {
  const LovedOneDetailsScreen({super.key});

  @override
  ConsumerState<LovedOneDetailsScreen> createState() =>
      _LovedOneDetailsScreenState();
}

class _LovedOneDetailsScreenState extends ConsumerState<LovedOneDetailsScreen> {
  String? _actionMessage;

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(selectedConnectedElderlyProvider);
    final winter = ref.watch(winterShieldProvider);
    if (view == null) {
      return Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'No loved one connected yet',
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Ask your loved one for their NightWatch code or send a request in Add Loved One.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: () =>
                        context.push(RoutePaths.caregiverAddLovedOne),
                    child: const Text('Add Loved One'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final person = view.summary;
    final conn = view.connection;
    final firstName = person.name.split(' ').first;
    final isAttention =
        person.statusLevel == SafetyStatusLevel.attentionNeeded;
    final personAlerts = view.alerts.take(4).toList();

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
                        context.go(RoutePaths.caregiverDashboard);
                      }
                    },
                    trailing: Text(
                      'Updated 2 mins ago',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Identity Header
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: isAttention
                                  ? AppColors.warningContainer
                                  : AppColors.primaryContainer,
                              child: Text(
                                person.initials,
                                style: AppTypography.headlineMd.copyWith(
                                  color: isAttention
                                      ? AppColors.onWarningContainer
                                      : AppColors.onPrimaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    person.name,
                                    style: AppTypography.headlineMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Wrap(
                                    spacing: AppSpacing.sm,
                                    runSpacing: AppSpacing.xs,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        person.relationship,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                      NwStatusBadge(
                                        label: person.statusLabel,
                                        tone: isAttention
                                            ? NwBadgeTone.warning
                                            : NwBadgeTone.success,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Main Safety Status Grid
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      label: 'Monitoring',
                                      value: person.monitoringStatus,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: _MetricBlock(
                                      label: 'Last Check-in',
                                      value: person.lastCheckIn,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => context.push(
                                        RoutePaths.offlineStatus,
                                      ),
                                      child: _MetricBlock(
                                        label: 'Device Connectivity',
                                        value: person.deviceConnectivity,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: _MetricBlock(
                                      label: 'Next Check-in',
                                      value: person.nextCheckIn,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      label: 'Last Sensor Update',
                                      value: view.lastSensorUpdateLabel,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: _MetricBlock(
                                      label: 'Permitted Sharing',
                                      value: [
                                        if (conn.shareCheckIns) 'Check-ins',
                                        if (conn.shareActivitySummaries)
                                          'Activity',
                                        if (conn.shareIncidentAlerts) 'Alerts',
                                        if (conn.shareDeviceStatus) 'Device',
                                      ].join(', '),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Prominent Action Buttons
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _actionMessage =
                                        'Connecting call with ${person.name}...';
                                  });
                                },
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: AppRadii.buttonBorderRadius,
                                  ),
                                  textStyle: AppTypography.labelMd,
                                ),
                                icon: const Icon(AppIcons.call, size: 20),
                                label: Text('Call $firstName'),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _actionMessage =
                                        'Opening message to ${person.name}...';
                                  });
                                },
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  backgroundColor: AppColors.secondaryAction,
                                  foregroundColor: AppColors.onSecondaryAction,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: AppRadii.buttonBorderRadius,
                                  ),
                                  textStyle: AppTypography.labelMd,
                                ),
                                icon: const Icon(AppIcons.chat, size: 20),
                                label: const Text('Send Message'),
                              ),
                            ),
                          ],
                        ),
                        if (_actionMessage != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                            child: Text(
                              _actionMessage!,
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),

                        // Activity Overview
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            children: [
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpacing.sm,
                                  children: [
                                    Text(
                                      'Activity Overview',
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => context.push(
                                        RoutePaths.caregiverActivityHistory,
                                      ),
                                      child: Text(
                                        'Full History',
                                        style: AppTypography.labelMd.copyWith(
                                          color: AppColors.secondaryAction,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: _ActivityBox(
                                      label: 'Movement',
                                      value: person.movementLabel,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: _ActivityBox(
                                      label: 'Active',
                                      value: person.activeDuration,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: _ActivityBox(
                                      label: 'Rest',
                                      value: person.restDuration,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // WinterShield Profile Summary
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
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'WinterShield Profile',
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.winterNavy,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  NwStatusBadge(
                                    label: winter.assessment.riskLevel.label,
                                    tone: switch (winter.assessment.riskLevel) {
                                      WinterColdRiskLevel.low =>
                                        NwBadgeTone.success,
                                      WinterColdRiskLevel.moderate =>
                                        NwBadgeTone.warning,
                                      WinterColdRiskLevel.high =>
                                        NwBadgeTone.critical,
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Outdoor (Mock): ${winter.weather.outdoorTempCelsius.toStringAsFixed(1)}°C • '
                                'Indoor: ${winter.coldRecord.indoorTempCelsius != null ? '${winter.coldRecord.indoorTempCelsius!.toStringAsFixed(1)}°C (${winter.coldRecord.indoorTempSource.label})' : 'Not recorded'}',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Winter Check-in: ${winter.latestCheckIn?.summaryLabel ?? 'Pending'} • Readiness: ${winter.readinessPercentage}%',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              FilledButton.tonalIcon(
                                onPressed: () => context.push(
                                  RoutePaths.caregiverWinterOverview,
                                ),
                                icon: const Icon(AppIcons.winterAc, size: 18),
                                label: const Text('Detailed WinterShield View'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Recent Check-Ins (Consent-Filtered)
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Recent Check-Ins',
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (!conn.shareCheckIns)
                                Text(
                                  'Check-in history is hidden by ${person.name}\'s consent preferences.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                )
                              else if (view.recentCheckIns.isEmpty)
                                Text(
                                  'Latest check-in: ${person.lastCheckIn}',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                )
                              else
                                for (final ci in view.recentCheckIns.take(3))
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.xs,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            ci.responseNote ?? ci.status,
                                            style: AppTypography.bodySm.copyWith(
                                              color: AppColors.onSurface,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          DateTimeUtils.formatTime12Hour(
                                            ci.timestamp.toLocal(),
                                          ),
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Recent Incidents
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
                                      'Recent Incidents',
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          context.go(RoutePaths.caregiverAlerts),
                                      child: Text(
                                        'View All',
                                        style: AppTypography.labelMd.copyWith(
                                          color: AppColors.secondaryAction,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (var i = 0; i < personAlerts.length; i++) ...[
                                if (i > 0) const Divider(),
                                InkWell(
                                  onTap: () {
                                    ref
                                        .read(caregiverUiProvider.notifier)
                                        .selectAlert(personAlerts[i].id);
                                    context.push(
                                      RoutePaths.caregiverIncidentDetails,
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.sm,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                personAlerts[i].title,
                                                style: AppTypography.bodyMd
                                                    .copyWith(
                                                      color:
                                                          AppColors.onSurface,
                                                    ),
                                              ),
                                              Text(
                                                '${personAlerts[i].badgeLabel} • ${personAlerts[i].timestampLabel}',
                                                style: AppTypography.bodySm
                                                    .copyWith(
                                                      color: AppColors
                                                          .onSurfaceVariant,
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
                              ],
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

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSm.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
        ),
      ],
    );
  }
}

class _ActivityBox extends StatelessWidget {
  const _ActivityBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
          ),
        ],
      ),
    );
  }
}
