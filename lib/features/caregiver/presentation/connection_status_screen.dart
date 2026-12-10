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
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Caregiver view of outgoing loved-one connection request statuses.
class ConnectionStatusScreen extends ConsumerWidget {
  const ConnectionStatusScreen({super.key});

  Future<void> _confirmCancel(
    BuildContext context,
    WidgetRef ref,
    PendingConnectionRequest req,
  ) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Withdraw request?',
      message:
          'Cancel the connection request to ${req.name}? You can always send a new request later.',
      confirmLabel: 'Withdraw Request',
      isDestructive: true,
    );
    if (!context.mounted || !confirmed) return;
    ref.read(caregiverUiProvider.notifier).removeOutgoingRequest(req.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(caregiverUiProvider).outgoingRequests;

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
                    child: requests.isEmpty
                        ? NwEmptyState(
                            title: 'No connection requests yet',
                            subtitle:
                                'Send a connection code or phone invitation to link a loved one.',
                            icon: AppIcons.personAdd,
                            actionLabel: 'Add Loved One',
                            onAction: () =>
                                context.push(RoutePaths.caregiverAddLovedOne),
                          )
                        : Column(
                            children: [
                              for (final req in requests) ...[
                                NwCard(
                                  borderRadius: AppRadii.xl,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 24,
                                            backgroundColor:
                                                AppColors.primaryContainer,
                                            child: Text(
                                              req.initials,
                                              style: AppTypography.titleMd
                                                  .copyWith(
                                                    color: AppColors
                                                        .onPrimaryContainer,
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
                                                  req.name,
                                                  style: AppTypography.titleMd
                                                      .copyWith(
                                                        color:
                                                            AppColors.onSurface,
                                                      ),
                                                ),
                                                Text(
                                                  req.relationship,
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
                                        req.sentLabel,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                      if (req.status ==
                                          ConnectionRequestStatus.waiting) ...[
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
                                                        'Reminder sent to ${req.name}.',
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
                                            const SizedBox(
                                              width: AppSpacing.sm,
                                            ),
                                            Expanded(
                                              child: TextButton(
                                                onPressed: () => _confirmCancel(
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

  Widget _buildStatusBadge(ConnectionRequestStatus status) {
    return switch (status) {
      ConnectionRequestStatus.approved => const NwStatusBadge(
        label: 'Approved',
        tone: NwBadgeTone.success,
      ),
      ConnectionRequestStatus.declined => const NwStatusBadge(
        label: 'Declined',
        tone: NwBadgeTone.critical,
      ),
      ConnectionRequestStatus.sent => const NwStatusBadge(
        label: 'Sent',
        tone: NwBadgeTone.primary,
      ),
      ConnectionRequestStatus.waiting => const NwStatusBadge(
        label: 'Pending',
        tone: NwBadgeTone.warning,
      ),
    };
  }
}
