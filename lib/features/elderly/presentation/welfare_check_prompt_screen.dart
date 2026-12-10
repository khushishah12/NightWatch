import 'dart:async';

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
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Welfare check prompt screen matching Stitch `welfare_check_prompt/code.html`.
class WelfareCheckPromptScreen extends ConsumerStatefulWidget {
  const WelfareCheckPromptScreen({super.key});

  @override
  ConsumerState<WelfareCheckPromptScreen> createState() =>
      _WelfareCheckPromptScreenState();
}

class _WelfareCheckPromptScreenState
    extends ConsumerState<WelfareCheckPromptScreen> {
  static const int _initialSeconds = 165; // 02:45 matching Stitch prototype
  int _remainingSeconds = _initialSeconds;
  Timer? _timer;
  bool _confirmedOkay = false;
  bool _callingFamily = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formattedTimer {
    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _confirmOkay() {
    _timer?.cancel();
    ref.read(elderlyUiProvider.notifier).recordCheckIn(responseLabel: 'I\'m Okay');
    setState(() => _confirmedOkay = true);
  }

  @override
  Widget build(BuildContext context) {
    final elderlyState = ref.watch(elderlyUiProvider);
    final firstName = elderlyState.profileName.split(' ').first;
    final primaryContact = elderlyState.emergencyContacts.isNotEmpty
        ? '${elderlyState.emergencyContacts.first.name} (${elderlyState.emergencyContacts.first.relationship})'
        : 'Sarah Miller (Daughter)';
    final primaryShort = elderlyState.emergencyContacts.isNotEmpty
        ? elderlyState.emergencyContacts.first.name
        : 'Sarah Miller';

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizing.maxPhoneContentWidth,
            ),
            child: Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  NwTopBar(
                    onBack: () => context.go(RoutePaths.elderlyDashboard),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.warningContainer,
                        borderRadius: AppRadii.pillBorderRadius,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            AppIcons.timer,
                            size: 18,
                            color: AppColors.onWarningContainer,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formattedTimer,
                            style: AppTypography.monoMd.copyWith(
                              color: AppColors.onWarningContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: _confirmedOkay
                            ? _buildConfirmedView(firstName)
                            : _buildPromptView(),
                      ),
                    ),
                  ),
                  if (!_confirmedOkay)
                    Text(
                      _callingFamily
                          ? 'Calling $primaryContact on your phone...'
                          : 'If you don\'t respond before the timer ends, NightWatch will gently notify $primaryShort.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromptView() {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: AppColors.warning.withValues(alpha: 0.4),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.warningContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.wavingHand,
                  size: 42,
                  color: AppColors.onWarningContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Just checking in!',
                textAlign: TextAlign.center,
                style: AppTypography.displayLgMobile.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'We noticed something different from your usual activity. Are you okay?',
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(color: AppColors.onSurface),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        NwButton(
          label: 'Yes, I\'m Okay.',
          variant: NwButtonVariant.successAction,
          icon: AppIcons.checkCircle,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: _confirmOkay,
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: 'I Need Help.',
          variant: NwButtonVariant.criticalAction,
          icon: AppIcons.supportAgent,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () => context.push(RoutePaths.elderlySos),
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: 'Call My Family.',
          variant: NwButtonVariant.outlined,
          icon: AppIcons.call,
          minHeight: 60,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg.copyWith(color: AppColors.primary),
          onPressed: () => setState(() => _callingFamily = true),
        ),
      ],
    );
  }

  Widget _buildConfirmedView(String firstName) {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          borderColor: AppColors.success.withValues(alpha: 0.4),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.successContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.verified,
                  size: 44,
                  color: AppColors.onSuccessContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Thank you, $firstName!',
                textAlign: TextAlign.center,
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'We\'ve recorded that you\'re okay. No family alert was sent.',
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
          label: 'Return to Home',
          minHeight: 60,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () => context.go(RoutePaths.elderlyDashboard),
        ),
      ],
    );
  }
}
