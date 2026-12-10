import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';

enum NwButtonVariant {
  primary,
  secondaryAction,
  successAction,
  criticalAction,
  neutral,
  outlined,
}

/// High-contrast, large tap-target button aligned with NightWatch Stitch specs.
class NwButton extends StatelessWidget {
  const NwButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = NwButtonVariant.primary,
    this.icon,
    this.trailingIcon,
    this.minHeight = AppSizing.primaryButtonMinHeight,
    this.borderRadius = AppRadii.md,
    this.isLoading = false,
    this.textStyle,
  });

  final String label;
  final VoidCallback? onPressed;
  final NwButtonVariant variant;
  final IconData? icon;
  final IconData? trailingIcon;
  final double minHeight;
  final double borderRadius;
  final bool isLoading;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (variant) {
      NwButtonVariant.primary => (
        AppColors.primary,
        AppColors.onPrimary,
        BorderSide.none,
      ),
      NwButtonVariant.secondaryAction => (
        AppColors.secondaryAction,
        AppColors.onSecondaryAction,
        BorderSide.none,
      ),
      NwButtonVariant.successAction => (
        AppColors.successAction,
        AppColors.onSuccessAction,
        BorderSide.none,
      ),
      NwButtonVariant.criticalAction => (
        AppColors.criticalAction,
        AppColors.onCriticalAction,
        BorderSide.none,
      ),
      NwButtonVariant.neutral => (
        AppColors.surfaceContainer,
        AppColors.onSurface,
        BorderSide.none,
      ),
      NwButtonVariant.outlined => (
        AppColors.surfaceCard,
        AppColors.onSurface,
        const BorderSide(color: AppColors.outlineVariant, width: 1),
      ),
    };

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.6),
          disabledForegroundColor: fg.withValues(alpha: 0.8),
          elevation: 0,
          minimumSize: Size(double.infinity, minHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          side: border,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          textStyle: textStyle ?? AppTypography.labelLg,
        ),
        child: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(fg),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: minHeight >= 60 ? 26 : 20, color: fg),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: (textStyle ?? AppTypography.labelLg).copyWith(
                        color: fg,
                      ),
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(trailingIcon, size: 20, color: fg),
                  ],
                ],
              ),
      ),
    );
  }
}
