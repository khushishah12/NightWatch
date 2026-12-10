import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_brand_mark.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/models/user_role.dart';
import 'package:nightwatch/providers/role_provider.dart';

/// Role selection screen matching Stitch `role_selection/code.html`.
class RoleSelectionScreen extends ConsumerWidget {
  const RoleSelectionScreen({super.key});

  Future<void> _selectRole(
    BuildContext context,
    WidgetRef ref,
    UserRole role,
  ) async {
    await ref.read(selectedRoleProvider.notifier).selectRole(role);
    if (!context.mounted) return;
    context.go(
      role == UserRole.elderly
          ? RoutePaths.elderlyDashboard
          : RoutePaths.caregiverDashboard,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentRole = ref.watch(selectedRoleProvider);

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
                  Column(
                    children: [
                      const SizedBox(height: AppSpacing.sm),
                      const NwBrandMark(
                        size: 56,
                        iconSize: 30,
                        borderRadius: AppRadii.lg,
                        showTitle: true,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        AppConstants.appTagline,
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xl,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'How will you use NightWatch?',
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineLg.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Choose your role to set up your experience.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _RoleCard(
                            role: UserRole.elderly,
                            icon: AppIcons.elderlyRole,
                            accentColor: AppColors.primary,
                            containerColor: AppColors.primaryContainer,
                            isSelected: currentRole == UserRole.elderly,
                            onTap: () =>
                                _selectRole(context, ref, UserRole.elderly),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _RoleCard(
                            role: UserRole.family,
                            icon: AppIcons.familyRole,
                            accentColor: AppColors.secondaryAction,
                            containerColor: AppColors.secondaryContainer,
                            isSelected: currentRole == UserRole.family,
                            onTap: () =>
                                _selectRole(context, ref, UserRole.family),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      AppConstants.privacyDisclaimer,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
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
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.icon,
    required this.accentColor,
    required this.containerColor,
    required this.isSelected,
    required this.onTap,
  });

  final UserRole role;
  final IconData icon;
  final Color accentColor;
  final Color containerColor;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      onTap: onTap,
      borderRadius: AppRadii.lg,
      borderColor: isSelected ? AppColors.primary : AppColors.outline,
      child: Row(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Icon(icon, size: 38, color: accentColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      role.title,
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.secondaryAction,
                      ),
                    ),
                    const Icon(
                      AppIcons.forward,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  role.headline,
                  style: AppTypography.titleLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  role.description,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
