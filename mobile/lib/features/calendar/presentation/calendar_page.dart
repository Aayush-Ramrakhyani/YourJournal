import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/widgets/states.dart';
import '../../journal/application/journal_providers.dart';
import '../../journal/presentation/editor_page.dart';
import '../../journal/presentation/widgets/journal_card.dart';

/// Calendar browsing: days containing entries are marked; selecting a day lists its
/// entries and offers a quick "add for this day" shortcut.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = AppDateUtils.dayStart(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allAsync = ref.watch(entriesStreamProvider);
    final dayEntries = ref.watch(entriesByDayProvider(_selectedDay));

    // Build the set of day-buckets that have entries, for the marker dots.
    final markedDays = allAsync.maybeWhen(
      data: (entries) => entries.map((e) => e.dayBucketMs).toSet(),
      orElse: () => <int>{},
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(AppSpacing.gutter),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: TableCalendar<void>(
                firstDay: DateTime.utc(2016),
                lastDay: DateTime.utc(2100),
                focusedDay: _focusedDay,
                selectedDayPredicate: (d) => AppDateUtils.isSameDay(d, _selectedDay),
                calendarFormat: CalendarFormat.month,
                availableGestures: AvailableGestures.horizontalSwipe,
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                ),
                eventLoader: (day) {
                  final bucket =
                      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch;
                  return markedDays.contains(bucket) ? const [null] : const [];
                },
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.3),
                    shape: BoxShape.circle,
                  ),
                  selectedDecoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  markerDecoration: BoxDecoration(
                    color: theme.colorScheme.secondary,
                    shape: BoxShape.circle,
                  ),
                ),
                onDaySelected: (selected, focused) => setState(() {
                  _selectedDay = AppDateUtils.dayStart(selected);
                  _focusedDay = focused;
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: Row(
              children: [
                Expanded(
                  child: Text(AppDateUtils.fullDate(_selectedDay),
                      style: theme.textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/editor',
                      extra: EditorArgs(seedDate: _selectedDay)),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          Expanded(
            child: dayEntries.when(
              loading: () => const SkeletonList(count: 3),
              error: (e, _) => ErrorState(message: '$e'),
              data: (entries) => entries.isEmpty
                  ? const EmptyState(
                      icon: Icons.event_note_rounded,
                      title: 'No entries',
                      message: 'Nothing written on this day yet.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 0,
                          AppSpacing.gutter, AppSpacing.xxl),
                      itemCount: entries.length,
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: JournalCard(
                          entry: entries[i],
                          showDate: false,
                          onTap: () => context.push('/entry', extra: entries[i]),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
