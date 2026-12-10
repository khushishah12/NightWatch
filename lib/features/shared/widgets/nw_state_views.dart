import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';
import 'package:nightwatch/features/shared/widgets/nw_button.dart';
import 'package:nightwatch/features/shared/widgets/nw_card.dart';

/// Reusable loading state matching NightWatch's calm visual language.
class NwLoadingState extends StatelessWidget {
  const NwLoadingState({
    super.key,
    this.title = 'Updating safety status',
    this.subtitle = 'Please wait a moment while NightWatch checks in.',
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      padding: AppSpacing.cardPaddingLarge,
      borderRadius: AppRadii.xl,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppColors.secondaryAction,
              backgroundColor: AppColors.outlineVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable empty state card with optional primary action.
class NwEmptyState extends StatelessWidget {
  const NwEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = AppIcons.inboxEmpty,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      padding: AppSpacing.cardPaddingLarge,
      borderRadius: AppRadii.xl,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            NwButton(
              label: actionLabel!,
              minHeight: 48,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Reusable error state card with a calm retry action.
class NwErrorState extends StatelessWidget {
  const NwErrorState({
    super.key,
    this.title = 'Something went wrong',
    this.subtitle =
        'We could not complete that request right now. Please try again.',
    this.retryLabel = 'Try Again',
    this.onRetry,
  });

  final String title;
  final String subtitle;
  final String retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return NwCard(
      padding: AppSpacing.cardPaddingLarge,
      borderRadius: AppRadii.xl,
      borderColor: AppColors.critical.withValues(alpha: 0.45),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.criticalContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              AppIcons.errorOutline,
              size: 32,
              color: AppColors.criticalAction,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.titleLg.copyWith(color: AppColors.onSurface),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: AppSpacing.lg),
            NwButton(
              label: retryLabel,
              icon: AppIcons.refresh,
              minHeight: 48,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
