import 'package:dio/dio.dart';

import '../config/env.dart';
import '../storage/secure_store.dart';
import 'api_exception.dart';

/// Configures a [Dio] instance for the optional sync backend.
///
/// - Attaches the bearer access token to every request.
/// - On a 401, transparently refreshes the token once (using the stored refresh token
///   with rotation) and retries; if that fails, clears the session.
/// - Enforces HTTPS in release-style usage (the base URL must be provided via
///   --dart-define and should be https in production).
class DioClient {
  DioClient(this._store) : dio = Dio(_baseOptions()) {
    dio.interceptors.add(_authInterceptor());
  }

  final SecureStore _store;
  final Dio dio;

  static BaseOptions _baseOptions() => BaseOptions(
        baseUrl: Env.apiBaseUrl,
        connectTimeout: Env.apiTimeout,
        receiveTimeout: Env.apiTimeout,
        sendTimeout: Env.apiTimeout,
        headers: {'Content-Type': 'application/json'},
        validateStatus: (s) => s != null && s < 500,
      );

  InterceptorsWrapper _authInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _store.accessToken;
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onResponse: (response, handler) async {
        if (response.statusCode == 401 &&
            response.requestOptions.extra['retried'] != true) {
          final refreshed = await _tryRefresh();
          if (refreshed) {
            final opts = response.requestOptions..extra['retried'] = true;
            final token = await _store.accessToken;
            opts.headers['Authorization'] = 'Bearer $token';
            try {
              final retry = await dio.fetch(opts);
              return handler.resolve(retry);
            } catch (_) {
              // fall through to normal handling
            }
          } else {
            await _store.clearTokens();
          }
        }
        handler.next(response);
      },
    );
  }

  Future<bool> _tryRefresh() async {
    final refresh = await _store.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      // Bare Dio (no interceptor) to avoid recursion.
      final raw = Dio(_baseOptions());
      final res = await raw.post('/api/v1/auth/refresh',
          data: {'refresh_token': refresh});
      if (res.statusCode == 200 && res.data is Map) {
        await _store.writeTokens(
          access: res.data['access_token'] as String,
          refresh: res.data['refresh_token'] as String,
        );
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Builds an [ApiException] from a non-2xx [Response] (validateStatus lets <500
  /// through so handlers can read the body).
  static ApiException fromResponse(Response res) {
    final data = res.data;
    final detail = (data is Map && data['detail'] is String)
        ? data['detail'] as String
        : 'Request failed (${res.statusCode}).';
    return ApiException(detail,
        statusCode: res.statusCode,
        code: (data is Map && data['error'] is String) ? data['error'] as String : null);
  }

  /// Maps Dio errors/non-2xx responses to a clean [ApiException].
  static ApiException toApiException(Object error) {
    if (error is DioException) {
      final res = error.response;
      final data = res?.data;
      final detail = (data is Map && data['detail'] is String)
          ? data['detail'] as String
          : 'Network error. Please try again.';
      return ApiException(detail,
          statusCode: res?.statusCode,
          code: (data is Map && data['error'] is String) ? data['error'] as String : null);
    }
    return ApiException('Unexpected error. Please try again.');
  }
}
