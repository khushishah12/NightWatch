import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';

/// Family Profile & Settings screen matching Stitch `family_profile_and_settings/code.html`.
class CaregiverSettingsScreen extends ConsumerWidget {
  const CaregiverSettingsScreen({super.key});

  void _showPhaseNotice(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature will be configured in a later phase.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final settings = ref.watch(appSettingsProvider);
    final fullName = user?.fullName ?? 'Sarah Miller';
    final phone = user?.phoneNumber ?? '(555) 842-1930';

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
                onPressed: () => _showPhaseNotice(context, 'Profile editing'),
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
                trailingText: settings.soundAlertsEnabled ? 'On' : 'Muted',
                onTap: () {
                  ref
                      .read(appSettingsProvider.notifier)
                      .setSoundAlertsEnabled(!settings.soundAlertsEnabled);
                },
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.personAdd,
                iconColor: AppColors.secondaryAction,
                title: 'Add / Link Loved One',
                onTap: () =>
                    _showPhaseNotice(context, 'Add / Link Loved One'),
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
                onTap: () =>
                    _showPhaseNotice(context, 'Privacy & Permissions'),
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
                onTap: () => _showPhaseNotice(context, 'Account Security'),
              ),
              const Divider(),
              _CaregiverSettingRow(
                icon: AppIcons.help,
                iconColor: AppColors.primary,
                title: 'Help & Support',
                onTap: () => _showPhaseNotice(context, 'Help & Support'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Log Out
        OutlinedButton(
          onPressed: () async {
            await ref.read(selectedRoleProvider.notifier).clearRole();
            await ref.read(authProvider.notifier).signOut();
            if (!context.mounted) return;
            context.go(RoutePaths.login);
          },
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
    this.trailingText,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? trailingText;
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
              if (trailingText != null) ...[
                Text(
                  trailingText!,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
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
