import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/validators.dart';
import 'package:nightwatch/data/demo_data.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/ui_models.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Add / Link Loved One screen matching Stitch `add_link_loved_one/code.html`.
class AddLovedOneScreen extends ConsumerStatefulWidget {
  const AddLovedOneScreen({super.key});

  @override
  ConsumerState<AddLovedOneScreen> createState() => _AddLovedOneScreenState();
}

class _AddLovedOneScreenState extends ConsumerState<AddLovedOneScreen> {
  final _codeController = TextEditingController(
    text: DemoData.demoConnectionCode,
  );
  final _phoneController = TextEditingController();
  ConnectionRequestStatus _stage = ConnectionRequestStatus.waiting;
  String? _inputError;

  @override
  void dispose() {
    _codeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _lastConnectionId;

  Future<void> _connectWithCode() async {
    final code = _codeController.text.trim();
    if (code.length < 4) {
      setState(() => _inputError = 'Please enter a valid connection code.');
      return;
    }
    final created = await ref
        .read(localConnectionProvider.notifier)
        .submitCodeRequest(code: code);
    if (!mounted) return;
    setState(() {
      _inputError = null;
      _stage = ConnectionRequestStatus.sent;
      _lastConnectionId = created.connectionId;
    });
    ref.read(caregiverUiProvider.notifier).addOutgoingRequest(
      targetLabel: 'Code $code',
      methodLabel: 'Local Connection Code',
    );
  }

  Future<void> _inviteByPhone() async {
    final validation = Validators.phoneNumber(_phoneController.text);
    if (validation != null) {
      setState(() => _inputError = validation);
      return;
    }
    final created = await ref
        .read(localConnectionProvider.notifier)
        .submitPhoneRequest(phoneNumber: _phoneController.text.trim());
    if (!mounted) return;
    setState(() {
      _inputError = null;
      _stage = ConnectionRequestStatus.waiting;
      _lastConnectionId = created.connectionId;
    });
    ref.read(caregiverUiProvider.notifier).addOutgoingRequest(
      targetLabel: _phoneController.text.trim(),
      methodLabel: 'Local Phone Request',
    );
  }

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, badgeTone) = switch (_stage) {
      ConnectionRequestStatus.sent => ('Request sent', NwBadgeTone.warning),
      ConnectionRequestStatus.waiting => (
        'Waiting for approval',
        NwBadgeTone.warning,
      ),
      ConnectionRequestStatus.approved => (
        'Connection approved',
        NwBadgeTone.success,
      ),
      ConnectionRequestStatus.declined => (
        'Connection declined',
        NwBadgeTone.critical,
      ),
    };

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
                    title: 'Add Loved One',
                    trailing: TextButton(
                      onPressed: () =>
                          context.push(RoutePaths.caregiverConnectionStatus),
                      child: Text(
                        'Status',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.secondaryAction,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Consent Explanation
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                            border: Border.all(
                              color: AppColors.secondary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                AppIcons.verifiedUser,
                                size: 22,
                                color: AppColors.onSecondaryContainer,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Monitoring access requires your loved one\'s consent. ${LocalConnectionState.localNotice}',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_inputError != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            _inputError!,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.criticalAction,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),

                        // Option 1: Connection Code
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    AppIcons.pin,
                                    size: 22,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    'Use a Connection Code',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Enter the 6-character code shown in your loved one\'s NightWatch Family tab.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _codeController,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      style: AppTypography.monoMd,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  FilledButton(
                                    onPressed: _connectWithCode,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.lg,
                                      ),
                                      shape: const RoundedRectangleBorder(
                                        borderRadius:
                                            AppRadii.buttonBorderRadius,
                                      ),
                                      textStyle: AppTypography.labelMd,
                                    ),
                                    child: const Text('Connect'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Option 2: Phone Invitation
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    AppIcons.sms,
                                    size: 22,
                                    color: AppColors.secondaryAction,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    'Send Phone Invitation',
                                    style: AppTypography.titleMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Send an invitation link directly to your loved one\'s phone number.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _phoneController,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(
                                        hintText: '(555) 390-1122',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  FilledButton(
                                    onPressed: _inviteByPhone,
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      backgroundColor:
                                          AppColors.secondaryAction,
                                      foregroundColor:
                                          AppColors.onSecondaryAction,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.lg,
                                      ),
                                      shape: const RoundedRectangleBorder(
                                        borderRadius:
                                            AppRadii.buttonBorderRadius,
                                      ),
                                      textStyle: AppTypography.labelMd,
                                    ),
                                    child: const Text('Invite'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Connection Stages Tracker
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
                                      'Connection Status',
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                  ),
                                  NwStatusBadge(
                                    label: badgeLabel,
                                    tone: badgeTone,
                                    showDot: false,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              const _StageStep(
                                icon: AppIcons.checkCircle,
                                iconColor: AppColors.successAction,
                                label: 'Request sent',
                                active: true,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              _StageStep(
                                icon: AppIcons.schedule,
                                iconColor: AppColors.warning,
                                label: 'Waiting for approval',
                                active:
                                    _stage == ConnectionRequestStatus.waiting ||
                                    _stage == ConnectionRequestStatus.sent,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              _StageStep(
                                icon:
                                    _stage == ConnectionRequestStatus.approved
                                    ? AppIcons.checkCircle
                                    : AppIcons.radioUnchecked,
                                iconColor:
                                    _stage == ConnectionRequestStatus.approved
                                    ? AppColors.successAction
                                    : AppColors.outline,
                                label: 'Connection approved',
                                active:
                                    _stage == ConnectionRequestStatus.approved,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              _StageStep(
                                icon:
                                    _stage == ConnectionRequestStatus.declined
                                    ? AppIcons.cancel
                                    : AppIcons.radioUnchecked,
                                iconColor:
                                    _stage == ConnectionRequestStatus.declined
                                    ? AppColors.criticalAction
                                    : AppColors.outline,
                                label: 'Connection declined',
                                active:
                                    _stage == ConnectionRequestStatus.declined,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              const Divider(),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () async {
                                        if (_lastConnectionId != null) {
                                          await ref
                                              .read(
                                                localConnectionProvider.notifier,
                                              )
                                              .approveRequest(
                                                _lastConnectionId!,
                                              );
                                        }
                                        if (!mounted) return;
                                        setState(
                                          () => _stage =
                                              ConnectionRequestStatus.approved,
                                        );
                                      },
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 40),
                                        backgroundColor:
                                            AppColors.successContainer,
                                        foregroundColor:
                                            AppColors.onSuccessContainer,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius:
                                              AppRadii.buttonBorderRadius,
                                        ),
                                        textStyle: AppTypography.labelSm,
                                      ),
                                      child: const Text('Simulate Approved'),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () async {
                                        if (_lastConnectionId != null) {
                                          await ref
                                              .read(
                                                localConnectionProvider.notifier,
                                              )
                                              .rejectRequest(
                                                _lastConnectionId!,
                                              );
                                        }
                                        if (!mounted) return;
                                        setState(
                                          () => _stage =
                                              ConnectionRequestStatus.declined,
                                        );
                                      },
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 40),
                                        backgroundColor:
                                            AppColors.criticalContainer,
                                        foregroundColor:
                                            AppColors.onCriticalContainer,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius:
                                              AppRadii.buttonBorderRadius,
                                        ),
                                        textStyle: AppTypography.labelSm,
                                      ),
                                      child: const Text('Simulate Declined'),
                                    ),
                                  ),
                                ],
                              ),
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

class _StageStep extends StatelessWidget {
  const _StageStep({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: iconColor),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTypography.bodySm.copyWith(
            color: active ? AppColors.onSurface : AppColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
