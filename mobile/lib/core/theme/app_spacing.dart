/// Spacing & radius tokens on a consistent 4-pt scale.
///
/// Replaces the original app's ad-hoc, repeated magic numbers with a single source
/// of truth so spacing stays rhythmic across every screen.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  // Corner radii
  static const double radiusSm = 8;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double radiusPill = 999;

  // Page gutter
  static const double gutter = 20;
}
