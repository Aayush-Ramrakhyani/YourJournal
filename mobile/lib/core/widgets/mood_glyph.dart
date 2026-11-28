import 'package:flutter/material.dart';

import '../../features/journal/domain/mood.dart';
import '../theme/app_spacing.dart';

/// A mood shown as its emoji inside a soft, color-tinted circle.
/// Used in cards, the editor, the picker, and stats for a consistent visual language.
class MoodGlyph extends StatelessWidget {
  const MoodGlyph({super.key, required this.mood, this.size = 40, this.selected = false});

  final Mood mood;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: mood.color.withValues(alpha: selected ? 0.28 : 0.16),
        border: Border.all(
          color: selected ? mood.color : Colors.transparent,
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: Text(mood.emoji, style: TextStyle(fontSize: size * 0.5)),
    );
  }
}

/// A small pill combining the glyph and the mood label.
class MoodChip extends StatelessWidget {
  const MoodChip({super.key, required this.mood});
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: mood.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(mood.emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: AppSpacing.xs),
          Text(mood.label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: mood.color)),
        ],
      ),
    );
  }
}
