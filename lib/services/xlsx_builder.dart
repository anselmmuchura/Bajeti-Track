import 'package:excel/excel.dart' as xl;

import '../core/money.dart';
import '../models/wallet.dart';
import 'export_rows.dart';

/// Builds the .xlsx file: a "Transactions" sheet and a "Wallets" sheet.
///
/// Kept in its own file because it is the only code that depends on the
/// `excel` package; if a newer version of that package changes its API, this
/// is the one file to adjust.
List<int>? buildXlsx({
  required List<TxExportRow> rows,
  required List<Wallet> wallets,
  required Currency currency,
}) {
  final book = xl.Excel.createExcel();

  // The new workbook starts with one empty sheet: reuse it for transactions.
  final first = book.getDefaultSheet() ?? 'Sheet1';
  book.rename(first, 'Transactions');
  final tx = book['Transactions'];

  xl.CellValue text(String s) => xl.TextCellValue(s);
  xl.CellValue number(int minor) =>
      xl.DoubleCellValue(double.parse(currency.toInput(minor)));
  // toInput drops the sign, so put it back for negative amounts.
  xl.CellValue signed(int minor) => xl.DoubleCellValue(
        (minor < 0 ? -1 : 1) * double.parse(currency.toInput(minor)),
      );

  tx.appendRow([for (final h in txExportHeader) text(h)]);
  for (final r in rows) {
    tx.appendRow([
      text(r.date),
      text(r.type),
      text(r.category),
      text(r.subcategory),
      text(r.wallet),
      text(r.transferTo),
      number(r.amount),
      r.signedAmount == null ? null : signed(r.signedAmount!),
      text(r.currency),
      text(r.note),
      text(r.addedBy),
    ]);
  }

  final ws = book['Wallets'];
  ws.appendRow([for (final h in walletExportHeader) text(h)]);
  for (final w in wallets) {
    ws.appendRow([
      text(w.name),
      text(w.type.label),
      signed(w.balance),
      text(currency.code),
      text(w.archived ? 'Yes' : 'No'),
    ]);
  }

  return book.encode();
}
