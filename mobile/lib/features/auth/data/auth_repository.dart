import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_store.dart';

/// Authenticated user (minimal view returned by the backend).
class AuthUser {
  const AuthUser({required this.id, required this.email, required this.displayName});
  final String id;
  final String email;
  final String displayName;

  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
        id: j['id'] as String,
        email: j['email'] as String,
        displayName: (j['display_name'] as String?) ?? '',
      );
}

/// Talks to the backend auth endpoints and persists tokens securely.
class AuthRepository {
  AuthRepository(this._client, this._store);

  final DioClient _client;
  final SecureStore _store;

  Future<AuthUser> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final res = await _client.dio.post('/api/v1/auth/register', data: {
        'email': email,
        'password': password,
        'display_name': displayName,
      });
      if (res.statusCode == 201) {
        // Registration doesn't return tokens; log in to obtain a session.
        await login(email: email, password: password);
        return AuthUser.fromJson(res.data as Map<String, dynamic>);
      }
      throw DioClient.fromResponse(res);
    } catch (e) {
      throw DioClient.toApiException(e);
    }
  }

  Future<AuthUser> login({required String email, required String password}) async {
    try {
      final res = await _client.dio
          .post('/api/v1/auth/login', data: {'email': email, 'password': password});
      if (res.statusCode == 200 && res.data is Map) {
        await _store.writeTokens(
          access: res.data['access_token'] as String,
          refresh: res.data['refresh_token'] as String,
        );
        return await me();
      }
      throw DioClient.fromResponse(res);
    } catch (e) {
      throw DioClient.toApiException(e);
    }
  }

  Future<AuthUser> me() async {
    final res = await _client.dio.get('/api/v1/auth/me');
    if (res.statusCode == 200 && res.data is Map) {
      return AuthUser.fromJson(res.data as Map<String, dynamic>);
    }
    throw DioClient.fromResponse(res);
  }

  Future<void> logout() async {
    final refresh = await _store.refreshToken;
    if (refresh != null && refresh.isNotEmpty) {
      try {
        await _client.dio.post('/api/v1/auth/logout', data: {'refresh_token': refresh});
      } catch (_) {/* best-effort */}
    }
    await _store.clearTokens();
  }

  Future<void> deleteAccount() async {
    final res = await _client.dio.delete('/api/v1/account');
    if (res.statusCode != 204 && res.statusCode != 200) {
      throw DioClient.fromResponse(res);
    }
    await _store.clearTokens();
  }

  Future<bool> hasSession() async {
    final token = await _store.accessToken;
    return token != null && token.isNotEmpty;
  }
}
