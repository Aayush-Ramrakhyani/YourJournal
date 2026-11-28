import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// The six moods, preserved exactly from the original app (same stored `name` values,
/// so any legacy data remains interpretable). Each mood carries its emoji, a label,
/// and a palette color used consistently across the UI.
enum Mood {
  neutral('neutral', '😐', 'Neutral', AppColors.moodNeutral),
  happy('happy', '🙂', 'Happy', AppColors.moodHappy),
  veryHappy('veryHappy', '😊', 'Very happy', AppColors.moodVeryHappy),
  sad('sad', '🙁', 'Sad', AppColors.moodSad),
  angry('angry', '😡', 'Angry', AppColors.moodAngry),
  crying('crying', '😭', 'Crying', AppColors.moodCrying);

  const Mood(this.id, this.emoji, this.label, this.color);

  /// Stored identifier (matches the original `Emoji.name` values).
  final String id;
  final String emoji;
  final String label;
  final Color color;

  /// Parses a stored id back to a [Mood], defaulting to [Mood.neutral] for unknown
  /// values (robust against corrupt/legacy rows — the original crashed on these paths).
  static Mood fromId(String? id) {
    for (final m in Mood.values) {
      if (m.id == id) return m;
    }
    return Mood.neutral;
  }
}
