import 'package:cloud_firestore/cloud_firestore.dart';

/// A savings goal: `households/{hid}/goals/{id}`. [saved] is kept up to date
/// with atomic increments whenever money is added or taken out.
class Goal {
  const Goal({
    required this.id,
    required this.name,
    required this.target,
    required this.saved,
    this.targetDate,
  });

  final String id;
  final String name;

  /// Minor units.
  final int target;
  final int saved;
  final DateTime? targetDate;

  int get remaining => target > saved ? target - saved : 0;
  bool get reached => saved >= target;
  double get progress =>
      target <= 0 ? 0 : (saved / target).clamp(0.0, 1.0).toDouble();

  factory Goal.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Goal(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Goal',
      target: (d['target'] as num?)?.toInt() ?? 0,
      saved: (d['saved'] as num?)?.toInt() ?? 0,
      targetDate: (d['targetDate'] as Timestamp?)?.toDate(),
    );
  }
}

/// `households/{hid}/goals/{id}/contributions/{id}`. [amount] is positive for
/// money put in and negative for money taken out.
class GoalContribution {
  const GoalContribution({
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

  factory GoalContribution.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return GoalContribution(
      id: doc.id,
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: (d['note'] as String?) ?? '',
      createdByName: (d['createdByName'] as String?) ?? '',
    );
  }
}
