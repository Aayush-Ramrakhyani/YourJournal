import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../settings/application/settings_providers.dart';
import '../data/sync_service.dart';

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    ref.watch(dioClientProvider),
    ref.watch(journalRepositoryProvider),
  ),
);

@immutable
class SyncUiState {
  const SyncUiState({this.running = false, this.lastResult, this.error, this.lastSyncMs});
  final bool running;
  final SyncResult? lastResult;
  final String? error;
  final int? lastSyncMs;
}

class SyncController extends StateNotifier<SyncUiState> {
  SyncController(this._ref) : super(const SyncUiState());

  final Ref _ref;

  Future<void> syncNow() async {
    if (state.running) return;
    state = const SyncUiState(running: true);
    final settings = _ref.read(settingsRepositoryProvider);
    try {
      final sinceMs =
          int.tryParse(await settings.get(AppConstants.kLastSyncMs) ?? '0') ?? 0;
      final result = await _ref.read(syncServiceProvider).sync(sinceMs: sinceMs);
      final now = DateTime.now().millisecondsSinceEpoch;
      await settings.set(AppConstants.kLastSyncMs, now.toString());
      state = SyncUiState(lastResult: result, lastSyncMs: now);
    } on ApiException catch (e) {
      state = SyncUiState(error: e.message);
    } catch (_) {
      state = const SyncUiState(error: 'Sync failed. Check your connection.');
    }
  }
}

final syncControllerProvider =
    StateNotifierProvider<SyncController, SyncUiState>(
  (ref) => SyncController(ref),
);
