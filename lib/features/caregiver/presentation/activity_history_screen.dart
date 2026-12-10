import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/data/demo_data.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

enum _HistoryRange {
  daily('Daily', 'Dec 9, 2026'),
  weekly('Weekly', 'Dec 3 – Dec 9'),
  monthly('Monthly', 'December 2026');

  const _HistoryRange(this.label, this.dateLabel);
  final String label;
  final String dateLabel;
}

/// Caregiver Activity History screen matching Stitch `activity_history/code.html`.
class ActivityHistoryScreen extends ConsumerStatefulWidget {
  const ActivityHistoryScreen({super.key});

  @override
  ConsumerState<ActivityHistoryScreen> createState() =>
      _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends ConsumerState<ActivityHistoryScreen> {
  _HistoryRange _range = _HistoryRange.daily;

  @override
  Widget build(BuildContext context) {
    final person = ref.watch(caregiverUiProvider).selectedLovedOne;
    final digest = ref.watch(caregiverActivityDigestProvider('elderly_001'));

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
                        context.go(RoutePaths.caregiverLovedOneDetails);
                      }
                    },
                    title: 'Activity History',
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Range & Date Filter
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainer,
                                borderRadius: BorderRadius.circular(
                                  AppRadii.defaultRadius,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final item in _HistoryRange.values)
                                    GestureDetector(
                                      onTap: () =>
                                          setState(() => _range = item),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: item == _range
                                              ? AppColors.surfaceCard
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            AppRadii.sm,
                                          ),
                                        ),
                                        child: Text(
                                          item.label,
                                          style: AppTypography.labelSm.copyWith(
                                            color: item == _range
                                                ? AppColors.onSurface
                                                : AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                _range.dateLabel,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Disclaimer & Data Provenance
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer.withValues(
                              alpha: 0.6,
                            ),
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                AppIcons.info,
                                size: 20,
                                color: AppColors.onPrimaryContainer,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  digest.hasAnyActivityData
                                      ? 'Showing ${digest.summaries.length} summarized smartphone activity windows (Routine: ${digest.evaluation.status.label}). Raw sensor streams remain private to the elderly device.'
                                      : 'Activity insights are estimates from smartphone-based signals and should not be interpreted as medical measurements. Currently displaying Stitch demo preview bars until live summaries sync.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Simple Visual Timeline Bars
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${_range.label} Movement Pattern',
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    person.name,
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.secondaryAction,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              SizedBox(
                                height: 112,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    for (final bar in DemoData.dailyBars)
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              Container(
                                                height: 84 * bar.fraction,
                                                decoration: BoxDecoration(
                                                  color: bar.isPrimaryTone
                                                      ? AppColors.primary
                                                            .withValues(
                                                              alpha: 0.55,
                                                            )
                                                      : AppColors.secondary,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        AppRadii.sm,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                bar.label,
                                                style: AppTypography.labelSm
                                                    .copyWith(
                                                      color: AppColors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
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

                        // Summary Cards
                        Row(
                          children: [
                            Expanded(
                              child: _StatCard(
                                label: 'Active',
                                value: person.activeDuration,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: _StatCard(
                                label: 'Resting',
                                value: person.restDuration,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            const Expanded(
                              child: _StatCard(
                                label: 'Uptime',
                                value: '99%',
                                valueColor: AppColors.successAction,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Check-in & Prompt History
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Check-in & Prompt History',
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              for (var i = 0;
                                  i < DemoData.checkInHistory.length;
                                  i++) ...[
                                if (i > 0) const Divider(),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.sm,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              DemoData.checkInHistory[i].title,
                                              style: AppTypography.bodyMd
                                                  .copyWith(
                                                    color: AppColors.onSurface,
                                                  ),
                                            ),
                                            Text(
                                              DemoData
                                                  .checkInHistory[i]
                                                  .timestamp,
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const NwStatusBadge(
                                        label: 'Responded: Okay',
                                        tone: NwBadgeTone.success,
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

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    this.valueColor = AppColors.onSurface,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      padding: const EdgeInsets.all(AppSpacing.md),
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
            style: AppTypography.titleMd.copyWith(color: valueColor),
          ),
        ],
      ),
    );
  }
}
