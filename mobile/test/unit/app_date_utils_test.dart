import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/core/utils/app_date_utils.dart';
import 'package:yourjournal/features/journal/domain/journal_entry.dart';
import 'package:yourjournal/features/journal/domain/mood.dart';

void main() {
  group('AppDateUtils', () {
    test('dayStart strips time-of-day', () {
      final d = DateTime(2026, 11, 28, 15, 42, 7);
      expect(AppDateUtils.dayStart(d), DateTime(2026, 11, 28));
    });

    test('isSameDay ignores time', () {
      expect(
        AppDateUtils.isSameDay(
            DateTime(2026, 11, 28, 1), DateTime(2026, 11, 28, 23)),
        isTrue,
      );
      expect(
        AppDateUtils.isSameDay(DateTime(2026, 11, 28), DateTime(2026, 11, 29)),
        isFalse,
      );
    });

    test('relativeLabel marks today/yesterday', () {
      final now = DateTime.now();
      expect(AppDateUtils.relativeLabel(now), 'Today');
      expect(AppDateUtils.relativeLabel(now.subtract(const Duration(days: 1))),
          'Yesterday');
    });
  });

  group('JournalEntry.dayBucketMs', () {
    test('is UTC-midnight bucket (matches original app grouping)', () {
      final entry = JournalEntry(
        clientId: 'x',
        title: 't',
        content: '',
        mood: Mood.happy,
        entryDate: DateTime(2026, 11, 28, 9, 30),
        isFavorite: false,
        rev: 1,
        updatedAt: DateTime(2026, 11, 28),
      );
      expect(entry.dayBucketMs,
          DateTime.utc(2026, 11, 28).millisecondsSinceEpoch);
    });
  });
}
