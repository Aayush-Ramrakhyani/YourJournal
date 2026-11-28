import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/journal/data/journal_repository.dart';
import '../features/journal/data/local/app_database.dart';
import '../features/journal/domain/journal_store.dart';
import 'network/dio_client.dart';
import 'storage/secure_store.dart';

/// Infrastructure providers.
///
/// [databaseProvider] is intentionally left unimplemented and **overridden at
/// bootstrap** with the concrete encrypted database (and overridden with an in-memory
/// DB in tests). This keeps async startup out of the widget tree and makes the whole
/// data layer trivially testable.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden at bootstrap'),
);

final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());

final journalRepositoryProvider = Provider<JournalStore>(
  (ref) => JournalRepository(ref.watch(databaseProvider)),
);

final dioClientProvider = Provider<DioClient>(
  (ref) => DioClient(ref.watch(secureStoreProvider)),
);
