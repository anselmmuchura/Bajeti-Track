import '../models/budget.dart';
import '../models/category.dart';
import '../models/money_transaction.dart';
import '../models/tx_type.dart';
import 'money.dart';

enum BudgetLevel { ok, warning, over }

/// A budget together with what has been spent against it.
class BudgetStatus {
  const BudgetStatus(this.budget, this.spent);

  final Budget budget;
  final int spent;

  int get remaining => budget.limit - spent;

  double get ratio => budget.limit <= 0 ? 0 : spent / budget.limit;

  BudgetLevel get level {
    if (budget.limit <= 0) return BudgetLevel.ok;
    if (spent >= budget.limit) return BudgetLevel.over;
    // Integer maths, so 80% of a limit is compared exactly.
    if (spent * 100 >= budget.limit * budget.alertPercent) {
      return BudgetLevel.warning;
    }
    return BudgetLevel.ok;
  }
}

/// Expenses counted against [b]. A budget on a category also counts that
/// category's subcategories; the overall budget counts every expense.
/// Income and transfers never count.
int spentFor(
  Budget b,
  Iterable<MoneyTransaction> txs,
  Map<String, Category> byId,
) {
  var sum = 0;
  for (final t in txs) {
    if (t.type != TxType.expense) continue;
    if (b.categoryId == null) {
      sum += t.amount;
      continue;
    }
    final cid = t.categoryId;
    if (cid == null) continue;
    if (cid == b.categoryId || byId[cid]?.parentId == b.categoryId) {
      sum += t.amount;
    }
  }
  return sum;
}

List<BudgetStatus> statusesFor(
  List<Budget> budgets,
  Iterable<MoneyTransaction> txs,
  List<Category> categories,
) {
  final byId = {for (final c in categories) c.id: c};
  return [for (final b in budgets) BudgetStatus(b, spentFor(b, txs, byId))];
}

/// Budgets whose level got worse (ok -> warning, warning/ok -> over) when the
/// month's transactions change from [before] to [after].
List<BudgetStatus> crossedAlerts(
  List<Budget> budgets,
  List<Category> categories,
  List<MoneyTransaction> before,
  List<MoneyTransaction> after,
) {
  final b = statusesFor(budgets, before, categories);
  final a = statusesFor(budgets, after, categories);
  final out = <BudgetStatus>[];
  for (var i = 0; i < a.length; i++) {
    if (a[i].level != BudgetLevel.ok && a[i].level.index > b[i].level.index) {
      out.add(a[i]);
    }
  }
  return out;
}

String budgetName(Budget b, Map<String, Category> byId) {
  if (b.categoryId == null) return 'All spending';
  return byId[b.categoryId]?.name ?? 'Deleted category';
}

/// One-line, human-readable state of a budget that needs attention.
String describeStatus(
  BudgetStatus s,
  Currency currency,
  Map<String, Category> byId,
) {
  final name = budgetName(s.budget, byId);
  switch (s.level) {
    case BudgetLevel.over:
      return s.spent > s.budget.limit
          ? '$name: over budget by ${currency.format(s.spent - s.budget.limit)}'
          : '$name: budget fully used';
    case BudgetLevel.warning:
      final pct = s.budget.limit <= 0 ? 0 : s.spent * 100 ~/ s.budget.limit;
      return '$name: $pct% of budget used '
          '(${currency.format(s.remaining)} left)';
    case BudgetLevel.ok:
      return '$name: on track';
  }
}
