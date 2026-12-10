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
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Elderly Monitoring Status view explaining smartphone-based safety readiness
/// and linking to Pause Monitoring or Permissions.
class ElderlyMonitoringStatusScreen extends ConsumerWidget {
  const ElderlyMonitoringStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final permState = ref.watch(permissionsUiProvider);
    final isPaused = settings.monitoringPaused;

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
                      label: isPaused ? 'Paused' : 'Active',
                      tone: isPaused
                          ? NwBadgeTone.warning
                          : NwBadgeTone.success,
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
                                    : 'Monitoring is active on this phone',
                                textAlign: TextAlign.center,
                                style: AppTypography.headlineMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                isPaused
                                    ? 'Your family can see that monitoring is paused until you resume.'
                                    : 'NightWatch uses smartphone motion cues and daily check-ins to help your family stay reassured.',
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
                                label: 'Motion & Activity Awareness',
                                status: permState.activityEnabled
                                    ? 'Ready'
                                    : 'Skipped',
                                ok: permState.activityEnabled,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Safety Check-in Notifications',
                                status: permState.notificationsEnabled
                                    ? 'Enabled'
                                    : 'Skipped',
                                ok: permState.notificationsEnabled,
                              ),
                              const Divider(height: 24),
                              _ReadinessRow(
                                label: 'Background Availability',
                                status: permState.backgroundEnabled
                                    ? 'Recommended'
                                    : 'Limited',
                                ok: permState.backgroundEnabled,
                              ),
                              const Divider(height: 24),
                              const _ReadinessRow(
                                label: 'Network Connection',
                                status: 'Online • Wi-Fi',
                                ok: true,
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
                          label: 'Review Privacy & Permissions',
                          variant: NwButtonVariant.outlined,
                          onPressed: () => context.push(RoutePaths.permissions),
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        NwStatusBadge(
          label: status,
          tone: ok ? NwBadgeTone.success : NwBadgeTone.warning,
        ),
      ],
    );
  }
}
