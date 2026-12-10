import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/budget_math.dart';
import '../core/money.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/debt.dart';
import '../models/household.dart';
import '../models/money_transaction.dart';
import '../models/period.dart';
import '../providers.dart';
import '../screens/budgets_screen.dart';
import '../screens/debts_screen.dart';

class _Item {
  const _Item(this.icon, this.color, this.text, this.onTap);

  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;
}

/// In-app reminders shown on the Transactions tab: budgets that have reached
/// their warning level or limit this month, and debts that are overdue or due
/// within three days. Shows nothing when everything is fine.
class AttentionCard extends ConsumerWidget {
  const AttentionCard({super.key, required this.household});

  final Household household;

  static const int _maxItems = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hid = household.id;
    final currency = Currency.byCode(household.currency);
    final now = DateTime.now();
    final month = Period.containing(PeriodMode.month, now);
    final scheme = Theme.of(context).colorScheme;

    final budgets =
        ref.watch(budgetsProvider(hid)).dataOrNull ?? const <Budget>[];
    final categories =
        ref.watch(categoriesProvider(hid)).dataOrNull ?? const <Category>[];
    final monthTxs = ref
            .watch(
              transactionsInRangeProvider(
                (hid: hid, start: month.start, end: month.end),
              ),
            )
            .dataOrNull ??
        const <MoneyTransaction>[];
    final debts = ref.watch(debtsProvider(hid)).dataOrNull ?? const <Debt>[];

    final byId = {for (final c in categories) c.id: c};
    final items = <_Item>[];

    void openBudgets() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BudgetsScreen(household: household),
          ),
        );
    void openDebts() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DebtsScreen(household: household),
          ),
        );

    final budgetAlerts = statusesFor(budgets, monthTxs, categories)
        .where((s) => s.level != BudgetLevel.ok)
        .toList()
      ..sort((a, b) => b.level.index.compareTo(a.level.index));
    for (final s in budgetAlerts) {
      items.add(
        _Item(
          Icons.warning_amber_rounded,
          s.level == BudgetLevel.over ? scheme.error : Colors.orange.shade700,
          describeStatus(s, currency, byId),
          openBudgets,
        ),
      );
    }

    for (final d in debts) {
      if (d.settled) continue;
      final days = d.daysUntilDue(now);
      if (days == null || days > 3) continue;
      final text = d.direction == DebtDirection.owe
          ? 'You owe ${d.person} ${currency.format(d.remaining)}'
          : '${d.person} owes you ${currency.format(d.remaining)}';
      items.add(
        _Item(
          Icons.event_busy_outlined,
          days < 0 ? scheme.error : Colors.orange.shade700,
          '$text · ${d.dueText(now)}',
          openDebts,
        ),
      );
    }

    if (items.isEmpty) return const SizedBox.shrink();

    final shown = items.take(_maxItems).toList();
    final more = items.length - shown.length;

    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                'Needs attention',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            for (final item in shown)
              ListTile(
                dense: true,
                leading: Icon(item.icon, color: item.color),
                title: Text(item.text),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: item.onTap,
              ),
            if (more > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(
                  '+ $more more',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
