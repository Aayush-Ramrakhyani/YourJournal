/// App-wide constants and secure-storage keys.
class AppConstants {
  const AppConstants._();

  static const String appName = 'YourJournal';

  // flutter_secure_storage keys
  static const String kDbEncryptionKey = 'yj_db_key_v1';
  static const String kAccessToken = 'yj_access_token';
  static const String kRefreshToken = 'yj_refresh_token';
  static const String kAppLockEnabled = 'yj_app_lock_enabled';

  // shared prefs-style settings persisted in the DB kv table
  static const String kThemeMode = 'theme_mode';
  static const String kLastSyncMs = 'last_sync_ms';

  // limits mirrored from backend validation
  static const int maxTitleLength = 200;
  static const int maxContentLength = 50000;

  /// Debounce window for editor autosave.
  static const Duration autosaveDebounce = Duration(milliseconds: 700);
}
