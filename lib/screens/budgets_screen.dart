import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/budget_math.dart';
import '../core/error_text.dart';
import '../core/money.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/period.dart';
import '../providers.dart';
import 'budget_form_screen.dart';

/// Monthly budgets with how much of each has been spent in the chosen month.
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key, required this.household});

  final Household household;

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  Period _month = Period.containing(PeriodMode.month, DateTime.now());

  void _openForm({Budget? existing}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            BudgetFormScreen(household: widget.household, existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hid = widget.household.id;
    final currency = Currency.byCode(widget.household.currency);
    final budgets = ref.watch(budgetsProvider(hid));
    final categories =
        ref.watch(categoriesProvider(hid)).dataOrNull ?? const <Category>[];
    final txs = ref.watch(
      transactionsInRangeProvider(
        (hid: hid, start: _month.start, end: _month.end),
      ),
    );
    final byId = {for (final c in categories) c.id: c};

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Budget'),
      ),
      body: budgets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (list) {
          final monthTxs = txs.dataOrNull;
          final statuses = monthTxs == null
              ? const <BudgetStatus>[]
              : statusesFor(list, monthTxs, categories);
          final sorted = [...statuses]..sort((a, b) {
              if (a.budget.isOverall != b.budget.isOverall) {
                return a.budget.isOverall ? -1 : 1;
              }
              return budgetName(a.budget, byId)
                  .toLowerCase()
                  .compareTo(budgetName(b.budget, byId).toLowerCase());
            });

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () =>
                        setState(() => _month = _month.shifted(-1)),
                  ),
                  Expanded(
                    child: Text(
                      _month.label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () =>
                        setState(() => _month = _month.shifted(1)),
                  ),
                ],
              ),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(Icons.savings_outlined, size: 48),
                      SizedBox(height: 12),
                      Text(
                        'No budgets yet.\nSet a monthly limit for a category '
                        'or for all your spending and get warned before you '
                        'go over.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else if (monthTxs == null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: txs.hasError
                        ? Text(friendlyError(txs.error!))
                        : const CircularProgressIndicator(),
                  ),
                )
              else
                for (final s in sorted)
                  _BudgetCard(
                    status: s,
                    name: budgetName(s.budget, byId),
                    currency: currency,
                    onTap: () => _openForm(existing: s.budget),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.status,
    required this.name,
    required this.currency,
    required this.onTap,
  });

  final BudgetStatus status;
  final String name;
  final Currency currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = switch (status.level) {
      BudgetLevel.ok => scheme.primary,
      BudgetLevel.warning => Colors.orange.shade700,
      BudgetLevel.over => scheme.error,
    };
    final left = status.remaining;
    final detail = left >= 0
        ? '${currency.format(left)} left'
        : 'Over by ${currency.format(-left)}';

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(name, style: theme.textTheme.titleMedium),
                  ),
                  if (status.level != BudgetLevel.ok)
                    Icon(Icons.warning_amber_rounded, color: color, size: 20),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: status.ratio.clamp(0.0, 1.0).toDouble(),
                minHeight: 10,
                borderRadius: BorderRadius.circular(6),
                color: color,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${currency.format(status.spent)} of '
                      '${currency.format(status.budget.limit)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    detail,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
