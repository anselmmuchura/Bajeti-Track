import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum WalletType {
  cash('Cash', Icons.payments_outlined),
  bank('Bank account', Icons.account_balance_outlined),
  card('Card', Icons.credit_card),
  ewallet('E-wallet', Icons.phone_android),
  other('Other', Icons.account_balance_wallet_outlined);

  const WalletType(this.label, this.icon);

  final String label;
  final IconData icon;

  static WalletType fromName(String? name) {
    return WalletType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => WalletType.other,
    );
  }
}

/// `households/{hid}/wallets/{id}`. [balance] is kept up to date with atomic
/// increments whenever a transaction is added, edited or deleted, so two
/// phones writing at the same time (even offline) never overwrite each other.
class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.type,
    required this.balance,
    required this.archived,
  });

  final String id;
  final String name;
  final WalletType type;

  /// In minor units (cents).
  final int balance;
  final bool archived;

  factory Wallet.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Wallet(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Wallet',
      type: WalletType.fromName(d['type'] as String?),
      balance: (d['balance'] as num?)?.toInt() ?? 0,
      archived: (d['archived'] as bool?) ?? false,
    );
  }
}
