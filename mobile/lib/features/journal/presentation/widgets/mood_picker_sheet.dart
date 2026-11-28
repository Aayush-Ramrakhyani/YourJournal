import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/mood_glyph.dart';
import '../../domain/mood.dart';

/// Bottom sheet to choose a mood. Returns the selected [Mood].
Future<Mood?> showMoodPicker(BuildContext context, Mood current) {
  return showModalBottomSheet<Mood>(
    context: context,
    builder: (ctx) => _MoodPickerSheet(current: current),
  );
}

class _MoodPickerSheet extends StatelessWidget {
  const _MoodPickerSheet({required this.current});
  final Mood current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How are you feeling?', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: AppSpacing.md,
              crossAxisSpacing: AppSpacing.md,
              childAspectRatio: 1.1,
              children: [
                for (final mood in Mood.values)
                  _MoodOption(
                    mood: mood,
                    selected: mood == current,
                    onTap: () => Navigator.pop(context, mood),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodOption extends StatelessWidget {
  const _MoodOption({required this.mood, required this.selected, required this.onTap});
  final Mood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          color: selected
              ? mood.color.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHighest,
          border: Border.all(
            color: selected ? mood.color : theme.colorScheme.outline,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MoodGlyph(mood: mood, size: 40, selected: selected),
            const SizedBox(height: AppSpacing.xs),
            Text(mood.label, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}
