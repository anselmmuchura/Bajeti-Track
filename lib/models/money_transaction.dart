import 'package:cloud_firestore/cloud_firestore.dart';

import 'tx_type.dart';

/// `households/{hid}/transactions/{id}`.
class MoneyTransaction {
  const MoneyTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.walletId,
    required this.date,
    required this.createdByUid,
    required this.createdByName,
    this.toWalletId,
    this.categoryId,
    this.note = '',
  });

  final String id;
  final TxType type;

  /// Always positive, in minor units. The type decides the direction.
  final int amount;
  final String walletId;

  /// Destination wallet, transfers only.
  final String? toWalletId;
  final String? categoryId;
  final String note;
  final DateTime date;
  final String createdByUid;
  final String createdByName;

  factory MoneyTransaction.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return MoneyTransaction(
      id: doc.id,
      type: TxType.fromName(d['type'] as String?),
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      walletId: (d['walletId'] as String?) ?? '',
      toWalletId: d['toWalletId'] as String?,
      categoryId: d['categoryId'] as String?,
      note: (d['note'] as String?) ?? '',
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdByUid: (d['createdByUid'] as String?) ?? '',
      createdByName: (d['createdByName'] as String?) ?? '',
    );
  }
}

/// What the add/edit form hands to the ledger service.
class TxInput {
  const TxInput({
    required this.type,
    required this.amount,
    required this.walletId,
    required this.date,
    this.toWalletId,
    this.categoryId,
    this.note = '',
  });

  final TxType type;
  final int amount;
  final String walletId;
  final String? toWalletId;
  final String? categoryId;
  final String note;
  final DateTime date;

  /// Every key is always written (null when unused) so that editing a
  /// transaction can never leave a stale value behind.
  Map<String, dynamic> toFields() => {
        'type': type.name,
        'amount': amount,
        'walletId': walletId,
        'toWalletId': type == TxType.transfer ? toWalletId : null,
        'categoryId': type == TxType.transfer ? null : categoryId,
        'note': note.trim(),
        'date': Timestamp.fromDate(date),
      };
}
