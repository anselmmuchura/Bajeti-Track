import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/dates.dart';
import '../core/error_text.dart';
import '../core/money.dart';
import '../models/goal.dart';
import '../models/household.dart';
import '../providers.dart';
import '../widgets/amount_dialog.dart';
import 'goal_form_screen.dart';

class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({
    super.key,
    required this.household,
    required this.goalId,
  });

  final Household household;
  final String goalId;

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    Goal goal,
    Currency currency, {
    required bool deposit,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final entry = await showAmountDialog(
      context,
      title: deposit ? 'Add to "${goal.name}"' : 'Take out of "${goal.name}"',
      currency: currency,
      confirmLabel: deposit ? 'Add' : 'Take out',
      maxAmount: deposit ? null : goal.saved,
      helper: deposit ? null : 'Saved so far: ${currency.format(goal.saved)}',
    );
    if (entry == null) return;
    try {
      await ref.read(planningServiceProvider).addContribution(
            household.id,
            goal,
            amount: deposit ? entry.amount : -entry.amount,
            note: entry.note,
          );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _deleteEntry(
    BuildContext context,
    WidgetRef ref,
    Goal goal,
    GoalContribution c,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this entry?'),
        content: const Text('The saved amount will be adjusted.'),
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
          .deleteContribution(household.id, goal, c);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  /// "Save about KES 500.00 a month to reach it by ..." when a date is set.
  String? _pace(Goal goal, Currency currency) {
    final date = goal.targetDate;
    if (date == null || goal.reached) return null;
    final days = daysBetween(DateTime.now(), date);
    if (days < 0) return 'The target date has passed.';
    if (days <= 31) {
      return '${currency.format(goal.remaining)} to go in '
          '${days == 1 ? '1 day' : '$days days'}.';
    }
    var months = (days / 30).round();
    if (months < 1) months = 1;
    final perMonth = (goal.remaining + months - 1) ~/ months;
    return 'Save about ${currency.format(perMonth)} a month to get there on time.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = Currency.byCode(household.currency);
    final goals = ref.watch(goalsProvider(household.id)).dataOrNull;
    Goal? goal;
    for (final g in goals ?? const <Goal>[]) {
      if (g.id == goalId) goal = g;
    }

    if (goal == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Goal')),
        body: Center(
          child: goals == null
              ? const CircularProgressIndicator()
              : const Text('This goal no longer exists.'),
        ),
      );
    }

    final theme = Theme.of(context);
    final history = ref.watch(
      goalContributionsProvider((hid: household.id, id: goal.id)),
    );
    final pace = _pace(goal, currency);
    final date = goal.targetDate;
    final current = goal;

    return Scaffold(
      appBar: AppBar(
        title: Text(goal.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    GoalFormScreen(household: household, existing: current),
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
                    currency.format(goal.saved),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'of ${currency.format(goal.target)}'
                    '${date == null ? '' : ' · by ${DateFormat.yMMMd().format(date)}'}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: goal.progress,
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(6),
                    color: goal.reached ? Colors.green.shade700 : null,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    goal.reached
                        ? 'Goal reached!'
                        : '${currency.format(goal.remaining)} to go '
                            '(${(goal.progress * 100).floor()}%)',
                    style: theme.textTheme.titleSmall,
                  ),
                  if (pace != null) ...[
                    const SizedBox(height: 4),
                    Text(pace, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add money'),
                  onPressed: () =>
                      _move(context, ref, current, currency, deposit: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.remove),
                  label: const Text('Take out'),
                  onPressed: goal.saved <= 0
                      ? null
                      : () => _move(
                            context,
                            ref,
                            current,
                            currency,
                            deposit: false,
                          ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Goals are tracked on their own: adding money here does not change '
            'a wallet balance.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Text('History', style: theme.textTheme.titleMedium),
          history.when(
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
                  child: Text('Nothing here yet.'),
                );
              }
              return Column(
                children: [
                  for (final c in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: c.amount > 0
                            ? Colors.green.shade100
                            : theme.colorScheme.errorContainer,
                        child: Icon(
                          c.amount > 0 ? Icons.add : Icons.remove,
                          color: c.amount > 0
                              ? Colors.green.shade800
                              : theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      title: Text(currency.format(c.amount.abs())),
                      subtitle: Text(
                        [
                          DateFormat.yMMMd().format(c.date),
                          if (c.note.isNotEmpty) c.note,
                          if (c.createdByName.isNotEmpty) 'by ${c.createdByName}',
                        ].join(' · '),
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteEntry(context, ref, current, c),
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
