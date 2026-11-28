import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/journal_entry.dart';
import '../domain/mood.dart';

/// Reactive stream of all entries (source of truth = local encrypted DB).
final entriesStreamProvider = StreamProvider<List<JournalEntry>>(
  (ref) => ref.watch(journalRepositoryProvider).watchAll(),
);

/// Entries for a specific calendar day (calendar screen).
final entriesByDayProvider =
    StreamProvider.family<List<JournalEntry>, DateTime>(
  (ref, day) => ref.watch(journalRepositoryProvider).watchByDay(day),
);

/// Current search query (empty = not searching).
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Optional mood filter.
final moodFilterProvider = StateProvider<Mood?>((ref) => null);

/// Favorites-only toggle.
final favoritesOnlyProvider = StateProvider<bool>((ref) => false);

/// The filtered + searched view of entries, derived purely from the stream + filters.
/// Searching/filtering happens in memory over the already-loaded list (fast, offline).
final filteredEntriesProvider = Provider<AsyncValue<List<JournalEntry>>>((ref) {
  final async = ref.watch(entriesStreamProvider);
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final mood = ref.watch(moodFilterProvider);
  final favOnly = ref.watch(favoritesOnlyProvider);

  return async.whenData((entries) {
    return entries.where((e) {
      if (favOnly && !e.isFavorite) return false;
      if (mood != null && e.mood != mood) return false;
      if (query.isNotEmpty &&
          !e.title.toLowerCase().contains(query) &&
          !e.content.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  });
});
