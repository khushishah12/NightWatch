import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/notification_model.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Incident Details screen matching Stitch `incident_details/code.html`.
class IncidentDetailsScreen extends ConsumerStatefulWidget {
  const IncidentDetailsScreen({super.key});

  @override
  ConsumerState<IncidentDetailsScreen> createState() =>
      _IncidentDetailsScreenState();
}

class _IncidentDetailsScreenState extends ConsumerState<IncidentDetailsScreen> {
  String? _feedback;

  Future<void> _confirmResolve(SafetyAlertItem alert) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Mark incident as resolved?',
      message:
          'Confirm that you have checked on ${alert.lovedOneName} and everything is okay.',
      confirmLabel: 'Yes, Mark Resolved',
    );
    if (!mounted || !confirmed) return;
    final isRealEvent = ref
        .read(safetyEngineProvider)
        .events
        .any((e) => e.eventId == alert.id);
    if (isRealEvent) {
      await ref.read(safetyEngineProvider.notifier).resolveEvent(alert.id);
    } else {
      ref.read(caregiverUiProvider.notifier).resolveAlert(alert.id);
    }
    if (!mounted) return;
    setState(() => _feedback = 'Incident marked as resolved.');
  }

  @override
  Widget build(BuildContext context) {
    final caregiverState = ref.watch(caregiverUiProvider);
    final allAlerts = ref.watch(allSafetyAlertsProvider);
    final alert = allAlerts.firstWhere(
      (a) => a.id == caregiverState.selectedAlertId,
      orElse: () => caregiverState.selectedAlert,
    );
    final initials = alert.lovedOneName
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    final badgeTone = switch (alert.category) {
      AlertCategory.urgent => NwBadgeTone.critical,
      AlertCategory.attention => NwBadgeTone.warning,
      AlertCategory.resolved => NwBadgeTone.success,
    };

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
                    title: 'Incident Details',
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Incident Summary Card
                        NwCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 24,
                                          backgroundColor:
                                              AppColors.warningContainer,
                                          child: Text(
                                            initials,
                                            style: AppTypography.titleMd
                                                .copyWith(
                                                  color: AppColors
                                                      .onWarningContainer,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.md),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                alert.title,
                                                style: AppTypography.titleMd
                                                    .copyWith(
                                                      color:
                                                          AppColors.onSurface,
                                                    ),
                                              ),
                                              Text(
                                                '${alert.lovedOneName} • ${alert.timestampLabel}',
                                                style: AppTypography.bodySm
                                                    .copyWith(
                                                      color: AppColors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  NwStatusBadge(
                                    label: alert.badgeLabel,
                                    tone: badgeTone,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'NightWatch noticed unusual activity compared to ${alert.lovedOneName.split(' ').first}\'s usual routine and notified connected family members.',
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.md,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Response Status',
                                            style: AppTypography.labelSm
                                                .copyWith(
                                                  color: AppColors
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                          Text(
                                            alert.resolved
                                                ? 'Confirmed okay'
                                                : 'No response received',
                                            style: AppTypography.bodySm
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Alert Delivery',
                                            style: AppTypography.labelSm
                                                .copyWith(
                                                  color: AppColors
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                          Text(
                                            'Delivered locally (demo)',
                                            style: AppTypography.bodySm
                                                .copyWith(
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
                              const SizedBox(height: AppSpacing.md),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer.withValues(
                                    alpha: 0.45,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.md,
                                  ),
                                ),
                                child: Text(
                                  'This is an automated activity warning, not a confirmed medical emergency.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Incident Timeline
                        NwCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Incident Timeline',
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Container(
                                decoration: const BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: AppColors.outlineVariant,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                padding: const EdgeInsets.only(
                                  left: AppSpacing.md,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (var i = 0;
                                        i < alert.timeline.length;
                                        i++) ...[
                                      if (i > 0)
                                        const SizedBox(height: AppSpacing.md),
                                      Text(
                                        alert.timeline[i].time,
                                        style: AppTypography.monoMd.copyWith(
                                          fontSize: 12,
                                          color: alert.timeline[i].isHighlight
                                              ? AppColors.secondaryAction
                                              : AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        alert.timeline[i].description,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurface,
                                          fontWeight:
                                              alert.timeline[i].isHighlight
                                              ? FontWeight.w500
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Resolution Actions
                        NwButton(
                          label: 'Call ${alert.lovedOneName}',
                          icon: AppIcons.call,
                          onPressed: () {
                            setState(
                              () => _feedback =
                                  'Dialing ${alert.lovedOneName}...',
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        NwButton(
                          label: 'Contact Another Family Member',
                          variant: NwButtonVariant.outlined,
                          icon: AppIcons.lovedOnesFilled,
                          minHeight: 48,
                          textStyle: AppTypography.labelMd.copyWith(
                            color: AppColors.primary,
                          ),
                          onPressed: () {
                            setState(
                              () => _feedback =
                                  'Notifying David Miller to check in...',
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: alert.acknowledged
                                    ? null
                                    : () async {
                                        final isRealEvent = ref
                                            .read(safetyEngineProvider)
                                            .events
                                            .any((e) => e.eventId == alert.id);
                                        if (isRealEvent) {
                                          await ref
                                              .read(
                                                safetyEngineProvider.notifier,
                                              )
                                              .acknowledgeEvent(alert.id);
                                        } else {
                                          ref
                                              .read(caregiverUiProvider.notifier)
                                              .acknowledgeAlert(alert.id);
                                        }
                                        if (!mounted) return;
                                        setState(
                                          () => _feedback =
                                              'Alert marked as acknowledged.',
                                        );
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
                                child: Text(
                                  alert.acknowledged
                                      ? 'Acknowledged'
                                      : 'Mark Acknowledged',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: FilledButton(
                                onPressed: alert.resolved
                                    ? null
                                    : () => _confirmResolve(alert),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  backgroundColor: AppColors.successAction,
                                  foregroundColor: AppColors.onSuccessAction,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: AppRadii.buttonBorderRadius,
                                  ),
                                  textStyle: AppTypography.labelMd,
                                ),
                                child: Text(
                                  alert.resolved ? 'Resolved' : 'Mark Resolved',
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_feedback != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          NwCard(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Center(
                              child: Text(
                                _feedback!,
                                textAlign: TextAlign.center,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),

                        Builder(
                          builder: (context) {
                            final matchingNotifications = ref
                                .watch(notificationRepositoryProvider)
                                .getNotifications()
                                .where((n) => n.relatedEventId == alert.id)
                                .toList();
                            final sampleModel = matchingNotifications.isNotEmpty
                                ? matchingNotifications.first
                                : NotificationModel.create(
                                    userId: 'caregiver_001',
                                    relatedEventId: alert.id,
                                    elderlyUserId: alert.lovedOneId,
                                    caregiverUserId: 'caregiver_001',
                                    eventType: SafetyEventType.unansweredWelfarePrompt,
                                    title: alert.title,
                                    body: alert.summary,
                                    severity: alert.category == AlertCategory.urgent
                                        ? SafetyEventSeverity.critical
                                        : SafetyEventSeverity.high,
                                  );
                            final structuredJson = const JsonEncoder.withIndent(
                              '  ',
                            ).convert(
                              ref
                                  .read(notificationPayloadParserProvider)
                                  .toStructuredPayload(sampleModel),
                            );
                            return NwCard(
                              borderRadius: AppRadii.xl,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Structured Notification Payload',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    structuredJson,
                                    style: AppTypography.monoMd.copyWith(
                                      fontSize: 11,
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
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
