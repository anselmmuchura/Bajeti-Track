import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/category.dart';
import '../models/money_transaction.dart';
import '../models/tx_type.dart';
import '../models/wallet.dart';
import '../core/palette.dart';

class LedgerException implements Exception {
  LedgerException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// All writes for wallets, categories and transactions.
///
/// Wallet balances are changed with `FieldValue.increment` in the same batch
/// as the transaction, so the balance and the transaction list always agree,
/// and the two phones can write at the same time (or offline) without losing
/// each other's changes.
class LedgerService {
  LedgerService(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _house(String hid) =>
      _db.collection('households').doc(hid);
  CollectionReference<Map<String, dynamic>> _wallets(String hid) =>
      _house(hid).collection('wallets');
  CollectionReference<Map<String, dynamic>> _categories(String hid) =>
      _house(hid).collection('categories');
  CollectionReference<Map<String, dynamic>> _transactions(String hid) =>
      _house(hid).collection('transactions');

  User get _user {
    final u = _auth.currentUser;
    if (u == null) throw LedgerException('You are signed out.');
    return u;
  }

  /// A write is saved on the phone immediately and sent when there is a
  /// connection. When offline the server never answers, so do not make the
  /// person wait for it: a rejection that arrives quickly (for example
  /// permission-denied) still surfaces, otherwise we carry on.
  Future<void> _settle(Future<void> write) {
    return write.timeout(const Duration(seconds: 2), onTimeout: () {});
  }

  // ---------------------------------------------------------------- wallets

  Future<void> addWallet(
    String hid, {
    required String name,
    required WalletType type,
    required int openingBalance,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw LedgerException('Give the wallet a name.');
    return _settle(_wallets(hid).doc().set({
      'name': trimmed,
      'type': type.name,
      'balance': openingBalance,
      'archived': false,
      'createdAt': FieldValue.serverTimestamp(),
    }));
  }

  Future<void> updateWallet(
    String hid,
    Wallet wallet, {
    required String name,
    required WalletType type,
    required bool archived,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw LedgerException('Give the wallet a name.');
    return _settle(_wallets(hid).doc(wallet.id).update({
      'name': trimmed,
      'type': type.name,
      'archived': archived,
    }));
  }

  // ------------------------------------------------------------- categories

  Future<void> saveCategory(
    String hid, {
    String? id,
    required String name,
    required TxType type,
    String? parentId,
    required int colorValue,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw LedgerException('Give the category a name.');
    final ref = id == null ? _categories(hid).doc() : _categories(hid).doc(id);
    return _settle(ref.set({
      'name': trimmed,
      'type': type.name,
      'parentId': parentId,
      'colorValue': colorValue,
    }));
  }

  /// Deletes a category, its subcategories and any budgets set on them.
  /// Transactions that used them keep their amounts and simply show as
  /// "Uncategorized". (A budget's document id is its category id.)
  Future<void> deleteCategory(
    String hid,
    Category category,
    List<Category> all,
  ) {
    final budgets = _house(hid).collection('budgets');
    final batch = _db.batch();
    batch.delete(_categories(hid).doc(category.id));
    batch.delete(budgets.doc(category.id));
    for (final c in all) {
      if (c.parentId == category.id) {
        batch.delete(_categories(hid).doc(c.id));
        batch.delete(budgets.doc(c.id));
      }
    }
    return _settle(batch.commit());
  }

  /// Colour for the next top-level category.
  int nextColor(int existingCount) =>
      categoryColors[existingCount % categoryColors.length];

  // ----------------------------------------------------------- transactions

  Map<String, int> _effect(
    TxType type,
    int amount,
    String walletId,
    String? toWalletId,
    int sign,
  ) {
    final a = amount * sign;
    switch (type) {
      case TxType.expense:
        return {walletId: -a};
      case TxType.income:
        return {walletId: a};
      case TxType.transfer:
        return {walletId: -a, if (toWalletId != null) toWalletId: a};
    }
  }

  Map<String, int> _merge(Map<String, int> a, Map<String, int> b) {
    final out = {...a};
    b.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
    return out;
  }

  void _applyDeltas(WriteBatch batch, String hid, Map<String, int> deltas) {
    deltas.forEach((walletId, delta) {
      if (delta != 0) {
        batch.update(_wallets(hid).doc(walletId), {
          'balance': FieldValue.increment(delta),
        });
      }
    });
  }

  void _validate(TxInput input) {
    if (input.amount <= 0) {
      throw LedgerException('Enter an amount greater than zero.');
    }
    if (input.type == TxType.transfer) {
      final to = input.toWalletId;
      if (to == null || to == input.walletId) {
        throw LedgerException('Pick two different wallets for a transfer.');
      }
    }
  }

  Future<void> addTransaction(String hid, TxInput input) {
    _validate(input);
    final user = _user;
    final batch = _db.batch();
    batch.set(_transactions(hid).doc(), {
      ...input.toFields(),
      'createdByUid': user.uid,
      'createdByName': user.displayName ?? user.email ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    _applyDeltas(
      batch,
      hid,
      _effect(input.type, input.amount, input.walletId, input.toWalletId, 1),
    );
    return _settle(batch.commit());
  }

  Future<void> updateTransaction(
    String hid,
    MoneyTransaction old,
    TxInput input,
  ) {
    _validate(input);
    final batch = _db.batch();
    batch.update(_transactions(hid).doc(old.id), input.toFields());
    // Undo the old effect and apply the new one in a single set of increments.
    final deltas = _merge(
      _effect(old.type, old.amount, old.walletId, old.toWalletId, -1),
      _effect(input.type, input.amount, input.walletId, input.toWalletId, 1),
    );
    _applyDeltas(batch, hid, deltas);
    return _settle(batch.commit());
  }

  Future<void> deleteTransaction(String hid, MoneyTransaction old) {
    final batch = _db.batch();
    batch.delete(_transactions(hid).doc(old.id));
    _applyDeltas(
      batch,
      hid,
      _effect(old.type, old.amount, old.walletId, old.toWalletId, -1),
    );
    return _settle(batch.commit());
  }
}
