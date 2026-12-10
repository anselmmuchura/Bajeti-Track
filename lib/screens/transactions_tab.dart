import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/money_transaction.dart';
import '../models/period.dart';
import '../models/tx_type.dart';
import '../models/wallet.dart';
import '../providers.dart';
import '../widgets/attention_card.dart';
import '../widgets/balance_card.dart';
import '../widgets/period_bar.dart';
import '../widgets/transaction_tile.dart';

class TransactionsTab extends ConsumerStatefulWidget {
  const TransactionsTab({super.key, required this.household});

  final Household household;

  @override
  ConsumerState<TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends ConsumerState<TransactionsTab> {
  Period _period = Period.containing(PeriodMode.month, DateTime.now());

  @override
  Widget build(BuildContext context) {
    final household = widget.household;
    final currency = Currency.byCode(household.currency);
    final wallets =
        ref.watch(walletsProvider(household.id)).dataOrNull ?? const <Wallet>[];
    final categories = ref.watch(categoriesProvider(household.id)).dataOrNull ??
        const <Category>[];
    final myUid = ref.watch(currentUidProvider);

    final txs = ref.watch(
      transactionsInRangeProvider(
        (hid: household.id, start: _period.start, end: _period.end),
      ),
    );

    final total = wallets
        .where((w) => !w.archived)
        .fold<int>(0, (sum, w) => sum + w.balance);
    final walletNames = {for (final w in wallets) w.id: w.name};
    final categoryById = {for (final c in categories) c.id: c};

    final list = txs.dataOrNull;
    final items = list == null ? const <Object>[] : groupByDay(list);

    // Rows: 0 balance, 1 period bar, 2 summary/loading, then the content.
    final contentCount =
        list == null ? 0 : (list.isEmpty ? 1 : items.length);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: 3 + contentCount,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            children: [
              BalanceCard(total: total, currency: currency),
              AttentionCard(household: household),
            ],
          );
        }
        if (i == 1) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PeriodBar(
              period: _period,
              onChanged: (p) => setState(() => _period = p),
            ),
          );
        }
        if (i == 2) {
          if (txs.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(friendlyError(txs.error!)),
            );
          }
          if (list == null) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _PeriodSummary(transactions: list, currency: currency);
        }
        if (list!.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 48),
                SizedBox(height: 12),
                Text(
                  'No transactions in this period.\nTap Add to record one.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }
        final item = items[i - 3];
        if (item is DateTime) return DayHeader(day: item);
        final t = item as MoneyTransaction;
        return TransactionTile(
          household: household,
          transaction: t,
          currency: currency,
          walletNames: walletNames,
          category: categoryById[t.categoryId],
          isMine: t.createdByUid == myUid,
        );
      },
    );
  }
}

/// Income, expense and net for the visible period. Transfers between your
/// own wallets are not income or expense, so they are left out.
class _PeriodSummary extends StatelessWidget {
  const _PeriodSummary({required this.transactions, required this.currency});

  final List<MoneyTransaction> transactions;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    var income = 0;
    var expense = 0;
    for (final t in transactions) {
      if (t.type == TxType.income) income += t.amount;
      if (t.type == TxType.expense) expense += t.amount;
    }
    final net = income - expense;
    final scheme = Theme.of(context).colorScheme;

    Widget stat(String label, String value, Color? color) => Expanded(
          child: Column(
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Row(
          children: [
            stat('Income', currency.format(income), Colors.green.shade700),
            stat('Expense', currency.format(expense), scheme.error),
            stat(
              'Net',
              currency.format(net, showPlus: true),
              net < 0 ? scheme.error : null,
            ),
          ],
        ),
      ),
    );
  }
}
