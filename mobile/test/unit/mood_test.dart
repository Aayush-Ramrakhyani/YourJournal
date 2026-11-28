import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/features/journal/domain/mood.dart';

void main() {
  group('Mood', () {
    test('round-trips through its stored id', () {
      for (final mood in Mood.values) {
        expect(Mood.fromId(mood.id), mood);
      }
    });

    test('preserves original app ids for data continuity', () {
      expect(Mood.values.map((m) => m.id).toList(),
          ['neutral', 'happy', 'veryHappy', 'sad', 'angry', 'crying']);
    });

    test('defaults to neutral for unknown or null ids', () {
      expect(Mood.fromId('unknown'), Mood.neutral);
      expect(Mood.fromId(null), Mood.neutral);
    });
  });
}
