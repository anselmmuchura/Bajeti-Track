import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/money.dart';
import 'package:money_manager/models/category.dart';
import 'package:money_manager/models/money_transaction.dart';
import 'package:money_manager/models/tx_type.dart';
import 'package:money_manager/models/wallet.dart';
import 'package:money_manager/services/export_rows.dart';

void main() {
  const categories = [
    Category(id: 'food', name: 'Food', type: TxType.expense, colorValue: 0),
    Category(
      id: 'lunch',
      name: 'Lunch',
      type: TxType.expense,
      colorValue: 0,
      parentId: 'food',
    ),
  ];
  const wallets = [
    Wallet(id: 'cash', name: 'Cash', type: WalletType.cash, balance: 0, archived: false),
    Wallet(id: 'bank', name: 'Bank', type: WalletType.bank, balance: 0, archived: false),
  ];

  MoneyTransaction tx(
    TxType type,
    int amount, {
    String? category,
    String? to,
    String note = '',
  }) {
    return MoneyTransaction(
      id: 'x',
      type: type,
      amount: amount,
      walletId: 'cash',
      toWalletId: to,
      categoryId: category,
      note: note,
      date: DateTime(2026, 12, 9, 18, 0),
      createdByUid: 'u',
      createdByName: 'Amina',
    );
  }

  test('rows split subcategories and sign the amounts', () {
    final rows = buildTxRows(
      [
        tx(TxType.expense, 1250, category: 'lunch', note: 'Team lunch, Fri'),
        tx(TxType.income, 5000),
        tx(TxType.transfer, 700, to: 'bank'),
      ],
      Currency.usd,
      categories,
      wallets,
    );

    expect(rows[0].category, 'Food');
    expect(rows[0].subcategory, 'Lunch');
    expect(rows[0].signedAmount, -1250);
    expect(rows[1].signedAmount, 5000);
    expect(rows[2].signedAmount, isNull);
    expect(rows[2].transferTo, 'Bank');
  });

  test('CSV has a header and quotes notes with commas', () {
    final rows = buildTxRows(
      [tx(TxType.expense, 1250, category: 'lunch', note: 'Team lunch, Fri')],
      Currency.usd,
      categories,
      wallets,
    );
    final lines = transactionsToCsv(rows, Currency.usd).split('\r\n');

    expect(lines[0], txExportHeader.join(','));
    expect(
      lines[1],
      '2026-12-09,Expense,Food,Lunch,Cash,,12.50,-12.50,USD,"Team lunch, Fri",Amina',
    );
    expect(lines[2], '');
  });
}
