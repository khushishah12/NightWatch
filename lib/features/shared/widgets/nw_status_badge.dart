import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/theme/app_colors.dart';
import 'package:nightwatch/core/theme/app_spacing.dart';
import 'package:nightwatch/core/theme/app_typography.dart';

enum NwBadgeTone { success, warning, critical, neutral, primary }

/// Pill status badge with optional leading dot, matching Stitch `badge-*` tokens.
class NwStatusBadge extends StatelessWidget {
  const NwStatusBadge({
    super.key,
    required this.label,
    this.tone = NwBadgeTone.success,
    this.showDot = true,
  });

  final String label;
  final NwBadgeTone tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = switch (tone) {
      NwBadgeTone.success => (
        AppColors.successContainer,
        AppColors.onSuccessContainer,
        AppColors.success,
      ),
      NwBadgeTone.warning => (
        AppColors.warningContainer,
        AppColors.onWarningContainer,
        AppColors.warning,
      ),
      NwBadgeTone.critical => (
        AppColors.criticalContainer,
        AppColors.onCriticalContainer,
        AppColors.critical,
      ),
      NwBadgeTone.neutral => (
        AppColors.surfaceContainer,
        AppColors.onSurfaceVariant,
        AppColors.mutedGrey,
      ),
      NwBadgeTone.primary => (
        AppColors.primaryContainer,
        AppColors.onPrimaryContainer,
        AppColors.primary,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.pillBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSm.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
