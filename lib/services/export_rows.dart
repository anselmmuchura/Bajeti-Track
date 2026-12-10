import 'package:intl/intl.dart';

import '../core/csv.dart';
import '../core/money.dart';
import '../models/category.dart';
import '../models/money_transaction.dart';
import '../models/tx_type.dart';
import '../models/wallet.dart';

/// One transaction prepared for export (shared by the CSV and Excel files).
class TxExportRow {
  const TxExportRow({
    required this.date,
    required this.type,
    required this.category,
    required this.subcategory,
    required this.wallet,
    required this.transferTo,
    required this.amount,
    required this.signedAmount,
    required this.currency,
    required this.note,
    required this.addedBy,
  });

  /// yyyy-MM-dd
  final String date;
  final String type;
  final String category;
  final String subcategory;
  final String wallet;
  final String transferTo;

  /// Always positive, minor units.
  final int amount;

  /// Income positive, expense negative; null for transfers (they only move
  /// money between your own wallets).
  final int? signedAmount;
  final String currency;
  final String note;
  final String addedBy;
}

const List<String> txExportHeader = [
  'Date',
  'Type',
  'Category',
  'Subcategory',
  'Wallet',
  'Transfer to',
  'Amount',
  'Signed amount',
  'Currency',
  'Note',
  'Added by',
];

const List<String> walletExportHeader = [
  'Wallet',
  'Type',
  'Balance now',
  'Currency',
  'Archived',
];

List<TxExportRow> buildTxRows(
  List<MoneyTransaction> transactions,
  Currency currency,
  List<Category> categories,
  List<Wallet> wallets,
) {
  final catById = {for (final c in categories) c.id: c};
  final walletName = {for (final w in wallets) w.id: w.name};
  final dayFormat = DateFormat('yyyy-MM-dd');

  return [
    for (final t in transactions)
      () {
        final cat = catById[t.categoryId];
        final parent = cat?.parentId == null ? null : catById[cat!.parentId];
        // A subcategory is exported as Category = its parent and
        // Subcategory = itself, so it can be filtered and pivoted easily.
        final category = parent?.name ?? cat?.name ?? '';
        final subcategory = parent == null ? '' : (cat?.name ?? '');
        return TxExportRow(
          date: dayFormat.format(t.date),
          type: t.type.label,
          category: category,
          subcategory: subcategory,
          wallet: walletName[t.walletId] ?? '',
          transferTo: t.type == TxType.transfer
              ? (walletName[t.toWalletId] ?? '')
              : '',
          amount: t.amount,
          signedAmount: switch (t.type) {
            TxType.income => t.amount,
            TxType.expense => -t.amount,
            TxType.transfer => null,
          },
          currency: currency.code,
          note: t.note,
          addedBy: t.createdByName,
        );
      }(),
  ];
}

/// CSV text for the transactions (header first).
String transactionsToCsv(List<TxExportRow> rows, Currency currency) {
  String money(int minor) => currency.toInput(minor);
  return toCsv([
    txExportHeader,
    for (final r in rows)
      [
        r.date,
        r.type,
        csvSafeText(r.category),
        csvSafeText(r.subcategory),
        csvSafeText(r.wallet),
        csvSafeText(r.transferTo),
        money(r.amount),
        r.signedAmount == null
            ? ''
            : (r.signedAmount! < 0
                ? '-${money(r.signedAmount!)}'
                : money(r.signedAmount!)),
        r.currency,
        csvSafeText(r.note),
        csvSafeText(r.addedBy),
      ],
  ]);
}
