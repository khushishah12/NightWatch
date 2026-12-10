import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';

/// Elderly Home Dashboard foundation matching Stitch `elderly_home_dashboard/code.html`.
class ElderlyDashboardScreen extends ConsumerStatefulWidget {
  const ElderlyDashboardScreen({super.key});

  @override
  ConsumerState<ElderlyDashboardScreen> createState() =>
      _ElderlyDashboardScreenState();
}

class _ElderlyDashboardScreenState
    extends ConsumerState<ElderlyDashboardScreen> {
  bool _checkedInRecently = false;

  void _handleCheckInTap() {
    setState(() => _checkedInRecently = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Check-in preview confirmed. Full check-ins arrive in a later phase.'),
      ),
    );
  }

  void _handleSosPreviewTap() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Emergency SOS flow will be enabled in a later phase.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final settings = ref.watch(appSettingsProvider);
    final firstName = user?.firstName ?? 'Arthur';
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
                  onTap: () => context.go(RoutePaths.elderlySettings),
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
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: isPaused
              ? AppColors.warning.withValues(alpha: 0.6)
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
                  isPaused ? AppIcons.pauseCircle : AppIcons.checkCircle,
                  size: 44,
                  color: isPaused
                      ? AppColors.onWarningContainer
                      : AppColors.successAction,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                isPaused ? 'Monitoring is paused' : 'You\'re all set!',
                textAlign: TextAlign.center,
                style: AppTypography.displayLgMobile.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isPaused
                    ? 'You can resume NightWatch anytime in Settings.'
                    : 'Your NightWatch monitoring is ready.',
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
                        isPaused
                            ? 'Paused by user'
                            : 'Phase 1 foundation active',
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

        if (_checkedInRecently) ...[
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
          label: _checkedInRecently ? 'Checked In — I\'m Okay' : 'I\'m Okay',
          variant: NwButtonVariant.successAction,
          icon: AppIcons.thumbUp,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: _handleCheckInTap,
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: 'Emergency SOS',
          variant: NwButtonVariant.criticalAction,
          icon: AppIcons.emergency,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: _handleSosPreviewTap,
        ),
        const SizedBox(height: AppSpacing.lg),

        // Daily Overview Cards
        _OverviewTile(
          icon: AppIcons.taskAlt,
          iconBg: AppColors.secondaryContainer,
          iconFg: AppColors.onSecondaryContainer,
          title: 'Today\'s Check-in',
          subtitle: _checkedInRecently
              ? 'Just checked in now'
              : 'Ready when daily check-ins start',
        ),
        const SizedBox(height: AppSpacing.md),
        _OverviewTile(
          icon: AppIcons.sensors,
          iconBg: AppColors.primaryContainer,
          iconFg: AppColors.onPrimaryContainer,
          title: 'Monitoring Status',
          subtitle: isPaused ? 'Paused on this phone' : 'Ready on this phone',
        ),
        const SizedBox(height: AppSpacing.md),
        const _OverviewTile(
          icon: AppIcons.lovedOnesFilled,
          iconBg: AppColors.secondaryContainer,
          iconFg: AppColors.onSecondaryContainer,
          title: 'Connected Family',
          subtitle: 'Manage family connections in Family tab',
        ),
        const SizedBox(height: AppSpacing.md),
        const _OverviewTile(
          icon: AppIcons.bedtime,
          iconBg: AppColors.surfaceContainer,
          iconFg: AppColors.onSurfaceVariant,
          title: 'Next Scheduled Check-in',
          subtitle: 'Tonight at 8:00 PM',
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
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return NwCard(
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
        ],
      ),
    );
  }
}
