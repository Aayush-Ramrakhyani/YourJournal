import 'package:equatable/equatable.dart';

import 'mood.dart';

/// Immutable domain model for a journal entry (UI/business layer).
///
/// Decoupled from the Drift row class so persistence details never leak into the UI.
/// `clientId` is the stable cross-device identity (used for sync); `rev` + `updatedAt`
/// + `isDeleted` support conflict-aware synchronisation.
class JournalEntry extends Equatable {
  const JournalEntry({
    required this.clientId,
    required this.title,
    required this.content,
    required this.mood,
    required this.entryDate,
    required this.isFavorite,
    required this.rev,
    required this.updatedAt,
    this.isDeleted = false,
    this.remoteId,
  });

  final String clientId;
  final String title;
  final String content;
  final Mood mood;

  /// The calendar date this entry belongs to (local time).
  final DateTime entryDate;
  final bool isFavorite;

  /// Server revision for conflict detection; 1 for a fresh local entry.
  final int rev;
  final DateTime updatedAt;
  final bool isDeleted;

  /// Server id once synced (null while local-only).
  final String? remoteId;

  /// UTC-midnight epoch-ms bucket for the entry's day — same grouping key the original
  /// app used for calendar/stats, kept for data continuity.
  int get dayBucketMs =>
      DateTime.utc(entryDate.year, entryDate.month, entryDate.day)
          .millisecondsSinceEpoch;

  int get entryDateMs => entryDate.millisecondsSinceEpoch;

  JournalEntry copyWith({
    String? title,
    String? content,
    Mood? mood,
    DateTime? entryDate,
    bool? isFavorite,
    int? rev,
    DateTime? updatedAt,
    bool? isDeleted,
    String? remoteId,
  }) {
    return JournalEntry(
      clientId: clientId,
      title: title ?? this.title,
      content: content ?? this.content,
      mood: mood ?? this.mood,
      entryDate: entryDate ?? this.entryDate,
      isFavorite: isFavorite ?? this.isFavorite,
      rev: rev ?? this.rev,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      remoteId: remoteId ?? this.remoteId,
    );
  }

  @override
  List<Object?> get props => [clientId];
}
