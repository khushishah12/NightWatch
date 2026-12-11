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
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';

/// Elderly-friendly 5-question Winter Wellness Check-in with large accessible
/// toggles and automatic caregiver alert routing when assistance or cold is flagged.
class WinterWellnessCheckInScreen extends ConsumerStatefulWidget {
  const WinterWellnessCheckInScreen({super.key});

  @override
  ConsumerState<WinterWellnessCheckInScreen> createState() =>
      _WinterWellnessCheckInScreenState();
}

class _WinterWellnessCheckInScreenState
    extends ConsumerState<WinterWellnessCheckInScreen> {
  bool _feelingWarmEnough = true;
  bool _hadWarmDrink = true;
  bool _eatenProperlyToday = true;
  bool _feelingOkay = true;
  bool _needsAssistance = false;
  bool _submitting = false;
  WinterWellnessCheckInModel? _submitted;

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final result = await ref
          .read(winterShieldProvider.notifier)
          .submitWinterCheckIn(
            feelingWarmEnough: _feelingWarmEnough,
            hadWarmDrink: _hadWarmDrink,
            eatenProperlyToday: _eatenProperlyToday,
            feelingOkay: _feelingOkay,
            needsAssistance: _needsAssistance,
          );
      if (!mounted) return;
      setState(() => _submitted = result);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(l10nProvider);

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
                    AppSpacing.lg,
                    AppSpacing.pageMargin,
                    AppSpacing.sm,
                  ),
                  child: NwTopBar(
                    onBack: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(RoutePaths.elderlyWinterShield);
                      }
                    },
                    title: l10n.winterCheckInAction,
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: AppSpacing.pagePadding,
                    children: _submitted == null
                        ? [
                            Container(
                              padding: AppSpacing.cardPaddingLarge,
                              decoration: BoxDecoration(
                                gradient: AppColors.winterFrostGradient,
                                borderRadius: BorderRadius.circular(AppRadii.xl),
                                border: Border.all(
                                  color: AppColors.winterFrostBorder,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Quick Winter Wellness Check',
                                    style: AppTypography.headlineMd.copyWith(
                                      color: AppColors.winterNavy,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Tap Yes or No below so your family knows you are warm, nourished, and safe.',
                                    style: AppTypography.bodyLg.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _QuestionCard(
                              icon: AppIcons.winterCheckroom,
                              question: l10n.winterWarmQuestion,
                              value: _feelingWarmEnough,
                              yesLabel: 'Yes, warm',
                              noLabel: 'No, feeling cold',
                              onChanged: (v) =>
                                  setState(() => _feelingWarmEnough = v),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _QuestionCard(
                              icon: AppIcons.warmDrink,
                              question: l10n.winterDrinkQuestion,
                              value: _hadWarmDrink,
                              yesLabel: 'Yes, had warm drink',
                              noLabel: 'Not yet',
                              onChanged: (v) => setState(() => _hadWarmDrink = v),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _QuestionCard(
                              icon: AppIcons.meal,
                              question: l10n.winterFoodQuestion,
                              value: _eatenProperlyToday,
                              yesLabel: 'Yes, eaten',
                              noLabel: 'Not yet',
                              onChanged: (v) =>
                                  setState(() => _eatenProperlyToday = v),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _QuestionCard(
                              icon: AppIcons.thumbUp,
                              question: l10n.winterOkayQuestion,
                              value: _feelingOkay,
                              yesLabel: 'Yes, I\'m okay',
                              noLabel: 'Not feeling well',
                              onChanged: (v) => setState(() => _feelingOkay = v),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _QuestionCard(
                              icon: AppIcons.supportAgent,
                              question: l10n.winterAssistanceQuestion,
                              value: _needsAssistance,
                              yesLabel: 'Yes, need help',
                              noLabel: 'No, I\'m fine',
                              positiveIsAlert: true,
                              onChanged: (v) =>
                                  setState(() => _needsAssistance = v),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            NwButton(
                              label: _submitting
                                  ? 'Submitting...'
                                  : 'Submit Winter Check-in',
                              variant: _needsAssistance || !_feelingOkay
                                  ? NwButtonVariant.criticalAction
                                  : NwButtonVariant.successAction,
                              icon: AppIcons.checkCircle,
                              minHeight: AppSizing.elderlyActionMinHeight,
                              onPressed: _submitting ? null : _submit,
                            ),
                          ]
                        : [
                            NwCard(
                              padding: AppSpacing.cardPaddingLarge,
                              borderRadius: AppRadii.xl,
                              borderColor: _submitted!.isConcerning
                                  ? AppColors.warning
                                  : AppColors.success,
                              child: Column(
                                children: [
                                  Icon(
                                    _submitted!.isConcerning
                                        ? AppIcons.notificationImportant
                                        : AppIcons.verified,
                                    size: 56,
                                    color: _submitted!.isConcerning
                                        ? AppColors.onWarningContainer
                                        : AppColors.successAction,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    _submitted!.isConcerning
                                        ? 'Your family has been notified'
                                        : 'Winter check-in saved!',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.headlineMd.copyWith(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    _submitted!.isConcerning
                                        ? 'A WinterShield notification was queued locally for your caregiver (${_submitted!.summaryLabel}).'
                                        : 'Thank you! Your caregiver can see you are warm, nourished, and feeling okay.',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.bodyLg.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  if (_submitted!.isConcerning) ...[
                                    NwButton(
                                      label: 'Open Emergency SOS (112 / 108)',
                                      variant: NwButtonVariant.criticalAction,
                                      icon: AppIcons.emergency,
                                      minHeight: AppSizing.elderlyActionMinHeight,
                                      onPressed: () =>
                                          context.push(RoutePaths.elderlySos),
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                  ],
                                  NwButton(
                                    label: 'Back to WinterShield',
                                    variant: NwButtonVariant.primary,
                                    onPressed: () => context.go(
                                      RoutePaths.elderlyWinterShield,
                                    ),
                                  ),
                                ],
                              ),
                            ),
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

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.icon,
    required this.question,
    required this.value,
    required this.yesLabel,
    required this.noLabel,
    required this.onChanged,
    this.positiveIsAlert = false,
  });

  final IconData icon;
  final String question;
  final bool value;
  final String yesLabel;
  final String noLabel;
  final ValueChanged<bool> onChanged;
  final bool positiveIsAlert;

  @override
  Widget build(BuildContext context) {
    final yesSelectedColor = positiveIsAlert
        ? AppColors.criticalAction
        : AppColors.successAction;
    final noSelectedColor = positiveIsAlert
        ? AppColors.successAction
        : AppColors.warning;

    return NwCard(
      borderRadius: AppRadii.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.winterNavy, size: 24),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  question,
                  style: AppTypography.titleMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => onChanged(true),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: value
                        ? yesSelectedColor
                        : AppColors.surfaceContainer,
                    foregroundColor: value
                        ? AppColors.onPrimary
                        : AppColors.onSurface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonBorderRadius,
                    ),
                  ),
                  child: Text(yesLabel, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: () => onChanged(false),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: !value
                        ? noSelectedColor
                        : AppColors.surfaceContainer,
                    foregroundColor: !value
                        ? (positiveIsAlert
                              ? AppColors.onPrimary
                              : AppColors.onWarning)
                        : AppColors.onSurface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonBorderRadius,
                    ),
                  ),
                  child: Text(noLabel, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
