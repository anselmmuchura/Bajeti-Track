import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/budget_math.dart';
import 'package:money_manager/models/budget.dart';
import 'package:money_manager/models/category.dart';
import 'package:money_manager/models/money_transaction.dart';
import 'package:money_manager/models/tx_type.dart';

MoneyTransaction tx(int amount, String? categoryId, {TxType type = TxType.expense}) {
  return MoneyTransaction(
    id: 't$amount${categoryId ?? ''}',
    type: type,
    amount: amount,
    walletId: 'w',
    date: DateTime(2026, 12, 1),
    createdByUid: 'u',
    createdByName: 'U',
    categoryId: categoryId,
  );
}

void main() {
  const food = Budget(id: 'food', categoryId: 'food', limit: 10000, alertPercent: 80);
  const overall = Budget(
    id: Budget.overallId,
    categoryId: null,
    limit: 50000,
    alertPercent: 90,
  );
  const categories = [
    Category(id: 'food', name: 'Food', type: TxType.expense, colorValue: 0),
    Category(
      id: 'lunch',
      name: 'Lunch',
      type: TxType.expense,
      colorValue: 0,
      parentId: 'food',
    ),
    Category(id: 'fun', name: 'Fun', type: TxType.expense, colorValue: 0),
  ];

  BudgetLevel levelFor(int spent) =>
      statusesFor([food], [tx(spent, 'food')], categories).first.level;

  test('levels switch exactly at the alert percent and the limit', () {
    expect(levelFor(7999), BudgetLevel.ok);
    expect(levelFor(8000), BudgetLevel.warning);
    expect(levelFor(9999), BudgetLevel.warning);
    expect(levelFor(10000), BudgetLevel.over);
  });

  test('a category budget counts its subcategories, not other categories', () {
    final s = statusesFor(
      [food],
      [tx(3000, 'food'), tx(2000, 'lunch'), tx(9000, 'fun')],
      categories,
    ).first;
    expect(s.spent, 5000);
    expect(s.remaining, 5000);
  });

  test('overall budget counts every expense but not income', () {
    final s = statusesFor(
      [overall],
      [
        tx(3000, 'food'),
        tx(1000, null),
        tx(99999, 'food', type: TxType.income),
        tx(5000, null, type: TxType.transfer),
      ],
      categories,
    ).first;
    expect(s.spent, 4000);
  });

  test('crossedAlerts reports only budgets that got worse', () {
    final before = [tx(7000, 'food')];

    final warn = crossedAlerts(
      [food],
      categories,
      before,
      [...before, tx(1500, 'food')],
    );
    expect(warn.length, 1);
    expect(warn.first.level, BudgetLevel.warning);

    final over = crossedAlerts(
      [food],
      categories,
      [tx(8500, 'food')],
      [tx(8500, 'food'), tx(1500, 'food')],
    );
    expect(over.single.level, BudgetLevel.over);

    // Already in the warning zone and still there: no new alert.
    expect(
      crossedAlerts(
        [food],
        categories,
        [tx(8500, 'food')],
        [tx(8500, 'food'), tx(100, 'food')],
      ),
      isEmpty,
    );

    // Spending in another category does not touch the food budget.
    expect(
      crossedAlerts([food], categories, before, [...before, tx(9000, 'fun')]),
      isEmpty,
    );
  });
}
