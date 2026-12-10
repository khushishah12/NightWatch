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
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Connection request approval screen matching Stitch `connection_request_approval/code.html`.
class ConnectionRequestApprovalScreen extends ConsumerStatefulWidget {
  const ConnectionRequestApprovalScreen({super.key});

  @override
  ConsumerState<ConnectionRequestApprovalScreen> createState() =>
      _ConnectionRequestApprovalScreenState();
}

class _ConnectionRequestApprovalScreenState
    extends ConsumerState<ConnectionRequestApprovalScreen> {
  bool? _decisionApproved;
  String _requestName = 'Emma Miller';

  void _approve(String id, String name) {
    _requestName = name;
    ref.read(elderlyUiProvider.notifier).approveConnectionRequest(id);
    setState(() => _decisionApproved = true);
  }

  Future<void> _decline(String id, String name) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Decline request from $name?',
      message: '$name will not be added to your family connections.',
      confirmLabel: 'Yes, Decline Request',
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    _requestName = name;
    ref.read(elderlyUiProvider.notifier).declineConnectionRequest(id);
    setState(() => _decisionApproved = false);
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(elderlyUiProvider).pendingRequests;
    final request = pending.isNotEmpty ? pending.first : null;
    final name = request?.name ?? _requestName;
    final initials = request?.initials ?? 'EM';
    final relationship = request?.relationship ?? 'Granddaughter';
    final firstName = name.split(' ').first;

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
                    onBack: () => context.go(RoutePaths.elderlyFamily),
                    title: 'Connection Request',
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: _decisionApproved != null
                        ? _buildDoneView()
                        : _buildPromptView(
                            requestId: request?.id ?? 'req-emma',
                            name: name,
                            initials: initials,
                            relationship: relationship,
                            firstName: firstName,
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

  Widget _buildPromptView({
    required String requestId,
    required String name,
    required String initials,
    required String relationship,
    required String firstName,
  }) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: AppColors.primaryContainer,
                child: Text(
                  initials,
                  style: AppTypography.headlineMd.copyWith(
                    color: AppColors.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '$name wants to connect with you on NightWatch.',
                textAlign: TextAlign.center,
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Relationship: $relationship',
                style: AppTypography.bodyMd.copyWith(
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
                'What $firstName will be able to see:',
                style: AppTypography.titleMd.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const _VisibilityRow(
                icon: AppIcons.checkCircle,
                iconColor: AppColors.successAction,
                text:
                    'Your daily check-in status and whether monitoring is active',
              ),
              const SizedBox(height: AppSpacing.sm),
              const _VisibilityRow(
                icon: AppIcons.checkCircle,
                iconColor: AppColors.successAction,
                text: 'Welfare alerts if a safety check-in goes unanswered',
              ),
              const SizedBox(height: AppSpacing.sm),
              const _VisibilityRow(
                icon: AppIcons.shield,
                iconColor: AppColors.secondaryAction,
                text: 'NightWatch never shares camera or microphone recordings',
                mutedText: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        NwButton(
          label: 'Approve',
          variant: NwButtonVariant.successAction,
          icon: AppIcons.checkCircle,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () => _approve(requestId, name),
        ),
        const SizedBox(height: AppSpacing.sm),
        NwButton(
          label: 'Decline',
          variant: NwButtonVariant.outlined,
          icon: AppIcons.close,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleMd.copyWith(
            color: AppColors.criticalAction,
          ),
          onPressed: () => _decline(requestId, name),
        ),
      ],
    );
  }

  Widget _buildDoneView() {
    final approved = _decisionApproved == true;
    return Column(
      children: [
        const SizedBox(height: AppSpacing.xl),
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              Icon(
                approved ? AppIcons.verified : AppIcons.cancel,
                size: 48,
                color: approved
                    ? AppColors.successAction
                    : AppColors.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                approved ? 'Connection Approved' : 'Request Declined',
                textAlign: TextAlign.center,
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                approved
                    ? '$_requestName is now connected to your family circle.'
                    : '$_requestName was not added to your family connections.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        NwButton(
          label: 'Back to Family Connections',
          onPressed: () => context.go(RoutePaths.elderlyFamily),
        ),
      ],
    );
  }
}

class _VisibilityRow extends StatelessWidget {
  const _VisibilityRow({
    required this.icon,
    required this.iconColor,
    required this.text,
    this.mutedText = false,
  });

  final IconData icon;
  final Color iconColor;
  final String text;
  final bool mutedText;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: iconColor),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: AppTypography.bodyMd.copyWith(
              color: mutedText
                  ? AppColors.onSurfaceVariant
                  : AppColors.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
