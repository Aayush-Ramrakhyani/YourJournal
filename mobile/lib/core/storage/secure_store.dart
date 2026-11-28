import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Thin wrapper over the OS keystore (Keychain / Keystore-backed) for secrets:
/// the database encryption key and auth tokens. Nothing sensitive is kept in plain
/// shared-preferences or inside the (encrypted) DB itself.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  final FlutterSecureStorage _storage;

  /// Returns the DB encryption key, generating and persisting a 256-bit random key on
  /// first launch. The key never leaves the keystore.
  Future<String> getOrCreateDbKey() async {
    final existing = await _storage.read(key: AppConstants.kDbEncryptionKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final key = _randomKey();
    await _storage.write(key: AppConstants.kDbEncryptionKey, value: key);
    return key;
  }

  Future<void> writeTokens({required String access, required String refresh}) async {
    await _storage.write(key: AppConstants.kAccessToken, value: access);
    await _storage.write(key: AppConstants.kRefreshToken, value: refresh);
  }

  Future<String?> get accessToken => _storage.read(key: AppConstants.kAccessToken);
  Future<String?> get refreshToken => _storage.read(key: AppConstants.kRefreshToken);

  Future<void> clearTokens() async {
    await _storage.delete(key: AppConstants.kAccessToken);
    await _storage.delete(key: AppConstants.kRefreshToken);
  }

  static String _randomKey() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(32, (_) => rnd.nextInt(256));
    return base64Url.encode(bytes);
  }
}
