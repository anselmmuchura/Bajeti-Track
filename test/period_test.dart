import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/models/period.dart';

void main() {
  // 9 December 2026 is a Wednesday.
  final wed = DateTime(2026, 12, 9);

  test('week runs Monday to Sunday', () {
    final w = Period.containing(PeriodMode.week, wed);
    expect(w.start, DateTime(2026, 12, 7));
    expect(w.end, DateTime(2026, 12, 14));

    final sunday = Period.containing(PeriodMode.week, DateTime(2026, 12, 13));
    expect(sunday.start, DateTime(2026, 12, 7));
  });

  test('month and year bounds, end is exclusive', () {
    final m = Period.containing(PeriodMode.month, wed);
    expect(m.start, DateTime(2026, 12, 1));
    expect(m.end, DateTime(2027, 1, 1));
    expect(m.contains(DateTime(2026, 12, 31, 23, 59)), isTrue);
    expect(m.contains(DateTime(2027, 1, 1)), isFalse);

    final y = Period.containing(PeriodMode.year, wed);
    expect(y.start, DateTime(2026, 1, 1));
    expect(y.end, DateTime(2027, 1, 1));
    expect(y.label, '2026');
  });

  test('shifted steps by the same kind of period', () {
    expect(
      Period.containing(PeriodMode.month, wed).shifted(1).start,
      DateTime(2027, 1, 1),
    );
    expect(
      Period.containing(PeriodMode.month, wed).shifted(-12).start,
      DateTime(2025, 12, 1),
    );
    expect(
      Period.containing(PeriodMode.day, DateTime(2026, 12, 31)).shifted(1).start,
      DateTime(2027, 1, 1),
    );
    expect(
      Period.containing(PeriodMode.week, wed).shifted(-1).start,
      DateTime(2026, 11, 30),
    );
  });

  test('custom range accepts either order and includes the last day', () {
    final p = Period.custom(DateTime(2026, 12, 10), DateTime(2026, 12, 5));
    expect(p.start, DateTime(2026, 12, 5));
    expect(p.end, DateTime(2026, 12, 11));
    expect(p.lastDay, DateTime(2026, 12, 10));
  });
}
