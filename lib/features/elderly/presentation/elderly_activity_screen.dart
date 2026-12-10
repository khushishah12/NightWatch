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
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Elderly Activity & Routine overview screen matching Stitch `activity_and_routine/code.html`.
class ElderlyActivityScreen extends ConsumerWidget {
  const ElderlyActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final elderlyState = ref.watch(elderlyUiProvider);
    final isPaused = settings.monitoringPaused;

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
                    'Your Daily Routine',
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            GestureDetector(
              onTap: () => context.push(
                isPaused
                    ? RoutePaths.elderlyMonitoringPaused
                    : RoutePaths.elderlyMonitoringStatus,
              ),
              child: NwStatusBadge(
                label: isPaused ? 'Monitoring Paused' : 'Monitoring On',
                tone: isPaused ? NwBadgeTone.warning : NwBadgeTone.success,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Explanation Banner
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
                  'These patterns help NightWatch understand your usual routine. They are general smartphone activity cues, not medical measurements.',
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Today\'s Activity',
                    style: AppTypography.titleLg.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  Text(
                    'Steady Pace',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.secondaryAction,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const _RoutineProgressRow(
                period: 'Morning (7 AM – 12 PM)',
                status: 'Active',
                statusColor: AppColors.successAction,
                fraction: 0.80,
                barColor: AppColors.secondary,
              ),
              const SizedBox(height: AppSpacing.md),
              const _RoutineProgressRow(
                period: 'Afternoon (12 PM – 5 PM)',
                status: 'Light & Rest',
                statusColor: AppColors.onSurfaceVariant,
                fraction: 0.40,
                barColor: AppColors.secondary,
              ),
              const SizedBox(height: AppSpacing.md),
              const _RoutineProgressRow(
                period: 'Evening (5 PM – Now)',
                status: 'Resting',
                statusColor: AppColors.onSurfaceVariant,
                fraction: 0.25,
                barColor: AppColors.primary,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Active & Rest Summary Cards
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
                      'Active Periods',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Morning & Noon',
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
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
                      'Rest Periods',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Afternoon Nap',
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Check-in History
        NwCard(
          borderRadius: AppRadii.xl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Check-in History',
                    style: AppTypography.titleLg.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push(RoutePaths.elderlyDailyCheckIn),
                    child: Text(
                      'Check in now',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.secondaryAction,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                period,
                style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
              ),
            ),
            Text(
              status,
              style: AppTypography.labelMd.copyWith(color: statusColor),
            ),
          ],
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
