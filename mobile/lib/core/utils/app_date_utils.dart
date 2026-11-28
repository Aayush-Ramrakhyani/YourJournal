import 'package:intl/intl.dart';

/// Centralised, timezone-safe date helpers.
///
/// The original app scattered manual month/weekday switch statements and parsed
/// epoch strings inline (and could crash on bad input). Here we use `intl` and keep
/// day-bucketing explicit and consistent.
class AppDateUtils {
  const AppDateUtils._();

  static final DateFormat _dayMonth = DateFormat('d MMM');
  static final DateFormat _full = DateFormat('EEEE, d MMMM yyyy');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');

  static String dayMonth(DateTime d) => _dayMonth.format(d);
  static String fullDate(DateTime d) => _full.format(d);
  static String monthYear(DateTime d) => _monthYear.format(d);

  /// Normalises any datetime to local midnight (strips time-of-day).
  static DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Friendly relative label used in entry cards.
  static String relativeLabel(DateTime d) {
    final now = DateTime.now();
    final today = dayStart(now);
    final target = dayStart(d);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff == -1) return 'Tomorrow';
    return _dayMonth.format(d);
  }
}
