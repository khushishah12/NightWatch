import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/features/shared/widgets/nw_state_views.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/connection_models.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Caregiver view of outgoing loved-one connection request statuses backed by [localConnectionProvider].
class ConnectionStatusScreen extends ConsumerWidget {
  const ConnectionStatusScreen({super.key});

  Future<void> _confirmWithdraw(
    BuildContext context,
    WidgetRef ref,
    FamilyConnectionModel req,
  ) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Withdraw request?',
      message:
          'Cancel the connection request to ${req.elderlyName}? You can send a new request later.',
      confirmLabel: 'Withdraw Request',
      isDestructive: true,
    );
    if (!context.mounted || !confirmed) return;
    await ref
        .read(localConnectionProvider.notifier)
        .withdrawRequest(req.connectionId);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(localConnectionProvider).outgoingRequests;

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
                    title: 'Connection Requests',
                    trailing: IconButton(
                      tooltip: 'Add loved one',
                      onPressed: () =>
                          context.push(RoutePaths.caregiverAddLovedOne),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        minimumSize: const Size(44, 44),
                      ),
                      icon: const Icon(AppIcons.personAdd, size: 20),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Text(
                            LocalConnectionState.localNotice,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        if (requests.isEmpty)
                          NwEmptyState(
                            title: 'No connection requests yet',
                            subtitle:
                                'Enter a local connection code or phone number to request access.',
                            icon: AppIcons.personAdd,
                            actionLabel: 'Add Loved One',
                            onAction: () =>
                                context.push(RoutePaths.caregiverAddLovedOne),
                          )
                        else
                          for (final req in requests) ...[
                            NwCard(
                              borderRadius: AppRadii.xl,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 24,
                                        backgroundColor:
                                            AppColors.primaryContainer,
                                        child: Text(
                                          req.elderlyInitials,
                                          style: AppTypography.titleMd.copyWith(
                                            color: AppColors.onPrimaryContainer,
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
                                              req.elderlyName,
                                              style: AppTypography.titleMd
                                                  .copyWith(
                                                    color: AppColors.onSurface,
                                                  ),
                                            ),
                                            Text(
                                              req.elderlyRelationship,
                                              style: AppTypography.bodySm
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _buildStatusBadge(req.status),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    req.connectionCode != null
                                        ? 'Requested with local code ${req.connectionCode}'
                                        : 'Local request (${req.elderlyPhone})',
                                    style: AppTypography.bodySm.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                  if (req.status ==
                                      ConnectionLinkStatus.approved) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    FilledButton.tonal(
                                      onPressed: () {
                                        ref
                                            .read(caregiverUiProvider.notifier)
                                            .selectLovedOne(req.elderlyUserId);
                                        context.push(
                                          RoutePaths.caregiverLovedOneDetails,
                                        );
                                      },
                                      child: const Text('View Loved One Profile'),
                                    ),
                                  ],
                                  if (req.status ==
                                      ConnectionLinkStatus.pending) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Local approval reminder noted for ${req.elderlyName}.',
                                                  ),
                                                ),
                                              );
                                            },
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 42),
                                            ),
                                            child: const Text('Resend'),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: TextButton(
                                            onPressed: () => _confirmWithdraw(
                                              context,
                                              ref,
                                              req,
                                            ),
                                            style: TextButton.styleFrom(
                                              minimumSize: const Size(0, 42),
                                              foregroundColor:
                                                  AppColors.criticalAction,
                                            ),
                                            child: const Text('Withdraw'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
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

  Widget _buildStatusBadge(ConnectionLinkStatus status) {
    return switch (status) {
      ConnectionLinkStatus.approved => const NwStatusBadge(
        label: 'Approved',
        tone: NwBadgeTone.success,
      ),
      ConnectionLinkStatus.rejected => const NwStatusBadge(
        label: 'Declined',
        tone: NwBadgeTone.critical,
      ),
      ConnectionLinkStatus.revoked => const NwStatusBadge(
        label: 'Revoked',
        tone: NwBadgeTone.critical,
      ),
      ConnectionLinkStatus.pending => const NwStatusBadge(
        label: 'Pending',
        tone: NwBadgeTone.warning,
      ),
    };
  }
}
