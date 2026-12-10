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
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';

/// Family Profile & Settings screen matching Stitch `family_profile_and_settings/code.html`.
class CaregiverSettingsScreen extends ConsumerWidget {
  const CaregiverSettingsScreen({super.key});

  Future<void> _showHelpDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.xl),
          ),
          title: Text(
            'Family Caregiver Support',
            style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
          ),
          content: Text(
            'NightWatch keeps you updated on your loved ones\' check-ins and alerts. Remember that smartphone activity cues are informational and not medical measurements.',
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmLogOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await NwConfirmationDialog.show(
      context,
      title: 'Log out of NightWatch?',
      message:
          'You will stop receiving caregiver updates on this device until you sign back in.',
      confirmLabel: 'Yes, Log Out',
      isDestructive: true,
    );
    if (!context.mounted || !confirmed) return;
    await ref.read(selectedRoleProvider.notifier).clearRole();
    await ref.read(authProvider.notifier).signOut();
    if (!context.mounted) return;
    context.go(RoutePaths.login);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caregiverState = ref.watch(caregiverUiProvider);
    final settings = ref.watch(appSettingsProvider);
    final appConfig = ref.watch(appConfigProvider);
    final fullName = caregiverState.profileName;
    final phone = caregiverState.phoneNumber;
    final showDevExport =
        appConfig.environmentName == 'development' || settings.demoModeEnabled;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.xl,
        AppSpacing.pageMargin,
        AppSpacing.xl,
      ),
      children: [
        Text(
          'Profile & Settings',
          style: AppTypography.headlineMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.md),

        // Profile Identity Card
        NwCard(
          borderRadius: AppRadii.xl,
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Center(
                  child: Text(
                    fullName.isNotEmpty
                        ? fullName.substring(0, 1).toUpperCase()
                        : 'S',
                    style: AppTypography.titleLg.copyWith(
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      style: AppTypography.titleMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      'Family Caregiver • $phone',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () =>
                    context.push(RoutePaths.caregiverProfileSetup),
                child: Text(
                  'Edit',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.secondaryAction,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Caregiving & Alerts
        NwCard(
          padding: EdgeInsets.zero,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              _CaregiverSettingRow(
                icon: AppIcons.lovedOnesFilled,
                iconColor: AppColors.primary,
                title: 'Connected Loved Ones',
                onTap: () => context.go(RoutePaths.caregiverLovedOnes),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.notificationsActive,
                iconColor: AppColors.primary,
                title: 'Notification Preferences',
                onTap: () =>
                    context.push(RoutePaths.caregiverNotificationSettings),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.personAdd,
                iconColor: AppColors.secondaryAction,
                title: 'Add / Link Loved One',
                onTap: () => context.push(RoutePaths.caregiverAddLovedOne),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.schedule,
                iconColor: AppColors.secondaryAction,
                title: 'Connection Request Status',
                onTap: () =>
                    context.push(RoutePaths.caregiverConnectionStatus),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Privacy, Security, Support
        NwCard(
          padding: EdgeInsets.zero,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              _CaregiverSettingRow(
                icon: AppIcons.verifiedUser,
                iconColor: AppColors.secondaryAction,
                title: 'Privacy & Permissions',
                onTap: () => context.push(RoutePaths.permissions),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.wifiOff,
                iconColor: AppColors.onSurfaceVariant,
                title: 'Offline & Unavailable States',
                onTap: () => context.push(RoutePaths.offlineStatus),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.switchRole,
                iconColor: AppColors.secondaryAction,
                title: 'Switch Role',
                onTap: () async {
                  await ref.read(selectedRoleProvider.notifier).clearRole();
                  if (!context.mounted) return;
                  context.go(RoutePaths.roleSelection);
                },
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.lock,
                iconColor: AppColors.primary,
                title: 'Account Security',
                onTap: () => context.push(RoutePaths.forgotPassword),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.help,
                iconColor: AppColors.primary,
                title: 'Help & Support',
                onTap: () => _showHelpDialog(context),
              ),
              if (showDevExport) ...[
                const Divider(),
                _CaregiverSettingRow(
                  icon: AppIcons.dataObject,
                  iconColor: AppColors.secondaryAction,
                  title: 'Developer & JSON Export',
                  onTap: () => context.push(RoutePaths.developerDataExport),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Log Out
        OutlinedButton(
          onPressed: () => _confirmLogOut(context, ref),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            backgroundColor: AppColors.surfaceCard,
            foregroundColor: AppColors.criticalAction,
            side: const BorderSide(color: AppColors.outline),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                AppIcons.logout,
                size: 20,
                color: AppColors.criticalAction,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Log Out',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.criticalAction,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CaregiverSettingRow extends StatelessWidget {
  const _CaregiverSettingRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSizing.primaryButtonMinHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 14,
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const Icon(
                AppIcons.chevronRight,
                size: 20,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
