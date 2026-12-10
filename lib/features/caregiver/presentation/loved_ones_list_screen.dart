import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Loved Ones directory tab for the Family bottom navigation bar.
class LovedOnesListScreen extends ConsumerWidget {
  const LovedOnesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.watch(connectedElderlyViewsProvider);
    final outgoingCount = ref
        .watch(localConnectionProvider)
        .outgoingRequests
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.xl,
        AppSpacing.pageMargin,
        AppSpacing.xl,
      ),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Loved Ones',
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  Text(
                    'Tap a loved one to view details and history',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Add loved one',
              onPressed: () => context.push(RoutePaths.caregiverAddLovedOne),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                minimumSize: const Size(44, 44),
              ),
              icon: const Icon(AppIcons.personAdd, size: 20),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        for (final view in views) ...[
          NwCard(
            borderRadius: AppRadii.xl,
            onTap: () {
              ref
                  .read(caregiverUiProvider.notifier)
                  .selectLovedOne(view.summary.id);
              context.push(RoutePaths.caregiverLovedOneDetails);
            },
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor:
                      view.summary.statusLevel ==
                          SafetyStatusLevel.attentionNeeded
                      ? AppColors.warningContainer
                      : AppColors.primaryContainer,
                  child: Text(
                    view.summary.initials,
                    style: AppTypography.titleLg.copyWith(
                      color:
                          view.summary.statusLevel ==
                              SafetyStatusLevel.attentionNeeded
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
                        view.summary.name,
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                      Text(
                        '${view.summary.relationship} • ${view.summary.lastCheckIn}',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      NwStatusBadge(
                        label: view.summary.statusLabel,
                        tone:
                            view.summary.statusLevel ==
                                SafetyStatusLevel.attentionNeeded
                            ? NwBadgeTone.warning
                            : NwBadgeTone.success,
                      ),
                    ],
                  ),
                ),
                const Icon(
                  AppIcons.chevronRight,
                  size: 22,
                  color: AppColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        NwCard(
          borderRadius: AppRadii.xl,
          onTap: () => context.push(RoutePaths.caregiverConnectionStatus),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.schedule,
                  color: AppColors.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Connection Request Status',
                      style: AppTypography.titleMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      '$outgoingCount local connection requests',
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
      ],
    );
  }
}
