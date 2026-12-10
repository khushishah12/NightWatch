import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';

/// Top bar with Stitch pill-shaped Back button and optional centered title/action.
class NwTopBar extends StatelessWidget {
  const NwTopBar({
    super.key,
    this.onBack,
    this.center,
    this.title,
    this.trailing,
  });

  final VoidCallback? onBack;
  final Widget? center;
  final String? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final backWidget = onBack != null
        ? InkWell(
            onTap: onBack,
            borderRadius: AppRadii.pillBorderRadius,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppSizing.backButtonMinHeight,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: AppRadii.pillBorderRadius,
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    AppIcons.back,
                    size: 20,
                    color: AppColors.onSurface,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Back',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          )
        : const SizedBox.shrink();

    final middleWidget =
        center ??
        (title != null
            ? Text(
                title!,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMd.copyWith(color: AppColors.primary),
              )
            : const SizedBox.shrink());

    return Row(
      children: [
        backWidget,
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: middleWidget),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        trailing ??
            Opacity(
              opacity: 0,
              child: IgnorePointer(child: backWidget),
            ),
      ],
    );
  }
}
