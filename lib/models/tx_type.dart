enum TxType {
  expense,
  income,
  transfer;

  String get label => switch (this) {
        TxType.expense => 'Expense',
        TxType.income => 'Income',
        TxType.transfer => 'Transfer',
      };

  static TxType fromName(String? name) {
    return TxType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => TxType.expense,
    );
  }
}
