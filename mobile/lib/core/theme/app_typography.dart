import 'package:flutter/material.dart';

/// Typography scale.
///
/// Uses a serif display face for titles (editorial, "journal" feel) and the platform
/// sans for body/UI. We rely on Flutter's bundled fonts (no network font fetch) to keep
/// builds and tests deterministic — `serif` maps to a bundled serif on each platform.
class AppTypography {
  const AppTypography._();

  static const String _serif = "serif";

  static TextTheme textTheme(Color ink, Color muted) {
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: _serif,
        fontSize: 34,
        height: 1.1,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: _serif,
        fontSize: 26,
        height: 1.15,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: TextStyle(fontSize: 17, height: 1.5, color: ink),
      bodyMedium: TextStyle(fontSize: 15, height: 1.45, color: ink),
      bodySmall: TextStyle(fontSize: 13, height: 1.4, color: muted),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: ink,
      ),
      labelSmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: muted,
      ),
    );
  }
}
