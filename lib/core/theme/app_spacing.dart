import 'package:material_ui/material_ui.dart';

/// 8px base spacing grid, border radii, touch targets, and motion constants
/// derived from the NightWatch Stitch design system.
abstract final class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double section = 32.0;
  static const double pageMargin = 20.0;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: pageMargin,
    vertical: xl,
  );

  static const EdgeInsets cardPadding = EdgeInsets.all(lg);
  static const EdgeInsets cardPaddingLarge = EdgeInsets.all(xl);
}

abstract final class AppRadii {
  static const double sm = 8.0;
  static const double defaultRadius = 12.0;
  static const double md = 14.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double full = 9999.0;

  static const BorderRadius cardBorderRadius = BorderRadius.all(
    Radius.circular(lg),
  );
  static const BorderRadius cardLargeBorderRadius = BorderRadius.all(
    Radius.circular(xl),
  );
  static const BorderRadius buttonBorderRadius = BorderRadius.all(
    Radius.circular(md),
  );
  static const BorderRadius inputBorderRadius = BorderRadius.all(
    Radius.circular(md),
  );
  static const BorderRadius pillBorderRadius = BorderRadius.all(
    Radius.circular(full),
  );
}

abstract final class AppSizing {
  static const double minTouchTarget = 48.0;
  static const double backButtonMinHeight = 44.0;
  static const double inputMinHeight = 48.0;
  static const double primaryButtonMinHeight = 56.0;
  static const double elderlyActionMinHeight = 64.0;
  static const double maxPhoneContentWidth = 448.0;
}

abstract final class AppMotion {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Duration surfaceExit = Duration(milliseconds: 160);
  static const Curve stateCurve = Curves.easeOut;
  static const Curve enterCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve exitCurve = Cubic(0.3, 0.0, 1.0, 1.0);
}
