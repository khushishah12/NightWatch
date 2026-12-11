import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

enum _DailyCheckInResult { okay, assistance, callFamily }

/// Daily check-in prompt screen matching Stitch `daily_check_in/code.html`.
class DailyCheckInScreen extends ConsumerStatefulWidget {
  const DailyCheckInScreen({super.key});

  @override
  ConsumerState<DailyCheckInScreen> createState() => _DailyCheckInScreenState();
}

class _DailyCheckInScreenState extends ConsumerState<DailyCheckInScreen> {
  _DailyCheckInResult? _result;

  void _select(_DailyCheckInResult choice) {
    final label = switch (choice) {
      _DailyCheckInResult.okay => 'I\'m Okay',
      _DailyCheckInResult.assistance => 'Need Assistance',
      _DailyCheckInResult.callFamily => 'Contacted Family',
    };
    final statusCode = switch (choice) {
      _DailyCheckInResult.okay => 'okay',
      _DailyCheckInResult.assistance => 'needs_assistance',
      _DailyCheckInResult.callFamily => 'contacted_family',
    };
    ref.read(elderlyUiProvider.notifier).recordCheckIn(responseLabel: label);
    final userId = ref.read(currentUserProvider)?.id ?? 'elderly_001';
    ref.read(checkInRepositoryProvider).saveCheckIn(
      CheckInModel.create(
        userId: userId,
        status: statusCode,
        promptType: 'daily',
        responseNote: label,
        dataSource: DataSource.userAction,
      ),
    );
    ref.read(activityRefreshTickProvider.notifier).bump();
    setState(() => _result = choice);
  }

  @override
  Widget build(BuildContext context) {
    final elderlyState = ref.watch(elderlyUiProvider);
    final firstName = elderlyState.profileName.split(' ').first;
    final primaryContactName = elderlyState.emergencyContacts.isNotEmpty
        ? elderlyState.emergencyContacts.first.name
        : 'Sarah Miller';
    final nowLabel =
        '${DateTimeUtils.formatHeaderDate(DateTime.now()).split(', ').last} • ${DateTimeUtils.formatTime12Hour(DateTime.now())}';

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
                    trailing: Text(
                      nowLabel,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: _result == null
                            ? _buildPrompt()
                            : _buildConfirmation(
                                firstName: firstName,
                                contactName: primaryContactName,
                              ),
                      ),
                    ),
                  ),
                  Text(
                    'Daily evening check-in • NightWatch',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrompt() {
    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: AppColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.nightsStay,
                  size: 42,
                  color: AppColors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Good evening! How are you feeling?',
                textAlign: TextAlign.center,
                style: AppTypography.displayLgMobile.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Tap one option below to let your family know how your evening is going.',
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
          label: 'I\'m Okay.',
          variant: NwButtonVariant.successAction,
          icon: AppIcons.checkCircle,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg,
          onPressed: () => _select(_DailyCheckInResult.okay),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => _select(_DailyCheckInResult.assistance),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warningContainer,
              foregroundColor: AppColors.onWarningContainer,
              elevation: 0,
              minimumSize: const Size(
                double.infinity,
                AppSizing.elderlyActionMinHeight,
              ),
              side: BorderSide(
                color: AppColors.warning.withValues(alpha: 0.4),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
              textStyle: AppTypography.titleLg,
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(AppIcons.supportAgent, size: 26),
                SizedBox(width: AppSpacing.sm),
                Text('I Need Assistance.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: 'Contact My Family.',
          variant: NwButtonVariant.outlined,
          icon: AppIcons.call,
          minHeight: AppSizing.elderlyActionMinHeight,
          borderRadius: AppRadii.lg,
          textStyle: AppTypography.titleLg.copyWith(color: AppColors.primary),
          onPressed: () => _select(_DailyCheckInResult.callFamily),
        ),
        const SizedBox(height: AppSpacing.md),
        NwButton(
          label: 'Winter Wellness Check-in (5 Questions)',
          variant: NwButtonVariant.neutral,
          icon: AppIcons.winterAc,
          onPressed: () => context.push(RoutePaths.elderlyWinterCheckIn),
        ),
      ],
    );
  }

  Widget _buildConfirmation({
    required String firstName,
    required String contactName,
  }) {
    final isAssist = _result == _DailyCheckInResult.assistance;
    final title = switch (_result!) {
      _DailyCheckInResult.okay =>
        'Thank you! Your family can see that you\'ve checked in.',
      _DailyCheckInResult.assistance =>
        'We\'re notifying $contactName that you need assistance.',
      _DailyCheckInResult.callFamily => 'Calling $contactName...',
    };
    final desc = switch (_result!) {
      _DailyCheckInResult.okay => 'Have a peaceful evening, $firstName.',
      _DailyCheckInResult.assistance =>
        'You can also open Emergency Help below if you need immediate support.',
      _DailyCheckInResult.callFamily =>
        'Your family member is being contacted on your phone.',
    };

    return Column(
      children: [
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: isAssist
                      ? AppColors.warningContainer
                      : AppColors.successContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isAssist ? AppIcons.supportAgent : AppIcons.verified,
                  size: 44,
                  color: isAssist
                      ? AppColors.onWarningContainer
                      : AppColors.onSuccessContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: AppTypography.bodyLg.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (isAssist) ...[
          NwButton(
            label: 'Open Emergency Help',
            variant: NwButtonVariant.criticalAction,
            onPressed: () => context.push(RoutePaths.elderlySos),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        NwButton(
          label: 'Return to Home',
          onPressed: () => context.go(RoutePaths.elderlyDashboard),
        ),
      ],
    );
  }
}
