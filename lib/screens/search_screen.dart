import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/money_transaction.dart';
import '../models/tx_type.dart';
import '../models/wallet.dart';
import '../providers.dart';
import '../widgets/picker_field.dart';
import '../widgets/transaction_tile.dart';

/// Find transactions by keyword (note, category, wallet, who added it, month
/// name), by amount, by a date written as 2026-12-08, or narrow them down
/// with the type, wallet and date-range filters.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, required this.household});

  final Household household;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _query = TextEditingController();
  TxType? _type;
  String? _walletId;
  DateTimeRange? _range;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String get _hid => widget.household.id;
  Currency get _currency => Currency.byCode(widget.household.currency);

  /// "2026-12-08" -> that day, otherwise null.
  DateTime? _isoDate(String q) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(q);
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    final dt = DateTime(y, mo, d);
    // DateTime rolls over invalid dates (Feb 31 -> Mar 3); reject those.
    if (dt.year != y || dt.month != mo || dt.day != d) return null;
    return dt;
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allTransactionsProvider(_hid));
    final wallets =
        ref.watch(walletsProvider(_hid)).dataOrNull ?? const <Wallet>[];
    final categories =
        ref.watch(categoriesProvider(_hid)).dataOrNull ?? const <Category>[];
    final myUid = ref.watch(currentUidProvider);

    final walletNames = {for (final w in wallets) w.id: w.name};
    final categoryById = {for (final c in categories) c.id: c};

    final q = _query.text.trim().toLowerCase();
    final isoDate = _isoDate(q);
    final amountMinor = q.isEmpty ? null : _currency.parse(q);

    bool matches(MoneyTransaction t) {
      if (_type != null && t.type != _type) return false;
      if (_walletId != null &&
          t.walletId != _walletId &&
          t.toWalletId != _walletId) {
        return false;
      }
      if (_range != null) {
        final day = DateTime(t.date.year, t.date.month, t.date.day);
        if (day.isBefore(_range!.start) || day.isAfter(_range!.end)) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      if (isoDate != null) return _sameDay(t.date, isoDate);
      if (amountMinor != null && t.amount == amountMinor) return true;

      final haystack = [
        t.note,
        t.createdByName,
        categoryById[t.categoryId]?.name,
        walletNames[t.walletId],
        walletNames[t.toWalletId],
        t.type.label,
        DateFormat.yMMMd().format(t.date),
        _currency.toInput(t.amount),
      ].whereType<String>().join(' ').toLowerCase();
      return haystack.contains(q);
    }

    final hasFilters =
        q.isNotEmpty || _type != null || _walletId != null || _range != null;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search note, category, wallet, amount…',
            border: InputBorder.none,
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          if (_query.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close),
              onPressed: () => setState(_query.clear),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _type == null,
                      onSelected: (_) => setState(() => _type = null),
                    ),
                    for (final t in TxType.values)
                      ChoiceChip(
                        label: Text(t.label),
                        selected: _type == t,
                        onSelected: (_) => setState(() => _type = t),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.date_range),
                        label: Text(
                          _range == null
                              ? 'Any date'
                              : '${DateFormat.yMMMd().format(_range!.start)} – '
                                  '${DateFormat.yMMMd().format(_range!.end)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: _pickRange,
                      ),
                    ),
                    if (_range != null)
                      IconButton(
                        tooltip: 'Clear dates',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _range = null),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                PickerField<String>(
                  label: 'Wallet',
                  hint: 'All wallets',
                  allowClear: true,
                  options: [
                    for (final w in wallets)
                      PickOption(value: w.id, label: w.name),
                  ],
                  value: _walletId,
                  onChanged: (v) => setState(() => _walletId = v),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
          Expanded(
            child: all.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(friendlyError(e))),
              data: (list) {
                if (!hasFilters) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Type to search, or pick a filter.\n'
                        'Tip: search 2026-12-08 for a single day, or a '
                        'number like 12.50 for an amount.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  );
                }

                final results = list.where(matches).toList();
                if (results.isEmpty) {
                  return const Center(child: Text('No matching transactions.'));
                }

                var income = 0;
                var expense = 0;
                for (final t in results) {
                  if (t.type == TxType.income) income += t.amount;
                  if (t.type == TxType.expense) expense += t.amount;
                }
                final items = groupByDay(results);

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  itemCount: items.length + 1,
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      final capped = list.length >= searchLoadLimit;
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${results.length} '
                          '${results.length == 1 ? 'result' : 'results'}'
                          ' · Income ${_currency.format(income)}'
                          ' · Expense ${_currency.format(expense)}'
                          '${capped ? '\nSearching your $searchLoadLimit most recent entries.' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      );
                    }
                    final item = items[i - 1];
                    if (item is DateTime) return DayHeader(day: item);
                    final t = item as MoneyTransaction;
                    return TransactionTile(
                      household: widget.household,
                      transaction: t,
                      currency: _currency,
                      walletNames: walletNames,
                      category: categoryById[t.categoryId],
                      isMine: t.createdByUid == myUid,
                      allowSwipeDelete: false,
                      // Reload the one-time list after an edit.
                      onChanged: () =>
                          ref.invalidate(allTransactionsProvider(_hid)),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
