import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../core/storage/secure_store.dart';
import '../features/journal/data/local/app_database.dart';
import 'app.dart';

/// Async startup: unlock/open the encrypted database (keyed from the OS keystore)
/// before building the UI, then inject it via a provider override. Keeping this out
/// of the widget tree means the rest of the app can treat the DB as always-ready.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final secureStore = SecureStore();
  final dbKey = await secureStore.getOrCreateDbKey();
  final database = AppDatabase.encrypted(dbKey);

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        secureStoreProvider.overrideWithValue(secureStore),
      ],
      child: const YourJournalApp(),
    ),
  );
}
