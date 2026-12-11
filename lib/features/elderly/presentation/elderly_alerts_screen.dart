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
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';

/// Calm read-only alerts & reminders feed for Elderly users opened from the
/// dashboard bell icon — explicitly NEVER auto-starts Voice Assistant (Req 8).
class ElderlyAlertsScreen extends ConsumerWidget {
  const ElderlyAlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final safetyState = ref.watch(safetyEngineProvider);
    final reminderState = ref.watch(reminderProvider);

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
                    title: 'Alerts & Alarms',
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: AppSpacing.pagePadding,
                    children: [
                      NwCard(
                        borderRadius: AppRadii.xl,
                        backgroundColor: AppColors.winterFrostStart,
                        borderColor: AppColors.winterFrostBorder,
                        child: Row(
                          children: [
                            const Icon(
                              AppIcons.mic,
                              color: AppColors.primary,
                              size: 24,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Voice Assistant is available anytime from the bottom-right microphone button.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Scheduled Medicine & Daily Alarms',
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (reminderState.reminders.isEmpty)
                        NwCard(
                          child: Text(
                            'No medicine alarms scheduled yet. Add one during onboarding or ask the Voice Assistant.',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        for (final r in reminderState.reminders) ...[
                          NwCard(
                            onTap: () {
                              ref
                                  .read(reminderProvider.notifier)
                                  .triggerAlarmPreview(r);
                              context.push(RoutePaths.elderlyReminderAlarm);
                            },
                            child: Row(
                              children: [
                                const Icon(
                                  AppIcons.alarm,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: AppTypography.titleMd.copyWith(
                                          color: AppColors.onSurface,
                                        ),
                                      ),
                                      Text(
                                        '${r.formattedTime} • ${r.scheduleDaysLabel}',
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const NwStatusBadge(
                                  label: 'Ring',
                                  tone: NwBadgeTone.primary,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Recent Safety Events',
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (safetyState.events.isEmpty)
                        NwCard(
                          child: Text(
                            'No recent unusual activity events recorded.',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        for (final ev in safetyState.events.take(10)) ...[
                          NwCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ev.eventType.displayLabel,
                                        style: AppTypography.titleMd.copyWith(
                                          color: AppColors.onSurface,
                                        ),
                                      ),
                                    ),
                                    NwStatusBadge(
                                      label: ev.resolved ? 'Resolved' : 'Logged',
                                      tone: ev.resolved
                                          ? NwBadgeTone.success
                                          : NwBadgeTone.warning,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ev.description,
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  DateTimeUtils.formatTime12Hour(
                                    ev.timestamp.toLocal(),
                                  ),
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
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
