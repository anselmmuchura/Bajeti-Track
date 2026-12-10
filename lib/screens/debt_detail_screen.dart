import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/debt.dart';
import '../models/household.dart';
import '../providers.dart';
import '../widgets/amount_dialog.dart';
import 'debt_form_screen.dart';

class DebtDetailScreen extends ConsumerWidget {
  const DebtDetailScreen({
    super.key,
    required this.household,
    required this.debtId,
  });

  final Household household;
  final String debtId;

  Future<void> _record(
    BuildContext context,
    WidgetRef ref,
    Debt debt,
    Currency currency,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final owe = debt.direction == DebtDirection.owe;
    final entry = await showAmountDialog(
      context,
      title: owe ? 'Payment I made' : 'Payment I received',
      currency: currency,
      confirmLabel: 'Record',
      maxAmount: debt.remaining,
      helper: 'Still open: ${currency.format(debt.remaining)}',
    );
    if (entry == null) return;
    try {
      await ref.read(planningServiceProvider).addPayment(
            household.id,
            debt,
            amount: entry.amount,
            note: entry.note,
          );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _settleInFull(
    BuildContext context,
    WidgetRef ref,
    Debt debt,
    Currency currency,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as fully repaid?'),
        content: Text(
          'This records a payment of ${currency.format(debt.remaining)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mark repaid'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(planningServiceProvider).addPayment(
            household.id,
            debt,
            amount: debt.remaining,
            note: 'Settled in full',
          );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _deletePayment(
    BuildContext context,
    WidgetRef ref,
    Debt debt,
    DebtPayment payment,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this payment?'),
        content: const Text('The repaid amount will be adjusted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(planningServiceProvider)
          .deletePayment(household.id, debt, payment);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = Currency.byCode(household.currency);
    final debts = ref.watch(debtsProvider(household.id)).dataOrNull;
    Debt? found;
    for (final d in debts ?? const <Debt>[]) {
      if (d.id == debtId) found = d;
    }

    if (found == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Debt')),
        body: Center(
          child: debts == null
              ? const CircularProgressIndicator()
              : const Text('This debt no longer exists.'),
        ),
      );
    }

    final debt = found;
    final theme = Theme.of(context);
    final now = DateTime.now();
    final owe = debt.direction == DebtDirection.owe;
    final due = debt.dueText(now);
    final overdue = debt.isOverdue(now);
    final payments = ref.watch(
      debtPaymentsProvider((hid: household.id, id: debt.id)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(debt.person),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    DebtFormScreen(household: household, existing: debt),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    owe ? 'You owe ${debt.person}' : '${debt.person} owes you',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    debt.settled
                        ? 'Fully repaid'
                        : '${currency.format(debt.remaining)} left',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: debt.settled ? Colors.green.shade700 : null,
                    ),
                  ),
                  Text(
                    '${currency.format(debt.paid)} of '
                    '${currency.format(debt.amount)} repaid',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: debt.progress,
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(6),
                    color: debt.settled ? Colors.green.shade700 : null,
                  ),
                  if (debt.dueDate != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      [
                        'Due ${DateFormat.yMMMEd().format(debt.dueDate!)}',
                        if (due != null) due,
                      ].join(' · '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: overdue ? theme.colorScheme.error : null,
                        fontWeight: overdue ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                  if (debt.note.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(debt.note, style: theme.textTheme.bodyMedium),
                  ],
                ],
              ),
            ),
          ),
          if (!debt.settled) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.payments_outlined),
              label: Text(owe ? 'Record a payment I made' : 'Record a payment I received'),
              onPressed: () => _record(context, ref, debt, currency),
            ),
            TextButton(
              onPressed: () => _settleInFull(context, ref, debt, currency),
              child: const Text('Mark as fully repaid'),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Debts are tracked on their own: payments recorded here do not '
            'change a wallet balance. Add a normal expense or income '
            'transaction too if the money moved through one of your wallets.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Text('Payments', style: theme.textTheme.titleMedium),
          payments.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(friendlyError(e)),
            ),
            data: (list) {
              if (list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('No payments recorded yet.'),
                );
              }
              return Column(
                children: [
                  for (final p in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(child: Icon(Icons.payments_outlined)),
                      title: Text(currency.format(p.amount)),
                      subtitle: Text(
                        [
                          DateFormat.yMMMd().format(p.date),
                          if (p.note.isNotEmpty) p.note,
                          if (p.createdByName.isNotEmpty) 'by ${p.createdByName}',
                        ].join(' · '),
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deletePayment(context, ref, debt, p),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
