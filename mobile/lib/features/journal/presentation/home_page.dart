import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/states.dart';
import '../application/journal_providers.dart';
import '../domain/journal_entry.dart';
import '../domain/mood.dart';
import 'widgets/journal_card.dart';

/// Home: the entry list with inline search, mood/favorite filters, and a staggered
/// reveal animation. Data is reactive (Drift stream) so edits appear instantly.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _searching = false;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _stopSearching() {
    setState(() => _searching = false);
    _searchController.clear();
    ref.read(searchQueryProvider.notifier).state = '';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = ref.watch(filteredEntriesProvider);
    final moodFilter = ref.watch(moodFilterProvider);
    final favOnly = ref.watch(favoritesOnlyProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.gutter,
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  hintText: 'Search your journal…',
                ),
                onChanged: (v) =>
                    ref.read(searchQueryProvider.notifier).state = v,
              )
            : const Text('YourJournal'),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              if (_searching) {
                _stopSearching();
              } else {
                setState(() => _searching = true);
              }
            },
          ),
          if (!_searching)
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push('/settings'),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/editor'),
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Write'),
      ),
      bottomNavigationBar: _BottomBar(),
      body: Column(
        children: [
          _FilterBar(moodFilter: moodFilter, favOnly: favOnly),
          Expanded(
            child: filtered.when(
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorState(message: '$e'),
              data: (entries) {
                if (entries.isEmpty) {
                  return _emptyState(context, searching: _searching);
                }
                return _EntryList(entries: entries);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context, {required bool searching}) {
    if (searching) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        message: 'Try a different word or clear the search.',
      );
    }
    return EmptyState(
      icon: Icons.auto_stories_rounded,
      title: 'Start your journal',
      message: 'Capture a thought, a mood, a moment. Your entries stay private on this device.',
      action: FilledButton.icon(
        onPressed: () => context.push('/editor'),
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Write your first entry'),
      ),
    );
  }
}

class _EntryList extends StatelessWidget {
  const _EntryList({required this.entries});
  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 96),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        // Staggered fade+slide reveal for a lively but calm list.
        return _Staggered(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: JournalCard(
              entry: entry,
              onTap: () => context.push('/entry', extra: entry),
            ),
          ),
        );
      },
    );
  }
}

class _Staggered extends StatelessWidget {
  const _Staggered({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delayMs = (index.clamp(0, 10)) * 40;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (_, t, c) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, (1 - t) * 16), child: c),
      ),
      child: child,
    );
  }
}

class _FilterBar extends ConsumerWidget {
  const _FilterBar({required this.moodFilter, required this.favOnly});
  final Mood? moodFilter;
  final bool favOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        children: [
          FilterChip(
            label: const Text('Favorites'),
            avatar: const Icon(Icons.favorite_rounded, size: 16),
            selected: favOnly,
            onSelected: (v) =>
                ref.read(favoritesOnlyProvider.notifier).state = v,
          ),
          const SizedBox(width: AppSpacing.sm),
          for (final mood in Mood.values) ...[
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: FilterChip(
                label: Text(mood.label),
                avatar: Text(mood.emoji, style: const TextStyle(fontSize: 14)),
                selected: moodFilter == mood,
                onSelected: (v) => ref.read(moodFilterProvider.notifier).state =
                    v ? mood : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.sm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _NavButton(
              icon: Icons.calendar_month_rounded,
              label: 'Calendar',
              onTap: () => context.push('/calendar'),
            ),
            _NavButton(
              icon: Icons.insights_rounded,
              label: 'Insights',
              onTap: () => context.push('/stats'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(label, style: theme.textTheme.labelLarge),
      style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onSurface),
    );
  }
}
