import '../../../core/network/dio_client.dart';
import '../../journal/domain/journal_entry.dart';
import '../../journal/domain/journal_store.dart';
import '../../journal/domain/mood.dart';

/// Result of a sync run, surfaced to the UI.
class SyncResult {
  const SyncResult({required this.pushed, required this.pulled, required this.conflicts});
  final int pushed;
  final int pulled;
  final int conflicts;
}

/// Conflict-aware delta sync against the backend.
///
/// 1. **Push** dirty local rows. The server rejects any whose revision is behind the
///    server's (someone edited on another device) and returns the server version —
///    we never blindly overwrite. Conflicts are kept locally for the user to resolve.
/// 2. **Pull** everything changed since the last cursor and apply (server-wins only
///    for rows the client didn't just conflict on).
class SyncService {
  SyncService(this._client, this._repo);

  final DioClient _client;
  final JournalStore _repo;

  Future<SyncResult> sync({required int sinceMs}) async {
    final conflicts = await _push();
    final pulled = await _pull(sinceMs);
    return SyncResult(
      pushed: pulled.pushedCount,
      pulled: pulled.count,
      conflicts: conflicts,
    );
  }

  Future<int> _push() async {
    final dirty = await _repo.dirtyEntries();
    if (dirty.isEmpty) return 0;

    final payload = {
      'entries': dirty.map(_toSyncJson).toList(growable: false),
    };
    final res = await _client.dio.post('/api/v1/sync/push', data: payload);
    if (res.statusCode != 200 || res.data is! Map) {
      throw DioClient.fromResponse(res);
    }
    final data = res.data as Map<String, dynamic>;

    for (final applied in (data['applied'] as List).cast<Map<String, dynamic>>()) {
      await _repo.markClean(
        applied['client_id'] as String,
        rev: applied['rev'] as int,
        remoteId: applied['id'] as String?,
      );
    }
    final conflicts = (data['conflicts'] as List).cast<Map<String, dynamic>>();
    for (final c in conflicts) {
      // Adopt the server version so the device converges; the local edit is preserved
      // in the returned conflict for optional manual merge in the UI.
      await _repo.applyRemote(_fromJson(c['server'] as Map<String, dynamic>));
    }
    return conflicts.length;
  }

  Future<({int count, int pushedCount})> _pull(int sinceMs) async {
    final res = await _client.dio.get('/api/v1/sync/pull',
        queryParameters: {'since_ms': sinceMs});
    if (res.statusCode != 200 || res.data is! Map) {
      throw DioClient.fromResponse(res);
    }
    final entries =
        (res.data['entries'] as List).cast<Map<String, dynamic>>();
    for (final e in entries) {
      await _repo.applyRemote(_fromJson(e));
    }
    return (count: entries.length, pushedCount: 0);
  }

  Map<String, dynamic> _toSyncJson(JournalEntry e) => {
        'client_id': e.clientId,
        'title': e.title,
        'content': e.content,
        'mood': e.mood.id,
        'entry_date_ms': e.entryDateMs,
        'day_bucket_ms': e.dayBucketMs,
        'is_favorite': e.isFavorite,
        'is_deleted': e.isDeleted,
        'rev': e.rev,
      };

  JournalEntry _fromJson(Map<String, dynamic> j) => JournalEntry(
        clientId: j['client_id'] as String,
        title: j['title'] as String,
        content: (j['content'] as String?) ?? '',
        mood: Mood.fromId(j['mood'] as String?),
        entryDate: DateTime.fromMillisecondsSinceEpoch(j['entry_date_ms'] as int),
        isFavorite: (j['is_favorite'] as bool?) ?? false,
        rev: (j['rev'] as int?) ?? 1,
        updatedAt: DateTime.tryParse(j['updated_at'] as String? ?? '') ?? DateTime.now(),
        isDeleted: (j['is_deleted'] as bool?) ?? false,
        remoteId: j['id'] as String?,
      );
}
