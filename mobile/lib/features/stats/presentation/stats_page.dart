import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/widgets/states.dart';
import '../../journal/application/journal_providers.dart';
import '../../journal/domain/journal_entry.dart';
import '../../journal/domain/mood.dart';

/// Insights: total entries, a current writing streak, this-week activity, and a mood
/// breakdown. Richer than the original "Stats" screen but computed entirely locally.
class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(entriesStreamProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: async.when(
        loading: () => const SkeletonList(count: 4),
        error: (e, _) => ErrorState(message: '$e'),
        data: (entries) =>
            entries.isEmpty ? _empty() : _StatsBody(entries: entries),
      ),
    );
  }

  Widget _empty() => const EmptyState(
        icon: Icons.insights_rounded,
        title: 'No insights yet',
        message: 'Write a few entries to see your activity and mood trends.',
      );
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.entries});
  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = entries.length;
    final streak = _currentStreak(entries);
    final week = _weekActivity(entries);
    final moodCounts = _moodCounts(entries);
    final maxWeek = week.fold<int>(1, (m, d) => d.count > m ? d.count : m);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      children: [
        Row(
          children: [
            Expanded(child: _StatCard(label: 'Entries', value: '$total', icon: Icons.book_rounded)),
            const SizedBox(width: AppSpacing.md),
            Expanded(
                child: _StatCard(
                    label: 'Day streak',
                    value: '$streak',
                    icon: Icons.local_fire_department_rounded)),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('This week', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final d in week) _WeekBar(day: d, max: maxWeek),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('Mood breakdown', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                for (final mood in Mood.values)
                  _MoodRow(mood: mood, count: moodCounts[mood] ?? 0, total: total),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Consecutive days (ending today or yesterday) with at least one entry.
  int _currentStreak(List<JournalEntry> entries) {
    final days = entries.map((e) => AppDateUtils.dayStart(e.entryDate)).toSet();
    var streak = 0;
    var cursor = AppDateUtils.dayStart(DateTime.now());
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(cursor)) return 0;
    }
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  List<({DateTime day, int count})> _weekActivity(List<JournalEntry> entries) {
    final today = AppDateUtils.dayStart(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return List.generate(7, (i) {
      final day = monday.add(Duration(days: i));
      final count = entries
          .where((e) => AppDateUtils.isSameDay(e.entryDate, day))
          .length;
      return (day: day, count: count);
    });
  }

  Map<Mood, int> _moodCounts(List<JournalEntry> entries) {
    final map = <Mood, int>{};
    for (final e in entries) {
      map[e.mood] = (map[e.mood] ?? 0) + 1;
    }
    return map;
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.sm),
            Text(value, style: theme.textTheme.displaySmall),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _WeekBar extends StatelessWidget {
  const _WeekBar({required this.day, required this.max});
  final ({DateTime day, int count}) day;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = (day.count / max).clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${day.count}', style: theme.textTheme.labelSmall),
        const SizedBox(height: AppSpacing.xs),
        // Animated bar growth for a bit of life.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: ratio),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => Container(
            width: 18,
            height: 8 + v * 72,
            decoration: BoxDecoration(
              color: day.count == 0
                  ? theme.colorScheme.surfaceContainerHighest
                  : theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(['M', 'T', 'W', 'T', 'F', 'S', 'S'][day.day.weekday - 1],
            style: theme.textTheme.labelSmall),
      ],
    );
  }
}

class _MoodRow extends StatelessWidget {
  const _MoodRow({required this.mood, required this.count, required this.total});
  final Mood mood;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Text(mood.emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(mood.color),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(width: 28, child: Text('$count', textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
