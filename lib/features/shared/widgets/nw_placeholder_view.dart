import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';
import 'package:nightwatch/features/shared/widgets/nw_status_badge.dart';

/// Calm placeholder screen for secondary navigation tabs scheduled for later phases.
class NwPlaceholderView extends StatelessWidget {
  const NwPlaceholderView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.description,
    this.badgeLabel = 'Foundation Ready',
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String description;
  final String badgeLabel;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        Text(
          title,
          style: AppTypography.headlineMd.copyWith(color: AppColors.onSurface),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          subtitle,
          style: AppTypography.bodyMd.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        NwCard(
          padding: AppSpacing.cardPaddingLarge,
          borderRadius: AppRadii.xl,
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 32,
                  color: AppColors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              NwStatusBadge(
                label: badgeLabel,
                tone: NwBadgeTone.primary,
                showDot: false,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                description,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
