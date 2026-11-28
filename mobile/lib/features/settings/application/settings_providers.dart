import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers.dart';
import '../data/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

/// Theme mode, persisted to the kv table. Defaults to system.
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._repo) : super(ThemeMode.system) {
    _load();
  }

  final SettingsRepository _repo;

  Future<void> _load() async {
    final raw = await _repo.get(AppConstants.kThemeMode);
    state = switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await _repo.set(AppConstants.kThemeMode, mode.name);
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(ref.watch(settingsRepositoryProvider)),
);

/// App-lock toggle (biometric/device credential gate on launch).
class AppLockController extends StateNotifier<bool> {
  AppLockController(this._repo) : super(false) {
    _load();
  }

  final SettingsRepository _repo;

  Future<void> _load() async {
    state = (await _repo.get(AppConstants.kAppLockEnabled)) == 'true';
  }

  Future<void> set(bool enabled) async {
    state = enabled;
    await _repo.set(AppConstants.kAppLockEnabled, enabled.toString());
  }
}

final appLockProvider = StateNotifierProvider<AppLockController, bool>(
  (ref) => AppLockController(ref.watch(settingsRepositoryProvider)),
);
