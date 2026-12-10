import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/settle.dart';
import '../models/budget.dart';
import '../models/debt.dart';
import '../models/goal.dart';

class PlanningException implements Exception {
  PlanningException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// All writes for budgets, savings goals and debts.
///
/// Goal `saved` and debt `paid` are changed with `FieldValue.increment` in the
/// same batch as the contribution / payment, so the totals always agree with
/// the history and two phones can write at the same time (or offline) without
/// losing each other's changes. Goals and debts are tracked separately from
/// wallets: they do not change any wallet balance.
class PlanningService {
  PlanningService(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _house(String hid) =>
      _db.collection('households').doc(hid);
  CollectionReference<Map<String, dynamic>> _budgets(String hid) =>
      _house(hid).collection('budgets');
  CollectionReference<Map<String, dynamic>> _goals(String hid) =>
      _house(hid).collection('goals');
  CollectionReference<Map<String, dynamic>> _debts(String hid) =>
      _house(hid).collection('debts');

  User get _user {
    final u = _auth.currentUser;
    if (u == null) throw PlanningException('You are signed out.');
    return u;
  }

  String get _byName {
    final u = _user;
    return u.displayName ?? u.email ?? '';
  }

  // ---------------------------------------------------------------- budgets

  /// Creates or replaces the budget with id [budgetId]: a category id, or
  /// [Budget.overallId] for all spending.
  Future<void> saveBudget(
    String hid, {
    required String budgetId,
    required int limit,
    required int alertPercent,
  }) {
    if (limit <= 0) {
      throw PlanningException('Enter a budget amount greater than zero.');
    }
    final pct = alertPercent < 1 ? 1 : (alertPercent > 100 ? 100 : alertPercent);
    return settleWrite(_budgets(hid).doc(budgetId).set({
      'categoryId': budgetId == Budget.overallId ? null : budgetId,
      'limit': limit,
      'alertPercent': pct,
      'updatedAt': FieldValue.serverTimestamp(),
    }));
  }

  Future<void> deleteBudget(String hid, String budgetId) {
    return settleWrite(_budgets(hid).doc(budgetId).delete());
  }

  // ------------------------------------------------------------------ goals

  Future<void> saveGoal(
    String hid, {
    Goal? existing,
    required String name,
    required int target,
    DateTime? targetDate,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw PlanningException('Give the goal a name.');
    if (target <= 0) {
      throw PlanningException('Enter a target amount greater than zero.');
    }
    final Map<String, dynamic> fields = {
      'name': trimmed,
      'target': target,
      'targetDate': targetDate == null ? null : Timestamp.fromDate(targetDate),
    };
    if (existing == null) {
      return settleWrite(_goals(hid).doc().set({
        ...fields,
        'saved': 0,
        'createdAt': FieldValue.serverTimestamp(),
      }));
    }
    return settleWrite(_goals(hid).doc(existing.id).update(fields));
  }

  /// Deletes a goal and its history of contributions.
  Future<void> deleteGoal(String hid, Goal goal) async {
    final ref = _goals(hid).doc(goal.id);
    var children = <DocumentReference<Map<String, dynamic>>>[];
    try {
      final snap = await ref.collection('contributions').get();
      children = snap.docs.map((d) => d.reference).toList();
    } catch (_) {
      // Could not list the history (offline, nothing cached): still remove
      // the goal itself.
    }
    await _deleteWithChildren(ref, children);
  }

  /// [amount] is positive to put money in, negative to take money out.
  Future<void> addContribution(
    String hid,
    Goal goal, {
    required int amount,
    String note = '',
    DateTime? date,
  }) {
    if (amount == 0) throw PlanningException('Enter an amount.');
    if (goal.saved + amount < 0) {
      throw PlanningException('You cannot take out more than has been saved.');
    }
    final user = _user;
    final batch = _db.batch();
    batch.set(_goals(hid).doc(goal.id).collection('contributions').doc(), {
      'amount': amount,
      'date': Timestamp.fromDate(date ?? DateTime.now()),
      'note': note.trim(),
      'createdByUid': user.uid,
      'createdByName': _byName,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_goals(hid).doc(goal.id), {
      'saved': FieldValue.increment(amount),
    });
    return settleWrite(batch.commit());
  }

  Future<void> deleteContribution(
    String hid,
    Goal goal,
    GoalContribution contribution,
  ) {
    if (goal.saved - contribution.amount < 0) {
      throw PlanningException(
        'Removing this entry would make the saved amount negative. '
        'Remove the later withdrawals first.',
      );
    }
    final batch = _db.batch();
    batch.delete(
      _goals(hid).doc(goal.id).collection('contributions').doc(contribution.id),
    );
    batch.update(_goals(hid).doc(goal.id), {
      'saved': FieldValue.increment(-contribution.amount),
    });
    return settleWrite(batch.commit());
  }

  // ------------------------------------------------------------------ debts

  Future<void> saveDebt(
    String hid, {
    Debt? existing,
    required DebtDirection direction,
    required String person,
    required int amount,
    DateTime? dueDate,
    String note = '',
  }) {
    final trimmed = person.trim();
    if (trimmed.isEmpty) throw PlanningException('Enter who this is with.');
    if (amount <= 0) {
      throw PlanningException('Enter an amount greater than zero.');
    }
    if (existing != null && amount < existing.paid) {
      throw PlanningException(
        'The amount cannot be less than what has already been repaid.',
      );
    }
    final Map<String, dynamic> fields = {
      'direction': direction.name,
      'person': trimmed,
      'amount': amount,
      'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate),
      'note': note.trim(),
    };
    if (existing == null) {
      return settleWrite(_debts(hid).doc().set({
        ...fields,
        'paid': 0,
        'createdAt': FieldValue.serverTimestamp(),
      }));
    }
    return settleWrite(_debts(hid).doc(existing.id).update(fields));
  }

  /// Deletes a debt and its repayment history.
  Future<void> deleteDebt(String hid, Debt debt) async {
    final ref = _debts(hid).doc(debt.id);
    var children = <DocumentReference<Map<String, dynamic>>>[];
    try {
      final snap = await ref.collection('payments').get();
      children = snap.docs.map((d) => d.reference).toList();
    } catch (_) {
      // See deleteGoal.
    }
    await _deleteWithChildren(ref, children);
  }

  Future<void> addPayment(
    String hid,
    Debt debt, {
    required int amount,
    String note = '',
    DateTime? date,
  }) {
    if (amount <= 0) {
      throw PlanningException('Enter an amount greater than zero.');
    }
    if (debt.paid + amount > debt.amount) {
      throw PlanningException('That is more than the amount still open.');
    }
    final user = _user;
    final batch = _db.batch();
    batch.set(_debts(hid).doc(debt.id).collection('payments').doc(), {
      'amount': amount,
      'date': Timestamp.fromDate(date ?? DateTime.now()),
      'note': note.trim(),
      'createdByUid': user.uid,
      'createdByName': _byName,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_debts(hid).doc(debt.id), {
      'paid': FieldValue.increment(amount),
    });
    return settleWrite(batch.commit());
  }

  Future<void> deletePayment(String hid, Debt debt, DebtPayment payment) {
    final batch = _db.batch();
    batch.delete(
      _debts(hid).doc(debt.id).collection('payments').doc(payment.id),
    );
    batch.update(_debts(hid).doc(debt.id), {
      'paid': FieldValue.increment(-payment.amount),
    });
    return settleWrite(batch.commit());
  }

  // ---------------------------------------------------------------- helpers

  /// Deletes [children] (in batches of 400) and then [parent].
  Future<void> _deleteWithChildren(
    DocumentReference<Map<String, dynamic>> parent,
    List<DocumentReference<Map<String, dynamic>>> children,
  ) {
    final writes = <Future<void>>[];
    for (var i = 0; i < children.length; i += 400) {
      final batch = _db.batch();
      for (final c in children.skip(i).take(400)) {
        batch.delete(c);
      }
      writes.add(batch.commit());
    }
    final last = _db.batch();
    last.delete(parent);
    writes.add(last.commit());
    return settleWrite(Future.wait(writes).then((_) {}));
  }
}
