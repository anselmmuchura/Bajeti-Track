import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../core/dates.dart';

enum DebtDirection {
  /// Money I have to pay back.
  owe('I owe'),

  /// Money someone has to pay back to me.
  owed('Owed to me');

  const DebtDirection(this.label);

  final String label;

  static DebtDirection fromName(String? name) {
    return DebtDirection.values.firstWhere(
      (d) => d.name == name,
      orElse: () => DebtDirection.owe,
    );
  }
}

/// `households/{hid}/debts/{id}`. [paid] is kept up to date with atomic
/// increments whenever a repayment is recorded.
class Debt {
  const Debt({
    required this.id,
    required this.direction,
    required this.person,
    required this.amount,
    required this.paid,
    required this.note,
    this.dueDate,
  });

  final String id;
  final DebtDirection direction;
  final String person;

  /// Original amount, minor units.
  final int amount;

  /// Repaid so far, minor units.
  final int paid;
  final String note;
  final DateTime? dueDate;

  int get remaining => amount > paid ? amount - paid : 0;
  bool get settled => paid >= amount;
  double get progress =>
      amount <= 0 ? 0 : (paid / amount).clamp(0.0, 1.0).toDouble();

  /// Days from today to the due date: negative when overdue, null when there
  /// is no due date.
  int? daysUntilDue(DateTime now) {
    final due = dueDate;
    if (due == null) return null;
    return daysBetween(now, due);
  }

  bool isOverdue(DateTime now) {
    final days = daysUntilDue(now);
    return !settled && days != null && days < 0;
  }

  /// "Overdue by 3 days", "Due today", "Due in 5 days", ... or null when
  /// there is nothing to say (settled, or no due date).
  String? dueText(DateTime now) {
    final days = daysUntilDue(now);
    if (settled || days == null) return null;
    String n(int d) => d == 1 ? '1 day' : '$d days';
    if (days < 0) return 'Overdue by ${n(-days)}';
    if (days == 0) return 'Due today';
    if (days == 1) return 'Due tomorrow';
    if (days <= 30) return 'Due in ${n(days)}';
    return 'Due ${DateFormat.yMMMd().format(dueDate!)}';
  }

  factory Debt.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Debt(
      id: doc.id,
      direction: DebtDirection.fromName(d['direction'] as String?),
      person: (d['person'] as String?) ?? '',
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      paid: (d['paid'] as num?)?.toInt() ?? 0,
      note: (d['note'] as String?) ?? '',
      dueDate: (d['dueDate'] as Timestamp?)?.toDate(),
    );
  }
}

/// `households/{hid}/debts/{id}/payments/{id}`.
class DebtPayment {
  const DebtPayment({
    required this.id,
    required this.amount,
    required this.date,
    required this.note,
    required this.createdByName,
  });

  final String id;
  final int amount;
  final DateTime date;
  final String note;
  final String createdByName;

  factory DebtPayment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return DebtPayment(
      id: doc.id,
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: (d['note'] as String?) ?? '',
      createdByName: (d['createdByName'] as String?) ?? '',
    );
  }
}
