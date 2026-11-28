import 'dart:async';

import 'package:yourjournal/features/journal/domain/journal_entry.dart';
import 'package:yourjournal/features/journal/domain/journal_store.dart';
import 'package:yourjournal/features/journal/domain/mood.dart';

/// In-memory [JournalStore] for tests — no native sqlite required.
class FakeJournalStore implements JournalStore {
  final Map<String, JournalEntry> _data = {};
  final _controller = StreamController<List<JournalEntry>>.broadcast();

  List<JournalEntry> get _snapshot =>
      _data.values.where((e) => !e.isDeleted).toList();

  void _emit() => _controller.add(_snapshot);

  @override
  Stream<List<JournalEntry>> watchAll() async* {
    yield _snapshot;
    yield* _controller.stream;
  }

  @override
  Stream<List<JournalEntry>> watchByDay(DateTime day) =>
      watchAll().map((list) => list
          .where((e) =>
              e.entryDate.year == day.year &&
              e.entryDate.month == day.month &&
              e.entryDate.day == day.day)
          .toList());

  @override
  Future<JournalEntry?> getByClientId(String clientId) async => _data[clientId];

  @override
  Future<void> upsertLocal(JournalEntry entry) async {
    _data[entry.clientId] = entry.copyWith(updatedAt: DateTime.now());
    _emit();
  }

  @override
  Future<void> softDelete(String clientId) async {
    final e = _data[clientId];
    if (e != null) _data[clientId] = e.copyWith(isDeleted: true);
    _emit();
  }

  @override
  Future<void> toggleFavorite(String clientId, bool value) async {
    final e = _data[clientId];
    if (e != null) _data[clientId] = e.copyWith(isFavorite: value);
    _emit();
  }

  @override
  Future<List<JournalEntry>> dirtyEntries() async => _data.values.toList();

  @override
  Future<void> markClean(String clientId, {required int rev, String? remoteId}) async {
    final e = _data[clientId];
    if (e != null) _data[clientId] = e.copyWith(rev: rev, remoteId: remoteId);
  }

  @override
  Future<void> applyRemote(JournalEntry entry) async {
    _data[entry.clientId] = entry;
    _emit();
  }

  int get count => _snapshot.length;

  void dispose() => _controller.close();
}

JournalEntry sampleEntry({
  String clientId = 'c1',
  String title = 'A good day',
  String content = 'The sun was out.',
  Mood mood = Mood.happy,
  bool favorite = false,
  DateTime? date,
}) =>
    JournalEntry(
      clientId: clientId,
      title: title,
      content: content,
      mood: mood,
      entryDate: date ?? DateTime(2026, 11, 28),
      isFavorite: favorite,
      rev: 1,
      updatedAt: DateTime(2026, 11, 28),
    );
