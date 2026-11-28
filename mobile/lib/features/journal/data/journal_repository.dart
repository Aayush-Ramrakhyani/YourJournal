import 'package:drift/drift.dart';

import '../domain/journal_entry.dart';
import '../domain/journal_store.dart';
import '../domain/mood.dart';
import 'local/app_database.dart';

/// Offline-first repository: the local encrypted DB is the single source of truth.
///
/// All reads are reactive Drift streams, so the UI updates automatically on any change
/// — this removes the original app's pattern of re-querying `getAllEntries()` on every
/// rebuild. Writes stamp `updatedAt` and mark rows `dirty` for the sync engine.
class JournalRepository implements JournalStore {
  JournalRepository(this._db);

  final AppDatabase _db;

  JournalEntry _toDomain(Entry row) => JournalEntry(
        clientId: row.clientId,
        title: row.title,
        content: row.content,
        mood: Mood.fromId(row.mood),
        entryDate: DateTime.fromMillisecondsSinceEpoch(row.entryDateMs),
        isFavorite: row.isFavorite,
        rev: row.rev,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAtMs),
        isDeleted: row.isDeleted,
        remoteId: row.remoteId,
      );

  /// Live stream of all non-deleted entries, newest day first.
  @override
  Stream<List<JournalEntry>> watchAll() {
    final query = _db.select(_db.entries)
      ..where((t) => t.isDeleted.equals(false))
      ..orderBy([
        (t) => OrderingTerm(expression: t.dayBucketMs, mode: OrderingMode.desc),
        (t) => OrderingTerm(expression: t.updatedAtMs, mode: OrderingMode.desc),
      ]);
    return query.watch().map((rows) => rows.map(_toDomain).toList());
  }

  /// Live stream of entries for a single calendar day (used by the calendar screen).
  @override
  Stream<List<JournalEntry>> watchByDay(DateTime day) {
    final bucket =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch;
    final query = _db.select(_db.entries)
      ..where((t) => t.isDeleted.equals(false) & t.dayBucketMs.equals(bucket))
      ..orderBy(
          [(t) => OrderingTerm(expression: t.entryDateMs, mode: OrderingMode.desc)]);
    return query.watch().map((rows) => rows.map(_toDomain).toList());
  }

  @override
  Future<JournalEntry?> getByClientId(String clientId) async {
    final row = await (_db.select(_db.entries)
          ..where((t) => t.clientId.equals(clientId)))
        .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  /// Inserts or replaces an entry from a local edit (marks it dirty + bumps updatedAt).
  @override
  Future<void> upsertLocal(JournalEntry entry) async {
    await _db.into(_db.entries).insertOnConflictUpdate(
          EntriesCompanion.insert(
            clientId: entry.clientId,
            title: entry.title,
            content: Value(entry.content),
            mood: Value(entry.mood.id),
            entryDateMs: entry.entryDateMs,
            dayBucketMs: entry.dayBucketMs,
            isFavorite: Value(entry.isFavorite),
            isDeleted: Value(entry.isDeleted),
            rev: Value(entry.rev),
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            remoteId: Value(entry.remoteId),
            dirty: const Value(true),
          ),
        );
  }

  /// Soft-deletes so the tombstone can sync to other devices.
  @override
  Future<void> softDelete(String clientId) async {
    await (_db.update(_db.entries)..where((t) => t.clientId.equals(clientId)))
        .write(
      EntriesCompanion(
        isDeleted: const Value(true),
        dirty: const Value(true),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<void> toggleFavorite(String clientId, bool value) async {
    await (_db.update(_db.entries)..where((t) => t.clientId.equals(clientId)))
        .write(
      EntriesCompanion(
        isFavorite: Value(value),
        dirty: const Value(true),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  /// Rows with un-pushed local changes (for the sync engine).
  @override
  Future<List<JournalEntry>> dirtyEntries() async {
    final rows =
        await (_db.select(_db.entries)..where((t) => t.dirty.equals(true))).get();
    return rows.map(_toDomain).toList();
  }

  @override
  Future<void> markClean(String clientId, {required int rev, String? remoteId}) async {
    await (_db.update(_db.entries)..where((t) => t.clientId.equals(clientId)))
        .write(EntriesCompanion(
      dirty: const Value(false),
      rev: Value(rev),
      remoteId: Value(remoteId),
    ));
  }

  /// Applies a server version during sync pull (overwrites local, marks clean).
  @override
  Future<void> applyRemote(JournalEntry entry) async {
    await _db.into(_db.entries).insertOnConflictUpdate(
          EntriesCompanion.insert(
            clientId: entry.clientId,
            title: entry.title,
            content: Value(entry.content),
            mood: Value(entry.mood.id),
            entryDateMs: entry.entryDateMs,
            dayBucketMs: entry.dayBucketMs,
            isFavorite: Value(entry.isFavorite),
            isDeleted: Value(entry.isDeleted),
            rev: Value(entry.rev),
            updatedAtMs: entry.updatedAt.millisecondsSinceEpoch,
            remoteId: Value(entry.remoteId),
            dirty: const Value(false),
          ),
        );
  }
}
