import 'package:flutter/material.dart';

/// Design-system color tokens.
///
/// Visual identity: a calm "paper & ink" editorial journal. Warm off-white paper in
/// light mode, deep ink-navy at night, with a distinctive muted **marigold** accent
/// (deliberately *not* the generic purple/blue gradient look). Mood hues form a small,
/// consistent sub-palette used across cards, the picker, and stats.
class AppColors {
  const AppColors._();

  // Brand accent
  static const marigold = Color(0xFFE0A458);
  static const marigoldDark = Color(0xFFE6B566);

  // Light ("paper")
  static const paper = Color(0xFFFAF7F0);
  static const paperSurface = Color(0xFFFFFFFF);
  static const paperSurfaceAlt = Color(0xFFF2ECE0);
  static const ink = Color(0xFF1F2430);
  static const inkMuted = Color(0xFF5B6270);
  static const paperBorder = Color(0xFFE6DFD2);

  // Dark ("ink night")
  static const night = Color(0xFF12151C);
  static const nightSurface = Color(0xFF1A1F29);
  static const nightSurfaceAlt = Color(0xFF222836);
  static const nightInk = Color(0xFFECE7DD);
  static const nightInkMuted = Color(0xFF9AA1B0);
  static const nightBorder = Color(0xFF2B313D);

  // Semantic
  static const danger = Color(0xFFD9534F);
  static const success = Color(0xFF4E9A6B);

  /// Mood palette — one calm hue per mood, shared everywhere.
  static const moodNeutral = Color(0xFF8B93A5);
  static const moodHappy = Color(0xFFE0A458);
  static const moodVeryHappy = Color(0xFF4E9A6B);
  static const moodSad = Color(0xFF6C8EBF);
  static const moodAngry = Color(0xFFC46A5A);
  static const moodCrying = Color(0xFF7E6CBF);
}
