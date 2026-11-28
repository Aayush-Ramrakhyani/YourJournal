import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_store.dart';
import '../domain/mood.dart';

/// Editor state for creating or editing a single entry, with debounced autosave.
@immutable
class EditorState {
  const EditorState({
    required this.entry,
    required this.isNew,
    this.saveStatus = SaveStatus.idle,
    this.hasChanges = false,
  });

  final JournalEntry entry;
  final bool isNew;
  final SaveStatus saveStatus;
  final bool hasChanges;

  bool get canSave => entry.title.trim().isNotEmpty;

  EditorState copyWith({
    JournalEntry? entry,
    SaveStatus? saveStatus,
    bool? hasChanges,
  }) =>
      EditorState(
        entry: entry ?? this.entry,
        isNew: isNew,
        saveStatus: saveStatus ?? this.saveStatus,
        hasChanges: hasChanges ?? this.hasChanges,
      );
}

enum SaveStatus { idle, saving, saved, error }

/// Controls editor state + autosave. Autosave is **debounced** and **guards against
/// outdated writes**: only a non-empty title triggers persistence, and each edit
/// cancels the previous pending save so a stale timer can't overwrite newer content.
class EditorController extends StateNotifier<EditorState> {
  EditorController(this._repo, {JournalEntry? existing})
      : super(
          EditorState(
            entry: existing ?? _blankEntry(),
            isNew: existing == null,
          ),
        );

  final JournalStore _repo;
  Timer? _debounce;

  static JournalEntry _blankEntry() => JournalEntry(
        clientId: _newClientId(),
        title: '',
        content: '',
        mood: Mood.happy,
        entryDate: DateTime.now(),
        isFavorite: false,
        rev: 1,
        updatedAt: DateTime.now(),
      );

  static String _newClientId() {
    final rnd = Random();
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final suffix = List.generate(8, (_) => rnd.nextInt(16).toRadixString(16)).join();
    return 'c_${ts}_$suffix';
  }

  void setTitle(String value) {
    state = state.copyWith(
      entry: state.entry.copyWith(title: value),
      hasChanges: true,
    );
    _scheduleAutosave();
  }

  void setContent(String value) {
    state = state.copyWith(
      entry: state.entry.copyWith(content: value),
      hasChanges: true,
    );
    _scheduleAutosave();
  }

  void setMood(Mood mood) {
    state = state.copyWith(
      entry: state.entry.copyWith(mood: mood),
      hasChanges: true,
    );
    _scheduleAutosave();
  }

  void setDate(DateTime date) {
    state = state.copyWith(
      entry: state.entry.copyWith(entryDate: date),
      hasChanges: true,
    );
    _scheduleAutosave();
  }

  void _scheduleAutosave() {
    _debounce?.cancel();
    if (!state.canSave) return; // never autosave an untitled draft
    _debounce = Timer(AppConstants.autosaveDebounce, () => save(silent: true));
  }

  /// Persists the current entry. Returns true on success. [silent] skips the
  /// "saved" flash used by the explicit Save button.
  Future<bool> save({bool silent = false}) async {
    _debounce?.cancel();
    if (!state.canSave) return false;
    state = state.copyWith(saveStatus: SaveStatus.saving);
    try {
      await _repo.upsertLocal(state.entry);
      state = state.copyWith(
        saveStatus: silent ? SaveStatus.idle : SaveStatus.saved,
        hasChanges: false,
      );
      return true;
    } catch (_) {
      state = state.copyWith(saveStatus: SaveStatus.error);
      return false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

/// Family keyed by the entry being edited (null => new entry).
final editorControllerProvider = StateNotifierProvider.autoDispose
    .family<EditorController, EditorState, JournalEntry?>(
  (ref, existing) =>
      EditorController(ref.watch(journalRepositoryProvider), existing: existing),
);
