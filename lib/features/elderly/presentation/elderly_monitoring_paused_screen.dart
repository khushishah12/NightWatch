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

/// Monitoring paused screen matching Stitch `monitoring_paused/code.html`.
class ElderlyMonitoringPausedScreen extends ConsumerWidget {
  const ElderlyMonitoringPausedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final elderlyName = ref.watch(elderlyUiProvider).profileName;
    final isPaused = settings.monitoringPaused;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizing.maxPhoneContentWidth,
            ),
            child: Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  NwTopBar(
                    onBack: () => context.go(RoutePaths.elderlyDashboard),
                    trailing: NwStatusBadge(
                      label: isPaused ? 'Paused' : 'Active',
                      tone: isPaused
                          ? NwBadgeTone.warning
                          : NwBadgeTone.success,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          children: [
                            NwCard(
                              padding: AppSpacing.cardPaddingLarge,
                              borderRadius: AppRadii.xl,
                              borderColor: isPaused
                                  ? AppColors.warning.withValues(alpha: 0.5)
                                  : AppColors.success.withValues(alpha: 0.4),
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
                                          : AppIcons.checkCircle,
                                      size: 42,
                                      color: isPaused
                                          ? AppColors.onWarningContainer
                                          : AppColors.successAction,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    isPaused
                                        ? 'Monitoring is currently paused.'
                                        : 'Monitoring is active again!',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.headlineMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    isPaused
                                        ? 'NightWatch is not tracking activity or sending welfare prompts right now. Connected family members can see that monitoring is paused.'
                                        : 'Your NightWatch safety monitoring has resumed and your family can see you are active.',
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
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Reason',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isPaused
                                              ? 'Paused by $elderlyName'
                                              : 'Active by $elderlyName',
                                          style: AppTypography.bodyMd.copyWith(
                                            color: AppColors.onSurface,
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
                                          'Last Active',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Today, 1:15 PM',
                                          style: AppTypography.bodyMd.copyWith(
                                            color: AppColors.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            if (isPaused) ...[
                              NwButton(
                                label: 'Resume Monitoring',
                                variant: NwButtonVariant.successAction,
                                icon: AppIcons.playCircle,
                                minHeight: AppSizing.elderlyActionMinHeight,
                                borderRadius: AppRadii.lg,
                                textStyle: AppTypography.titleLg,
                                onPressed: () {
                                  ref
                                      .read(appSettingsProvider.notifier)
                                      .toggleMonitoringPaused();
                                },
                              ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                            NwButton(
                              label: 'Manage in Settings',
                              variant: NwButtonVariant.outlined,
                              minHeight: 48,
                              onPressed: () =>
                                  context.go(RoutePaths.elderlySettings),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
