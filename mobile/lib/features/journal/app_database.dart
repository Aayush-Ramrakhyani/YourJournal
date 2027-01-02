import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';

part 'app_database.g.dart';

/// Journal entries table. Mirrors the sync-aware domain model.
class Entries extends Table {
  TextColumn get clientId => text()();
  TextColumn get title => text().withLength(min: 0, max: 200)();
  TextColumn get content => text().withDefault(const Constant(''))();
  TextColumn get mood => text().withDefault(const Constant('neutral'))();
  IntColumn get entryDateMs => integer()();
  IntColumn get dayBucketMs => integer()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  IntColumn get rev => integer().withDefault(const Constant(1))();
  IntColumn get updatedAtMs => integer()();
  TextColumn get remoteId => text().nullable()();

  /// True when there are local changes not yet pushed to the server.
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {clientId};
}

/// Simple key/value store for app settings (theme, last-sync cursor, etc.).
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Entries, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Opens the real, SQLCipher-encrypted on-device database.
  ///
  /// The [encryptionKey] is a high-entropy secret kept in the OS keystore
  /// (flutter_secure_storage), never in the DB or source. The file lives in the app's
  /// private documents directory — fixing the original app's world-readable
  /// external-storage defect.
  factory AppDatabase.encrypted(String encryptionKey) {
    return AppDatabase(_openEncrypted(encryptionKey));
  }

  @override
  int get schemaVersion => 1;

  static LazyDatabase _openEncrypted(String key) {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'yourjournal.db.enc'));

      if (Platform.isAndroid) {
        await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
        // Route sqlite3 through the bundled SQLCipher build on Android.
        // (iOS/macOS link SQLCipher directly, so no override is needed there.)
        open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
      }

      return NativeDatabase.createInBackground(
        file,
        setup: (db) {
          // Unlock/enable encryption before any other statement.
          final escaped = key.replaceAll("'", "''");
          db.execute("PRAGMA key = '$escaped';");
          db.execute('PRAGMA cipher_memory_security = ON;');
          // Fail fast if the key is wrong / file is not a cipher DB.
          db.execute('PRAGMA user_version;');
        },
      );
    });
  }
}
