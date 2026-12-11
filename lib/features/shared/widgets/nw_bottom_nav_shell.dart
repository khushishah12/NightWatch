import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/elderly/presentation/voice_command_assistant_sheet.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/reminder_provider.dart';
import 'package:nightwatch/providers/safety_provider.dart';

class NwNavItem {
  const NwNavItem({
    required this.label,
    required this.routePath,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final String routePath;
  final IconData icon;
  final IconData activeIcon;
}

/// Role-aware bottom navigation shell matching the Stitch Elderly and Family nav bars.
class NwBottomNavShell extends ConsumerWidget {
  const NwBottomNavShell({
    super.key,
    required this.role,
    required this.currentPath,
    required this.child,
  });

  final UserRole role;
  final String currentPath;
  final Widget child;

  static const List<NwNavItem> _elderlyItems = [
    NwNavItem(
      label: 'Home',
      routePath: RoutePaths.elderlyDashboard,
      icon: AppIcons.homeOutlined,
      activeIcon: AppIcons.homeFilled,
    ),
    NwNavItem(
      label: 'Activity',
      routePath: RoutePaths.elderlyActivity,
      icon: AppIcons.activity,
      activeIcon: AppIcons.activity,
    ),
    NwNavItem(
      label: 'Family',
      routePath: RoutePaths.elderlyFamily,
      icon: AppIcons.familyRestroom,
      activeIcon: AppIcons.familyRestroom,
    ),
    NwNavItem(
      label: 'Settings',
      routePath: RoutePaths.elderlySettings,
      icon: AppIcons.settingsOutlined,
      activeIcon: AppIcons.settingsFilled,
    ),
  ];

  static const List<NwNavItem> _familyItems = [
    NwNavItem(
      label: 'Home',
      routePath: RoutePaths.caregiverDashboard,
      icon: AppIcons.homeOutlined,
      activeIcon: AppIcons.homeFilled,
    ),
    NwNavItem(
      label: 'Loved Ones',
      routePath: RoutePaths.caregiverLovedOnes,
      icon: AppIcons.lovedOnesOutlined,
      activeIcon: AppIcons.lovedOnesFilled,
    ),
    NwNavItem(
      label: 'Alerts',
      routePath: RoutePaths.caregiverAlerts,
      icon: AppIcons.notificationsOutlined,
      activeIcon: AppIcons.notificationsFilled,
    ),
    NwNavItem(
      label: 'Profile',
      routePath: RoutePaths.caregiverSettings,
      icon: AppIcons.personOutlined,
      activeIcon: AppIcons.personFilled,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = role == UserRole.elderly ? _elderlyItems : _familyItems;
    final isElderly = role == UserRole.elderly;

    if (isElderly) {
      ref.listen(
        safetyEngineProvider.select((s) => s.activeWelfarePrompt),
        (prev, next) {
          if (next != null &&
              next.isPending &&
              prev?.promptId != next.promptId &&
              currentPath != RoutePaths.elderlyWelfareCheck) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                context.push(RoutePaths.elderlyWelfareCheck);
              }
            });
          }
        },
      );

      ref.listen(
        reminderProvider.select((s) => s.ringingReminder),
        (prev, next) {
          if (next != null &&
              prev?.reminderId != next.reminderId &&
              currentPath != RoutePaths.elderlyReminderAlarm) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                context.push(RoutePaths.elderlyReminderAlarm);
              }
            });
          }
        },
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      floatingActionButton: isElderly
          ? FloatingActionButton.extended(
              heroTag: 'nightwatch_voice_fab',
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              icon: const Icon(AppIcons.mic),
              label: const Text('Voice Assistant'),
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const VoiceCommandAssistantSheet(),
                );
              },
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizing.maxPhoneContentWidth,
            ),
            child: child,
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceCard,
          border: Border(
            top: BorderSide(color: AppColors.outlineVariant, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizing.maxPhoneContentWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    for (final item in items)
                      Expanded(
                        child: _NavButton(
                          item: item,
                          isSelected: currentPath == item.routePath,
                          isElderly: isElderly,
                          onTap: () => context.go(item.routePath),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.isSelected,
    required this.isElderly,
    required this.onTap,
  });

  final NwNavItem item;
  final bool isSelected;
  final bool isElderly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textStyle = (isElderly ? AppTypography.labelMd : AppTypography.labelSm)
        .copyWith(
          color: isSelected
              ? AppColors.onPrimaryContainer
              : AppColors.onSurfaceVariant,
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs / 2),
      child: Material(
        color: isSelected ? AppColors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSelected ? item.activeIcon : item.icon,
                  size: isElderly ? 26 : 24,
                  color: isSelected
                      ? AppColors.onPrimaryContainer
                      : AppColors.onSurfaceVariant,
                ),
                const SizedBox(height: 4),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
