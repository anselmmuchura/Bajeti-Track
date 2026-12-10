import 'package:intl/intl.dart';

enum PeriodMode {
  day('Day'),
  week('Week'),
  month('Month'),
  year('Year'),
  custom('Custom');

  const PeriodMode(this.label);

  final String label;
}

/// A span of time to view: a day, a week (Monday to Sunday), a month, a year
/// or a custom range. [start] is inclusive and [end] is exclusive (midnight
/// after the last day), which is what the Firestore range query needs.
class Period {
  const Period._(this.mode, this.start, this.end);

  final PeriodMode mode;
  final DateTime start;
  final DateTime end;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The period of [mode] that contains [date].
  factory Period.containing(PeriodMode mode, DateTime date) {
    final d = _day(date);
    switch (mode) {
      case PeriodMode.day:
        return Period._(mode, d, DateTime(d.year, d.month, d.day + 1));
      case PeriodMode.week:
        {
          final s = DateTime(d.year, d.month, d.day - (d.weekday - 1));
          return Period._(mode, s, DateTime(s.year, s.month, s.day + 7));
        }
      case PeriodMode.month:
        return Period._(
          mode,
          DateTime(d.year, d.month, 1),
          DateTime(d.year, d.month + 1, 1),
        );
      case PeriodMode.year:
        return Period._(
          mode,
          DateTime(d.year, 1, 1),
          DateTime(d.year + 1, 1, 1),
        );
      case PeriodMode.custom:
        return Period.custom(d, d);
    }
  }

  /// From the first to the last day, both included (order does not matter).
  factory Period.custom(DateTime a, DateTime b) {
    final x = _day(a);
    final y = _day(b);
    final first = x.isAfter(y) ? y : x;
    final last = x.isAfter(y) ? x : y;
    return Period._(
      PeriodMode.custom,
      first,
      DateTime(last.year, last.month, last.day + 1),
    );
  }

  /// The previous (-1) or next (+1) period of the same kind.
  Period shifted(int steps) {
    switch (mode) {
      case PeriodMode.day:
        return Period.containing(
          mode,
          DateTime(start.year, start.month, start.day + steps),
        );
      case PeriodMode.week:
        return Period.containing(
          mode,
          DateTime(start.year, start.month, start.day + 7 * steps),
        );
      case PeriodMode.month:
        return Period.containing(
          mode,
          DateTime(start.year, start.month + steps, 1),
        );
      case PeriodMode.year:
        return Period.containing(mode, DateTime(start.year + steps, 1, 1));
      case PeriodMode.custom:
        return this;
    }
  }

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// The last day included in the period.
  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  String get label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (mode) {
      case PeriodMode.day:
        if (start == today) return 'Today';
        if (start == DateTime(today.year, today.month, today.day - 1)) {
          return 'Yesterday';
        }
        return DateFormat.yMMMEd().format(start);
      case PeriodMode.week:
      case PeriodMode.custom:
        return _range(start, lastDay);
      case PeriodMode.month:
        return DateFormat.yMMMM().format(start);
      case PeriodMode.year:
        return '${start.year}';
    }
  }

  static String _range(DateTime a, DateTime b) {
    final from = a.year == b.year
        ? DateFormat.MMMd().format(a)
        : DateFormat.yMMMd().format(a);
    return '$from – ${DateFormat.yMMMd().format(b)}';
  }
}
