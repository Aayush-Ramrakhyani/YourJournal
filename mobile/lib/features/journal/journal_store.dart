import 'journal_entry.dart';

/// Abstraction over journal persistence.
///
/// Controllers and the sync engine depend on this interface rather than the concrete
/// Drift-backed [JournalRepository], which keeps the UI/business logic decoupled from
/// the database and makes everything testable with lightweight fakes.
abstract class JournalStore {
  Stream<List<JournalEntry>> watchAll();
  Stream<List<JournalEntry>> watchByDay(DateTime day);
  Future<JournalEntry?> getByClientId(String clientId);
  Future<void> upsertLocal(JournalEntry entry);
  Future<void> softDelete(String clientId);
  Future<void> toggleFavorite(String clientId, bool value);
  Future<List<JournalEntry>> dirtyEntries();
  Future<void> markClean(String clientId, {required int rev, String? remoteId});
  Future<void> applyRemote(JournalEntry entry);
}
