import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_brand_mark.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/providers/settings_provider.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.stepLabel,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.containerColor,
  });

  final String stepLabel;
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final Color containerColor;
}

/// 3-slide onboarding flow matching Stitch `onboarding_introduction/code.html`.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      stepLabel: '1 of 3',
      title: 'Stay aware of unusual activity.',
      description:
          'Uses your phone\'s built-in motion patterns to notice when daily routines look unexpectedly different.',
      icon: AppIcons.sensors,
      accentColor: AppColors.primary,
      containerColor: AppColors.primaryContainer,
    ),
    _OnboardingSlideData(
      stepLabel: '2 of 3',
      title: 'Receive simple safety check-ins.',
      description:
          'Gentle daily prompts let you confirm you are okay with a single large tap—no complicated menus.',
      icon: AppIcons.thumbUp,
      accentColor: AppColors.successAction,
      containerColor: AppColors.successContainer,
    ),
    _OnboardingSlideData(
      stepLabel: '3 of 3',
      title: 'Keep family connected when it matters.',
      description:
          'Trusted family members stay informed if a check-in goes unanswered or if you ask for help.',
      icon: AppIcons.familyRestroom,
      accentColor: AppColors.secondaryAction,
      containerColor: AppColors.secondaryContainer,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(appSettingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(RoutePaths.login);
  }

  void _nextSlide() {
    if (_currentIndex < _slides.length - 1) {
      _pageController.animateToPage(
        _currentIndex + 1,
        duration: AppMotion.surfaceEnter,
        curve: AppMotion.enterCurve,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastSlide = _currentIndex == _slides.length - 1;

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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const NwBrandMark(
                        size: 36,
                        iconSize: 20,
                        borderRadius: AppRadii.md,
                        showTitle: true,
                        horizontal: true,
                      ),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: Text(
                          'Skip',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Safety should never depend on being alone.',
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineMd.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'NightWatch helps you stay connected with the people who care about you through smartphone-based safety monitoring.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          NwCard(
                            borderRadius: AppRadii.xl,
                            child: Column(
                              children: [
                                SizedBox(
                                  height: 360,
                                  child: PageView.builder(
                                    controller: _pageController,
                                    itemCount: _slides.length,
                                    onPageChanged: (index) {
                                      setState(() => _currentIndex = index);
                                    },
                                    itemBuilder: (context, index) {
                                      final slide = _slides[index];
                                      return SingleChildScrollView(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              height: 148,
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                color: slide.containerColor,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadii.lg,
                                                    ),
                                                border: Border.all(
                                                  color:
                                                      AppColors.outlineVariant,
                                                ),
                                              ),
                                            child: Center(
                                              child: Container(
                                                width: 84,
                                                height: 84,
                                                decoration: BoxDecoration(
                                                  color: AppColors.surfaceCard,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: AppColors
                                                        .outlineVariant,
                                                  ),
                                                ),
                                                child: Icon(
                                                  slide.icon,
                                                  size: 42,
                                                  color: slide.accentColor,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                          Text(
                                            slide.stepLabel,
                                            style: AppTypography.labelSm
                                                .copyWith(
                                                  color:
                                                      AppColors.secondaryAction,
                                                ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            slide.title,
                                            style: AppTypography.titleLg
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                            Text(
                                              slide.description,
                                              style: AppTypography.bodyMd
                                                  .copyWith(
                                                    color: AppColors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(_slides.length, (i) {
                                    final active = i == _currentIndex;
                                    return GestureDetector(
                                      onTap: () {
                                        _pageController.animateToPage(
                                          i,
                                          duration: AppMotion.surfaceEnter,
                                          curve: AppMotion.enterCurve,
                                        );
                                      },
                                      child: AnimatedContainer(
                                        duration: AppMotion.stateChange,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        width: active ? 24 : 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: active
                                              ? AppColors.primary
                                              : AppColors.outline,
                                          borderRadius:
                                              AppRadii.pillBorderRadius,
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  NwButton(
                    label: isLastSlide ? 'Get Started' : 'Next',
                    variant: isLastSlide
                        ? NwButtonVariant.secondaryAction
                        : NwButtonVariant.primary,
                    trailingIcon: AppIcons.forward,
                    onPressed: _nextSlide,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
