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
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/features/shared/widgets/nw_state_views.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';

/// Elderly Family Connections screen matching Stitch `family_connections/code.html`
/// connected to local consent-governed [localConnectionProvider].
class FamilyConnectionsScreen extends ConsumerStatefulWidget {
  const FamilyConnectionsScreen({super.key});

  @override
  ConsumerState<FamilyConnectionsScreen> createState() =>
      _FamilyConnectionsScreenState();
}

class _FamilyConnectionsScreenState
    extends ConsumerState<FamilyConnectionsScreen> {
  bool _showCodeBox = false;
  String? _statusFeedback;

  Future<void> _confirmRevoke(String connectionId, String name) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Revoke consent for $name?',
      message:
          '$name will immediately lose access to your check-in status, activity summaries, and local safety alerts.',
      confirmLabel: 'Yes, Revoke Consent',
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    await ref.read(localConnectionProvider.notifier).revokeConsent(connectionId);
    if (!mounted) return;
    setState(() {
      _statusFeedback = 'Consent revoked for $name.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final connState = ref.watch(localConnectionProvider);
    final pending = connState.incomingRequests;
    final connections = connState.connectedCaregivers;
    final activeCode = connState.activeCode?.code ?? DemoData.demoConnectionCode;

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
                    'Your Family',
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                  Text(
                    'People you\'ve approved to stay informed',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.icon(
              onPressed: () => setState(() => _showCodeBox = !_showCodeBox),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.buttonBorderRadius,
                ),
                textStyle: AppTypography.labelMd,
              ),
              icon: const Icon(AppIcons.personAdd, size: 20),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Row(
            children: [
              const Icon(
                AppIcons.info,
                size: 16,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  LocalConnectionState.localNotice,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_statusFeedback != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Text(
              _statusFeedback!,
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onPrimaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),

        if (_showCodeBox) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.xl),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              children: [
                Text(
                  'Share this local connection code with a family member:',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  activeCode,
                  style: AppTypography.monoMd.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () async {
                    final generated = await ref
                        .read(localConnectionProvider.notifier)
                        .generateNewConnectionCode();
                    if (!mounted) return;
                    setState(() {
                      _statusFeedback =
                          'Generated new local connection code: ${generated.code}';
                    });
                  },
                  icon: const Icon(AppIcons.refresh, size: 18),
                  label: const Text('Generate New Code'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],

        // Pending Approval Cards
        for (final req in pending) ...[
          NwCard(
            borderRadius: AppRadii.xl,
            borderColor: AppColors.warning.withValues(alpha: 0.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.warningContainer,
                      child: Text(
                        req.caregiverInitials,
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onWarningContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            req.caregiverName,
                            style: AppTypography.titleMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          Text(
                            '${req.caregiverRelationship} • Pending approval',
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          context.push(RoutePaths.elderlyConnectionApproval),
                      child: Text(
                        'Review',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.secondaryAction,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '${req.caregiverName.split(' ').first} wants to connect with you on NightWatch. They will only see status and alerts you approve.',
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          await ref
                              .read(localConnectionProvider.notifier)
                              .approveRequest(req.connectionId);
                          if (!mounted) return;
                          setState(() {
                            _statusFeedback =
                                '${req.caregiverName} approved locally.';
                          });
                        },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: AppColors.successAction,
                          foregroundColor: AppColors.onSuccessAction,
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadii.buttonBorderRadius,
                          ),
                          textStyle: AppTypography.labelMd,
                        ),
                        child: const Text('Approve'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          await ref
                              .read(localConnectionProvider.notifier)
                              .rejectRequest(req.connectionId);
                          if (!mounted) return;
                          setState(() {
                            _statusFeedback =
                                'Declined request from ${req.caregiverName}.';
                          });
                        },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: AppColors.surfaceContainer,
                          foregroundColor: AppColors.onSurface,
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadii.buttonBorderRadius,
                          ),
                          textStyle: AppTypography.labelMd,
                        ),
                        child: const Text('Decline'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],

        Text(
          'Connected Family',
          style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.md),

        if (connections.isEmpty)
          NwEmptyState(
            title: 'No connected family yet',
            subtitle:
                'Tap Add above to generate a local connection code for a trusted family member.',
            icon: AppIcons.familyRestroom,
            actionLabel: 'Show Connection Code',
            onAction: () => setState(() => _showCodeBox = true),
          )
        else
          for (final member in connections) ...[
            NwCard(
              borderRadius: AppRadii.xl,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: member.isPrimary
                        ? AppColors.secondaryContainer
                        : AppColors.primaryContainer,
                    child: Text(
                      member.caregiverInitials,
                      style: AppTypography.titleLg.copyWith(
                        color: member.isPrimary
                            ? AppColors.onSecondaryContainer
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
                          member.caregiverName,
                          style: AppTypography.titleMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        Text(
                          member.caregiverRelationship,
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        NwStatusBadge(
                          label: member.isPrimary
                              ? 'Primary • Consent Active'
                              : 'Consent Active',
                          tone: NwBadgeTone.success,
                          showDot: false,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _confirmRevoke(
                      member.connectionId,
                      member.caregiverName,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.criticalAction,
                    ),
                    child: Text(
                      'Revoke',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.criticalAction,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }
}
