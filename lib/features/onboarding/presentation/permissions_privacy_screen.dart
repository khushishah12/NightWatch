import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/localization/app_localizations.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_top_bar.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/providers/winter_shield_provider.dart';

/// Permissions explanation and privacy consent screen matching Stitch
/// `permissions_and_privacy/code.html`.
class PermissionsPrivacyScreen extends ConsumerStatefulWidget {
  const PermissionsPrivacyScreen({super.key});

  @override
  ConsumerState<PermissionsPrivacyScreen> createState() =>
      _PermissionsPrivacyScreenState();
}

class _PermissionsPrivacyScreenState
    extends ConsumerState<PermissionsPrivacyScreen> {
  String? _consentError;
  String? _permissionStatusMsg;

  Future<void> _requestBackgroundAndVoicePermissions() async {
    final sensorNotifier = ref.read(sensorControllerProvider.notifier);
    await sensorNotifier.requestSensorPermissions();
    await sensorNotifier.requestBatteryOptimizationExemption();
    final micGranted = await ref
        .read(voiceAssistantServiceProvider)
        .requestPermission();
    final deviceGateway = ref.read(deviceActionGatewayProvider);
    final locGranted = await deviceGateway.requestLocationPermission();
    await deviceGateway.requestPhoneCallPermission();
    ref.read(permissionsUiProvider.notifier).setLocation(locGranted);
    if (locGranted) {
      unawaited(
        ref
            .read(winterShieldProvider.notifier)
            .fetchLiveWeatherWithLocation(requestPermission: false),
      );
    }
    if (!mounted) return;
    setState(() {
      _permissionStatusMsg =
          'Permissions updated: Motion, Battery Exemption${micGranted ? ', Voice' : ''}${locGranted ? ', Location (Live Weather)' : ''}.';
    });
  }

  void _showAttachedPrivacyPolicy() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(AppIcons.policy, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(child: Text('NightWatch Privacy Policy')),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Effective Date: December 2026 • NightWatch & WinterShield',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  '1. On-Device Sensor Monitoring\n'
                  'NightWatch uses your smartphone accelerometer and gyroscope to detect abrupt shaking, unusual inactivity, or routine deviations. NightWatch NEVER captures continuous camera video or background audio recordings.\n\n'
                  '2. Voice Assistant (English, Hindi, Gujarati)\n'
                  'Microphone access is activated only during active welfare checks, alarms, or when you tap the Voice Assistant button to respond or run a hands-free command.\n\n'
                  '3. Location & Winter Weather\n'
                  'Approximate GPS location is requested strictly to update WinterShield outdoor temperature & fog advisories via Open-Meteo and to assist family contacts during SOS emergencies.\n\n'
                  '4. Family Contacts & Caregiver Sharing\n'
                  'Emergency contacts, medicine schedules, and safety alerts are stored locally on your device in structured JSON and shared only with approved family caregivers when consent is active.\n\n'
                  '5. Your Rights & Controls\n'
                  'You may pause monitoring, revoke caregiver access, export your JSON records, or disable permissions anytime from NightWatch Settings.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close Policy'),
          ),
        ],
      ),
    );
  }

  void _handleContinue() {
    final permState = ref.read(permissionsUiProvider);
    if (!permState.privacyConsentAccepted) {
      setState(() {
        _consentError =
            'Please confirm that you understand and consent to these settings.';
      });
      return;
    }

    final role = ref.read(selectedRoleProvider);
    if (role != null && context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.roleSelection);
    }
  }

  @override
  Widget build(BuildContext context) {
    final permState = ref.watch(permissionsUiProvider);
    final notifier = ref.read(permissionsUiProvider.notifier);
    final settings = ref.watch(appSettingsProvider);
    final selectedLang = AppLanguage.fromPreference(settings.preferredLanguage);
    final l10n = NwL10n(selectedLang);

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
                        context.go(RoutePaths.roleSelection);
                      }
                    },
                    title: 'Privacy & Permissions',
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.pagePadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.onboardingTitle,
                          style: AppTypography.headlineMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Review why NightWatch asks for each phone capability. You stay in control.',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Language Selection for Display & Voice Assistant (EN / HI / GU)
                        NwCard(
                          borderRadius: AppRadii.xl,
                          borderColor: AppColors.primary.withValues(alpha: 0.35),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.chooseLanguageTitle,
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                l10n.chooseLanguageSubtitle,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  for (final lang in AppLanguage.values)
                                    ChoiceChip(
                                      label: Text(lang.displayLabel),
                                      selected: selectedLang == lang,
                                      onSelected: (_) {
                                        ref
                                            .read(appSettingsProvider.notifier)
                                            .setPreferredLanguage(
                                              lang.storageValue,
                                            );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Background sensor & voice permission CTA
                        NwCard(
                          borderRadius: AppRadii.xl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.backgroundSensorTitle,
                                style: AppTypography.titleMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                l10n.backgroundSensorBody,
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              NwButton(
                                label: 'Grant Background & Voice Permissions',
                                variant: NwButtonVariant.outlined,
                                icon: AppIcons.sensors,
                                onPressed: _requestBackgroundAndVoicePermissions,
                              ),
                              if (_permissionStatusMsg != null) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  _permissionStatusMsg!,
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.successAction,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Privacy Statement Banner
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
                                size: 24,
                                color: AppColors.onSecondaryContainer,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Your privacy matters. NightWatch does not use continuous camera recording or microphone recording.',
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSecondaryContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        _PermissionCard(
                          icon: AppIcons.activity,
                          iconBg: AppColors.primaryContainer,
                          iconFg: AppColors.onPrimaryContainer,
                          title: 'Activity & Motion Sensors',
                          tag: 'Needed for monitoring',
                          tagIsPrimary: true,
                          collected:
                              'General movement and phone stillness patterns.',
                          why:
                              'Helps notice unusual inactivity so we can send a gentle check-in.',
                          isEnabled: permState.activityEnabled,
                          onChanged: notifier.setActivity,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _PermissionCard(
                          icon: AppIcons.notificationsActive,
                          iconBg: AppColors.primaryContainer,
                          iconFg: AppColors.onPrimaryContainer,
                          title: 'Notifications',
                          tag: 'Needed for alerts',
                          tagIsPrimary: true,
                          collected: 'Delivery status for check-in prompts.',
                          why:
                              'Delivers daily check-ins, welfare prompts, and family alerts.',
                          isEnabled: permState.notificationsEnabled,
                          onChanged: notifier.setNotifications,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _PermissionCard(
                          icon: AppIcons.battery,
                          iconBg: AppColors.primaryContainer,
                          iconFg: AppColors.onPrimaryContainer,
                          title: 'Background Activity',
                          tag: 'Recommended',
                          tagIsPrimary: false,
                          collected:
                              'Periodic availability heartbeats where supported.',
                          why:
                              'Keeps safety monitoring reliable when the screen is off.',
                          isEnabled: permState.backgroundEnabled,
                          onChanged: notifier.setBackground,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _PermissionCard(
                          icon: AppIcons.location,
                          iconBg: AppColors.secondaryContainer,
                          iconFg: AppColors.onSecondaryContainer,
                          title: 'Location & Live Weather',
                          tag: 'Recommended',
                          tagIsPrimary: false,
                          collected:
                              'GPS coordinates for local winter weather and SOS emergencies.',
                          why:
                              'Updates WinterShield outdoor temperature/fog and helps family find you in SOS.',
                          isEnabled: permState.locationEnabled,
                          onChanged: (enabled) async {
                            notifier.setLocation(enabled);
                            if (enabled) {
                              await ref
                                  .read(winterShieldProvider.notifier)
                                  .fetchLiveWeatherWithLocation();
                            }
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Attached Privacy Policy Document Card
                        NwCard(
                          borderRadius: AppRadii.lg,
                          backgroundColor: AppColors.surfaceContainer,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    AppIcons.policy,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      'Attached Privacy Policy',
                                      style: AppTypography.titleMd.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Covers motion sensors, on-device voice assistant (EN/HI/GU), optional GPS weather, and family consent.',
                                style: AppTypography.bodySm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              OutlinedButton.icon(
                                onPressed: _showAttachedPrivacyPolicy,
                                icon: const Icon(AppIcons.policy, size: 18),
                                label: const Text('View Attached Privacy Policy'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        InkWell(
                          onTap: () {
                            final next = !permState.privacyConsentAccepted;
                            notifier.setPrivacyConsent(next);
                            if (next) setState(() => _consentError = null);
                          },
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xs,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Checkbox(
                                  value: permState.privacyConsentAccepted,
                                  onChanged: (value) {
                                    final next = value ?? false;
                                    notifier.setPrivacyConsent(next);
                                    if (next) {
                                      setState(() => _consentError = null);
                                    }
                                  },
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(
                                      'I understand how NightWatch uses these permissions and consent to my selected settings.',
                                      style: AppTypography.bodySm.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_consentError != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _consentError!,
                            style: AppTypography.bodySm.copyWith(
                              color: AppColors.criticalAction,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        NwButton(
                          label: 'Continue',
                          onPressed: _handleContinue,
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

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.tag,
    required this.tagIsPrimary,
    required this.collected,
    required this.why,
    required this.isEnabled,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String tag;
  final bool tagIsPrimary;
  final String collected;
  final String why;
  final bool isEnabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 22, color: iconFg),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        title,
                        style: AppTypography.titleMd.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tagIsPrimary
                        ? AppColors.primaryContainer
                        : AppColors.surfaceContainer,
                    borderRadius: AppRadii.pillBorderRadius,
                  ),
                  child: Text(
                    tag,
                    style: AppTypography.labelSm.copyWith(
                      color: tagIsPrimary
                          ? AppColors.onPrimaryContainer
                          : AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text.rich(
            TextSpan(
              style: AppTypography.bodySm.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
              children: [
                TextSpan(
                  text: 'Collected: ',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                TextSpan(text: '$collected '),
                TextSpan(
                  text: 'Why: ',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                TextSpan(text: why),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => onChanged(true),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    backgroundColor: isEnabled
                        ? AppColors.primary
                        : AppColors.surfaceContainer,
                    foregroundColor: isEnabled
                        ? AppColors.onPrimary
                        : AppColors.onSurface,
                    side: isEnabled
                        ? BorderSide.none
                        : const BorderSide(color: AppColors.outline),
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonBorderRadius,
                    ),
                    textStyle: AppTypography.labelMd,
                  ),
                  child: Text(isEnabled ? 'Enabled' : 'Enable'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: () => onChanged(false),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    backgroundColor: !isEnabled
                        ? AppColors.primary
                        : AppColors.surfaceContainer,
                    foregroundColor: !isEnabled
                        ? AppColors.onPrimary
                        : AppColors.onSurfaceVariant,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.buttonBorderRadius,
                    ),
                    textStyle: AppTypography.labelMd,
                  ),
                  child: Text(!isEnabled ? 'Skipped' : 'Skip'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
