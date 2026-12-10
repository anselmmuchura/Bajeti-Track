import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/debt.dart';
import '../models/household.dart';
import '../providers.dart';
import 'debt_detail_screen.dart';
import 'debt_form_screen.dart';

/// Money I owe and money owed to me, in two tabs.
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key, required this.household});

  final Household household;

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  DebtDirection get _direction =>
      _tabs.index == 0 ? DebtDirection.owe : DebtDirection.owed;

  @override
  void initState() {
    super.initState();
    // Rebuild so the floating button matches the tab.
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _open(Debt debt) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            DebtDetailScreen(household: widget.household, debtId: debt.id),
      ),
    );
  }

  Widget _list(List<Debt> all, DebtDirection direction, Currency currency) {
    final mine = all.where((d) => d.direction == direction).toList();
    final open = mine.where((d) => !d.settled).toList();
    final settled = mine.where((d) => d.settled).toList();
    final totalOpen = open.fold<int>(0, (sum, d) => sum + d.remaining);
    final theme = Theme.of(context);

    if (mine.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            direction == DebtDirection.owe
                ? 'You have not recorded any money you owe.'
                : 'You have not recorded any money owed to you.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  direction == DebtDirection.owe
                      ? 'Still to pay'
                      : 'Still to receive',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  currency.format(totalOpen),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final d in open) _DebtTile(debt: d, currency: currency, onTap: () => _open(d)),
        if (settled.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 24, 4, 4),
            child: Text('Settled', style: theme.textTheme.titleSmall),
          ),
          for (final d in settled)
            _DebtTile(debt: d, currency: currency, onTap: () => _open(d)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = Currency.byCode(widget.household.currency);
    final debts = ref.watch(debtsProvider(widget.household.id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Debts'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'I owe'), Tab(text: 'Owed to me')],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DebtFormScreen(
              household: widget.household,
              initialDirection: _direction,
            ),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Debt'),
      ),
      body: debts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (all) => TabBarView(
          controller: _tabs,
          children: [
            _list(all, DebtDirection.owe, currency),
            _list(all, DebtDirection.owed, currency),
          ],
        ),
      ),
    );
  }
}

class _DebtTile extends StatelessWidget {
  const _DebtTile({
    required this.debt,
    required this.currency,
    required this.onTap,
  });

  final Debt debt;
  final Currency currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final due = debt.dueText(now);
    final overdue = debt.isOverdue(now);

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          child: Icon(
            debt.direction == DebtDirection.owe
                ? Icons.call_made
                : Icons.call_received,
          ),
        ),
        title: Text(debt.person),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              debt.settled
                  ? 'Fully repaid · ${currency.format(debt.amount)}'
                  : '${currency.format(debt.paid)} of '
                      '${currency.format(debt.amount)} repaid',
            ),
            if (due != null)
              Text(
                due,
                style: TextStyle(
                  color: overdue
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: overdue ? FontWeight.w600 : null,
                ),
              ),
          ],
        ),
        trailing: debt.settled
            ? Icon(Icons.check_circle, color: Colors.green.shade700)
            : Text(
                currency.format(debt.remaining),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
