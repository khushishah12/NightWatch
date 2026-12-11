import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_confirmation_dialog.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/role_provider.dart';
import 'package:nightwatch/providers/settings_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';

/// Elderly Settings screen matching Stitch `elderly_settings/code.html`.
class ElderlySettingsScreen extends ConsumerWidget {
  const ElderlySettingsScreen({super.key});

  Future<void> _pickLanguage(BuildContext context, WidgetRef ref) async {
    final languages = AppConstants.supportedLanguages;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: AppSpacing.pagePadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preferred Language',
                  style: AppTypography.titleLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                for (final lang in languages)
                  ListTile(
                    title: Text(lang, style: AppTypography.bodyLg),
                    onTap: () => Navigator.of(sheetContext).pop(lang),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null) {
      await ref
          .read(appSettingsProvider.notifier)
          .setPreferredLanguage(chosen);
    }
  }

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
            'NightWatch Help & Support',
            style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
          ),
          content: Text(
            'Need help using NightWatch? Tap "I\'m Okay" on your Home screen to check in anytime, or tap "Emergency SOS" to alert your trusted family contacts immediately.',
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
          'You will need to sign back in to continue receiving safety check-ins.',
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
    final settings = ref.watch(appSettingsProvider);
    final appConfig = ref.watch(appConfigProvider);
    final isPaused = settings.monitoringPaused;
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
          'Settings',
          style: AppTypography.headlineMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Manage your profile, privacy, and monitoring',
          style: AppTypography.bodyMd.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Prominent Pause Monitoring Card
        NwCard(
          onTap: () => context.push(
            isPaused
                ? RoutePaths.elderlyMonitoringPaused
                : RoutePaths.elderlyMonitoringStatus,
          ),
          borderRadius: AppRadii.xl,
          borderColor: isPaused
              ? AppColors.success.withValues(alpha: 0.5)
              : AppColors.warning.withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          isPaused ? AppIcons.playCircle : AppIcons.pauseCircle,
                          size: 26,
                          color: isPaused
                              ? AppColors.successAction
                              : AppColors.onWarningContainer,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            'Pause Monitoring',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleLg.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: () {
                      ref
                          .read(appSettingsProvider.notifier)
                          .toggleMonitoringPaused();
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(88, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      backgroundColor: isPaused
                          ? AppColors.successAction
                          : AppColors.warningContainer,
                      foregroundColor: isPaused
                          ? AppColors.onSuccessAction
                          : AppColors.onWarningContainer,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadii.buttonBorderRadius,
                      ),
                      textStyle: AppTypography.labelMd,
                    ),
                    child: Text(isPaused ? 'Resume' : 'Pause'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                isPaused
                    ? 'Monitoring is currently paused. Tap Resume whenever you are ready to turn monitoring back on.'
                    : 'While paused, NightWatch will not monitor activity or send automatic welfare prompts. Your family will see that monitoring is paused.',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Account & Preferences
        NwCard(
          padding: EdgeInsets.zero,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              _SettingsRow(
                icon: AppIcons.personOutlined,
                iconColor: AppColors.primary,
                title: 'Personal Information',
                onTap: () => context.push(RoutePaths.elderlyProfileSetup),
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.lock,
                iconColor: AppColors.primary,
                title: 'Change Password',
                onTap: () => context.push(RoutePaths.forgotPassword),
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.translate,
                iconColor: AppColors.primary,
                title: 'Preferred Language',
                trailingText: settings.preferredLanguage,
                onTap: () => _pickLanguage(context, ref),
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.bedtime,
                iconColor: AppColors.primary,
                title: 'Sleep Schedule',
                trailingText: DateTimeUtils.formatHourRange(
                  settings.sleepStartHour,
                  settings.sleepEndHour,
                ),
                onTap: () => context.push(RoutePaths.elderlyProfileSetup),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Safety & Privacy
        NwCard(
          padding: EdgeInsets.zero,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              _SettingsRow(
                icon: AppIcons.emergency,
                iconColor: AppColors.criticalAction,
                title: 'Emergency Contacts',
                onTap: () => context.push(RoutePaths.elderlyEmergencyContacts),
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.sensors,
                iconColor: AppColors.secondaryAction,
                title: 'Monitoring Status & Permissions',
                onTap: () => context.push(RoutePaths.elderlyMonitoringStatus),
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.verifiedUser,
                iconColor: AppColors.secondaryAction,
                title: 'Privacy & Consent',
                onTap: () => context.push(RoutePaths.permissions),
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.notificationsOutlined,
                iconColor: AppColors.primary,
                title: 'Notification Preferences',
                trailingText:
                    settings.soundAlertsEnabled ? 'Sound + Chime' : 'Silent',
                onTap: () {
                  ref
                      .read(appSettingsProvider.notifier)
                      .setSoundAlertsEnabled(!settings.soundAlertsEnabled);
                },
              ),
              const Divider(),
              _SettingsRow(
                icon: AppIcons.wifiOff,
                iconColor: AppColors.onSurfaceVariant,
                title: 'Offline & Unavailable States',
                onTap: () => context.push(RoutePaths.offlineStatus),
              ),
              const Divider(),
              _SettingsRow(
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
              _SettingsRow(
                icon: AppIcons.help,
                iconColor: AppColors.primary,
                title: 'Help & Support',
                onTap: () => _showHelpDialog(context),
              ),
              if (showDevExport) ...[
                const Divider(),
                _SettingsRow(
                  icon: AppIcons.bugReport,
                  iconColor: AppColors.secondaryAction,
                  title: 'Sensor Diagnostics (Live X/Y/Z)',
                  onTap: () =>
                      context.push(RoutePaths.developerSensorDiagnostics),
                ),
                const Divider(),
                _SettingsRow(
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

        // Log Out Button
        OutlinedButton(
          onPressed: () => _confirmLogOut(context, ref),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(
              double.infinity,
              AppSizing.primaryButtonMinHeight,
            ),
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
                size: 22,
                color: AppColors.criticalAction,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Log Out',
                style: AppTypography.labelLg.copyWith(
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

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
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
              Icon(icon, size: 24, color: iconColor),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.bodyLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              if (trailingText != null)
                Text(
                  trailingText!,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                )
              else if (onTap != null)
                const Icon(
                  AppIcons.chevronRight,
                  size: 22,
                  color: AppColors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
