import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/core/constants/app_constants.dart';
import 'package:yourjournal/features/journal/application/editor_controller.dart';
import 'package:yourjournal/features/journal/domain/mood.dart';

import '../helpers/fake_journal_store.dart';

void main() {
  late FakeJournalStore store;

  setUp(() => store = FakeJournalStore());
  tearDown(() => store.dispose());

  test('a new editor cannot save an empty (untitled) entry', () async {
    final c = EditorController(store);
    expect(c.state.canSave, isFalse);
    expect(await c.save(), isFalse);
    expect(store.count, 0);
  });

  test('setting a title enables save and persists', () async {
    final c = EditorController(store);
    c.setTitle('My first entry');
    c.setContent('Hello world');
    expect(c.state.canSave, isTrue);
    expect(await c.save(), isTrue);
    expect(store.count, 1);
    expect(c.state.saveStatus, SaveStatus.saved);
  });

  test('autosave is debounced and fires only after the window', () async {
    final c = EditorController(store);
    c.setTitle('Draft');
    // Immediately after typing, nothing persisted yet (debounce pending).
    expect(store.count, 0);
    await Future<void>.delayed(
        AppConstants.autosaveDebounce + const Duration(milliseconds: 150));
    expect(store.count, 1);
  });

  test('editing an existing entry keeps its clientId (no duplicate)', () async {
    final existing = sampleEntry(clientId: 'keep-me', title: 'Original');
    await store.upsertLocal(existing);

    final c = EditorController(store, existing: existing);
    expect(c.state.isNew, isFalse);
    c.setTitle('Edited');
    c.setMood(Mood.sad);
    await c.save();

    expect(store.count, 1);
    final saved = await store.getByClientId('keep-me');
    expect(saved!.title, 'Edited');
    expect(saved.mood, Mood.sad);
  });
}
