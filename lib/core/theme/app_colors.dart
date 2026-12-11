import 'package:material_ui/material_ui.dart';

/// Core NightWatch color tokens derived directly from the Stitch Design System.
abstract final class AppColors {
  // Brand & Primary
  static const Color primary = Color(0xFF19324D);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFEAF1FF);
  static const Color onPrimaryContainer = Color(0xFF001D37);

  // Secondary & Supportive Accents
  static const Color secondary = Color(0xFF4C9A91);
  static const Color onSecondary = Color(0xFF00201D);
  static const Color secondaryAction = Color(0xFF0E6A62);
  static const Color onSecondaryAction = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFE3F3F1);
  static const Color onSecondaryContainer = Color(0xFF003733);

  // Surfaces & Neutrals
  static const Color surface = Color(0xFFF7F8F6);
  static const Color onSurface = Color(0xFF24313D);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color onSurfaceCard = Color(0xFF24313D);
  static const Color surfaceContainer = Color(0xFFEEF1F0);
  static const Color onSurfaceVariant = Color(0xFF58626B);
  static const Color mutedGrey = Color(0xFF78838C);
  static const Color outline = Color(0xFFCBD2D6);
  static const Color outlineVariant = Color(0xFFE2E6E8);

  // Semantic Safety States
  static const Color success = Color(0xFF3C9B72);
  static const Color onSuccess = Color(0xFF002113);
  static const Color successAction = Color(0xFF006C49);
  static const Color onSuccessAction = Color(0xFFFFFFFF);
  static const Color successContainer = Color(0xFFE6F4EE);
  static const Color onSuccessContainer = Color(0xFF003824);

  static const Color warning = Color(0xFFE8A23A);
  static const Color onWarning = Color(0xFF2A1800);
  static const Color warningContainer = Color(0xFFFDF3E3);
  static const Color onWarningContainer = Color(0xFF462B00);

  static const Color critical = Color(0xFFD9534F);
  static const Color onCritical = Color(0xFF390004);
  static const Color criticalAction = Color(0xFFAC3231);
  static const Color onCriticalAction = Color(0xFFFFFFFF);
  static const Color criticalContainer = Color(0xFFFDECEC);
  static const Color onCriticalContainer = Color(0xFF68000B);

  // WinterShield Frost & Cold-Safety Accents
  static const Color winterNavy = Color(0xFF142840);
  static const Color winterIce = Color(0xFF5A8FB8);
  static const Color winterIceMuted = Color(0xFF8FB4D1);
  static const Color winterFrostStart = Color(0xFFF4F8FC);
  static const Color winterFrostEnd = Color(0xFFE7F0F8);
  static const Color winterFrostBorder = Color(0xFFD0DFEC);
  static const Color onWinterFrost = Color(0xFF19324D);

  static const LinearGradient winterFrostGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [winterFrostStart, winterFrostEnd],
  );

  static const LinearGradient winterHeaderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF19324D), Color(0xFF284D72)],
  );

  static const Color shadowAmbient = Color(0x0D19324D);
}

/// Theme extension exposing NightWatch semantic colors across the widget tree.
@immutable
class NightWatchSemanticColors extends ThemeExtension<NightWatchSemanticColors> {
  const NightWatchSemanticColors({
    required this.surfaceCard,
    required this.surfaceContainer,
    required this.mutedGrey,
    required this.secondaryAction,
    required this.onSecondaryAction,
    required this.success,
    required this.successAction,
    required this.onSuccessAction,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.critical,
    required this.criticalAction,
    required this.onCriticalAction,
    required this.criticalContainer,
    required this.onCriticalContainer,
  });

  final Color surfaceCard;
  final Color surfaceContainer;
  final Color mutedGrey;
  final Color secondaryAction;
  final Color onSecondaryAction;
  final Color success;
  final Color successAction;
  final Color onSuccessAction;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color critical;
  final Color criticalAction;
  final Color onCriticalAction;
  final Color criticalContainer;
  final Color onCriticalContainer;

  static const NightWatchSemanticColors light = NightWatchSemanticColors(
    surfaceCard: AppColors.surfaceCard,
    surfaceContainer: AppColors.surfaceContainer,
    mutedGrey: AppColors.mutedGrey,
    secondaryAction: AppColors.secondaryAction,
    onSecondaryAction: AppColors.onSecondaryAction,
    success: AppColors.success,
    successAction: AppColors.successAction,
    onSuccessAction: AppColors.onSuccessAction,
    successContainer: AppColors.successContainer,
    onSuccessContainer: AppColors.onSuccessContainer,
    warning: AppColors.warning,
    warningContainer: AppColors.warningContainer,
    onWarningContainer: AppColors.onWarningContainer,
    critical: AppColors.critical,
    criticalAction: AppColors.criticalAction,
    onCriticalAction: AppColors.onCriticalAction,
    criticalContainer: AppColors.criticalContainer,
    onCriticalContainer: AppColors.onCriticalContainer,
  );

  @override
  NightWatchSemanticColors copyWith({
    Color? surfaceCard,
    Color? surfaceContainer,
    Color? mutedGrey,
    Color? secondaryAction,
    Color? onSecondaryAction,
    Color? success,
    Color? successAction,
    Color? onSuccessAction,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? critical,
    Color? criticalAction,
    Color? onCriticalAction,
    Color? criticalContainer,
    Color? onCriticalContainer,
  }) {
    return NightWatchSemanticColors(
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      mutedGrey: mutedGrey ?? this.mutedGrey,
      secondaryAction: secondaryAction ?? this.secondaryAction,
      onSecondaryAction: onSecondaryAction ?? this.onSecondaryAction,
      success: success ?? this.success,
      successAction: successAction ?? this.successAction,
      onSuccessAction: onSuccessAction ?? this.onSuccessAction,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      critical: critical ?? this.critical,
      criticalAction: criticalAction ?? this.criticalAction,
      onCriticalAction: onCriticalAction ?? this.onCriticalAction,
      criticalContainer: criticalContainer ?? this.criticalContainer,
      onCriticalContainer: onCriticalContainer ?? this.onCriticalContainer,
    );
  }

  @override
  NightWatchSemanticColors lerp(
    covariant ThemeExtension<NightWatchSemanticColors>? other,
    double t,
  ) {
    if (other is! NightWatchSemanticColors) return this;
    return NightWatchSemanticColors(
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceContainer: Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      mutedGrey: Color.lerp(mutedGrey, other.mutedGrey, t)!,
      secondaryAction: Color.lerp(secondaryAction, other.secondaryAction, t)!,
      onSecondaryAction:
          Color.lerp(onSecondaryAction, other.onSecondaryAction, t)!,
      success: Color.lerp(success, other.success, t)!,
      successAction: Color.lerp(successAction, other.successAction, t)!,
      onSuccessAction: Color.lerp(onSuccessAction, other.onSuccessAction, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      critical: Color.lerp(critical, other.critical, t)!,
      criticalAction: Color.lerp(criticalAction, other.criticalAction, t)!,
      onCriticalAction: Color.lerp(onCriticalAction, other.onCriticalAction, t)!,
      criticalContainer:
          Color.lerp(criticalContainer, other.criticalContainer, t)!,
      onCriticalContainer:
          Color.lerp(onCriticalContainer, other.onCriticalContainer, t)!,
    );
  }
}
