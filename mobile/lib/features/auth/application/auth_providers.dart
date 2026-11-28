import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(dioClientProvider),
    ref.watch(secureStoreProvider),
  ),
);

@immutable
class AuthState {
  const AuthState({this.user, this.loading = false, this.error});
  final AuthUser? user;
  final bool loading;
  final String? error;

  bool get isAuthenticated => user != null;

  AuthState copyWith({AuthUser? user, bool? loading, String? error, bool clearUser = false}) =>
      AuthState(
        user: clearUser ? null : (user ?? this.user),
        loading: loading ?? this.loading,
        error: error,
      );
}

/// Manages the optional cloud session. The app is fully usable signed-out; this only
/// gates sync/backup.
class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repo) : super(const AuthState()) {
    _restore();
  }

  final AuthRepository _repo;

  Future<void> _restore() async {
    if (!await _repo.hasSession()) return;
    try {
      state = state.copyWith(user: await _repo.me());
    } catch (_) {
      // Stale/expired session; stay signed-out silently.
    }
  }

  Future<bool> login(String email, String password) =>
      _run(() => _repo.login(email: email, password: password));

  Future<bool> register(String email, String password, String name) =>
      _run(() => _repo.register(email: email, password: password, displayName: name));

  Future<bool> _run(Future<AuthUser> Function() action) async {
    state = state.copyWith(loading: true, error: null);
    try {
      final user = await action();
      state = AuthState(user: user);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(loading: false, error: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(loading: false, error: 'Something went wrong.');
      return false;
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AuthState();
  }

  Future<bool> deleteAccount() async {
    try {
      await _repo.deleteAccount();
      state = const AuthState();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref.watch(authRepositoryProvider)),
);
