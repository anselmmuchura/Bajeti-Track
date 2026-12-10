import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/money_transaction.dart';
import '../models/tx_type.dart';
import '../providers.dart';
import '../screens/add_edit_transaction_screen.dart';

/// Flattens a newest-first list into day headers ([DateTime]) followed by
/// that day's transactions, ready for a ListView.
List<Object> groupByDay(List<MoneyTransaction> list) {
  final items = <Object>[];
  DateTime? lastDay;
  for (final t in list) {
    final day = DateTime(t.date.year, t.date.month, t.date.day);
    if (lastDay != day) {
      items.add(day);
      lastDay = day;
    }
    items.add(t);
  }
  return items;
}

class DayHeader extends StatelessWidget {
  const DayHeader({super.key, required this.day});

  final DateTime day;

  String get _label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat.yMMMEd().format(day);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
      child: Text(
        _label,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

class TransactionTile extends ConsumerWidget {
  const TransactionTile({
    super.key,
    required this.household,
    required this.transaction,
    required this.currency,
    required this.walletNames,
    required this.category,
    required this.isMine,
    this.allowSwipeDelete = true,
    this.onChanged,
  });

  final Household household;
  final MoneyTransaction transaction;
  final Currency currency;
  final Map<String, String> walletNames;
  final Category? category;
  final bool isMine;

  /// Off for lists that are not live (search results).
  final bool allowSwipeDelete;

  /// Called after the transaction was edited or deleted from this tile.
  final VoidCallback? onChanged;

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this transaction?'),
        content: const Text('The wallet balance will be adjusted back.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = transaction;
    final scheme = Theme.of(context).colorScheme;

    final wallet = walletNames[t.walletId] ?? 'Wallet';
    final String title;
    final String where;
    final Color color;
    final String amountText;
    final Color amountColor;

    switch (t.type) {
      case TxType.expense:
        title = category?.name ?? 'Uncategorized';
        where = wallet;
        color = category == null ? Colors.blueGrey : Color(category!.colorValue);
        amountText = currency.format(-t.amount);
        amountColor = scheme.error;
      case TxType.income:
        title = category?.name ?? 'Uncategorized';
        where = wallet;
        color = category == null ? Colors.blueGrey : Color(category!.colorValue);
        amountText = currency.format(t.amount, showPlus: true);
        amountColor = Colors.green.shade700;
      case TxType.transfer:
        title = 'Transfer';
        where = '$wallet → ${walletNames[t.toWalletId] ?? 'Wallet'}';
        color = Colors.blueGrey;
        amountText = currency.format(t.amount);
        amountColor = scheme.onSurfaceVariant;
    }

    final details = [
      where,
      if (t.note.isNotEmpty) t.note,
      if (!isMine && t.createdByName.isNotEmpty) 'by ${t.createdByName}',
    ].join(' · ');

    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        child: t.type == TxType.transfer
            ? const Icon(Icons.swap_horiz)
            : Text(title.isNotEmpty ? title[0].toUpperCase() : '?'),
      ),
      title: Text(title),
      subtitle: Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Text(
        amountText,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: amountColor,
              fontWeight: FontWeight.w600,
            ),
      ),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AddEditTransactionScreen(
              household: household,
              existing: t,
            ),
          ),
        );
        onChanged?.call();
      },
    );

    if (!allowSwipeDelete) return tile;

    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await ref
              .read(ledgerServiceProvider)
              .deleteTransaction(household.id, t);
          onChanged?.call();
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
        }
      },
      background: Container(
        color: scheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      child: tile,
    );
  }
}
