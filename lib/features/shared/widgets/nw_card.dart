import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';

/// Crisp white card matching Stitch `card-elevated` and `card-action` surfaces.
class NwCard extends StatelessWidget {
  const NwCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = AppRadii.lg,
    this.borderColor = AppColors.outlineVariant,
    this.backgroundColor = AppColors.surfaceCard,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color borderColor;
  final Color backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final decoration = BoxDecoration(
      color: backgroundColor,
      borderRadius: radius,
      border: Border.all(color: borderColor, width: 1),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadowAmbient,
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            splashColor: AppColors.primaryContainer.withValues(alpha: 0.4),
            highlightColor: AppColors.primaryContainer.withValues(alpha: 0.2),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
    }

    return Container(
      decoration: decoration,
      padding: padding,
      child: child,
    );
  }
}
