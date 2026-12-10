import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';

/// Reusable NightWatch shield-with-heart brand mark and wordmark.
class NwBrandMark extends StatelessWidget {
  const NwBrandMark({
    super.key,
    this.size = 96,
    this.iconSize = 48,
    this.borderRadius = AppRadii.xl,
    this.showTitle = false,
    this.horizontal = false,
  });

  final double size;
  final double iconSize;
  final double borderRadius;
  final bool showTitle;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowAmbient,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        AppIcons.brandShield,
        size: iconSize,
        color: AppColors.onPrimary,
      ),
    );

    if (!showTitle) return badge;

    if (horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          badge,
          const SizedBox(width: AppSpacing.sm),
          Text(
            AppConstants.appName,
            style: AppTypography.titleMd.copyWith(color: AppColors.primary),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(height: AppSpacing.sm),
        Text(
          AppConstants.appName,
          style: AppTypography.titleLg.copyWith(color: AppColors.primary),
        ),
      ],
    );
  }
}
