import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/features/journal/application/journal_providers.dart';
import 'package:yourjournal/features/journal/domain/mood.dart';

import '../helpers/fake_journal_store.dart';

void main() {
  late ProviderContainer container;

  final entries = [
    sampleEntry(clientId: 'a', title: 'Beach trip', content: 'sunny', mood: Mood.happy, favorite: true),
    sampleEntry(clientId: 'b', title: 'Rainy monday', content: 'gloomy', mood: Mood.sad),
    sampleEntry(clientId: 'c', title: 'Work', content: 'deadline stress', mood: Mood.angry),
  ];

  setUp(() async {
    container = ProviderContainer(overrides: [
      entriesStreamProvider.overrideWith((ref) => Stream.value(entries)),
    ]);
    // Resolve the stream's first value so downstream providers see data.
    await container.read(entriesStreamProvider.future);
  });

  tearDown(() => container.dispose());

  test('no filters returns all entries', () {
    final result = container.read(filteredEntriesProvider).value!;
    expect(result.length, 3);
  });

  test('search matches title or content, case-insensitively', () {
    container.read(searchQueryProvider.notifier).state = 'SUNNY';
    expect(container.read(filteredEntriesProvider).value!.single.clientId, 'a');

    container.read(searchQueryProvider.notifier).state = 'monday';
    expect(container.read(filteredEntriesProvider).value!.single.clientId, 'b');
  });

  test('mood filter narrows results', () {
    container.read(moodFilterProvider.notifier).state = Mood.angry;
    expect(container.read(filteredEntriesProvider).value!.single.clientId, 'c');
  });

  test('favorites-only filter works', () {
    container.read(favoritesOnlyProvider.notifier).state = true;
    final result = container.read(filteredEntriesProvider).value!;
    expect(result.length, 1);
    expect(result.single.clientId, 'a');
  });
}
