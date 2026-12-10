import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/models/debt.dart';

Debt debt({DateTime? due, int amount = 10000, int paid = 0}) {
  return Debt(
    id: 'd',
    direction: DebtDirection.owe,
    person: 'Sam',
    amount: amount,
    paid: paid,
    note: '',
    dueDate: due,
  );
}

void main() {
  // Time of day must not matter, only the calendar day.
  final now = DateTime(2026, 12, 9, 15, 30);

  test('due text', () {
    expect(debt(due: DateTime(2026, 12, 9)).dueText(now), 'Due today');
    expect(debt(due: DateTime(2026, 12, 10)).dueText(now), 'Due tomorrow');
    expect(debt(due: DateTime(2026, 12, 12)).dueText(now), 'Due in 3 days');
    expect(debt(due: DateTime(2026, 12, 8)).dueText(now), 'Overdue by 1 day');
    expect(debt(due: DateTime(2026, 12, 7)).dueText(now), 'Overdue by 2 days');
    expect(debt().dueText(now), isNull);
  });

  test('overdue only counts open debts', () {
    expect(debt(due: DateTime(2026, 12, 8)).isOverdue(now), isTrue);
    expect(debt(due: DateTime(2026, 12, 9)).isOverdue(now), isFalse);
    final settled = debt(due: DateTime(2026, 12, 1), paid: 10000);
    expect(settled.settled, isTrue);
    expect(settled.isOverdue(now), isFalse);
    expect(settled.dueText(now), isNull);
  });

  test('remaining and progress', () {
    final d = debt(paid: 2500);
    expect(d.remaining, 7500);
    expect(d.progress, 0.25);
  });
}
