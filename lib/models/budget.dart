import 'package:cloud_firestore/cloud_firestore.dart';

/// A monthly spending limit: `households/{hid}/budgets/{id}`.
///
/// The document id is the category id (or [overallId] for "all spending"), so
/// a category can only ever have one budget.
class Budget {
  const Budget({
    required this.id,
    required this.categoryId,
    required this.limit,
    required this.alertPercent,
  });

  static const String overallId = 'overall';

  final String id;

  /// Null for the overall budget (all expenses).
  final String? categoryId;

  /// Monthly limit in minor units.
  final int limit;

  /// Warn when this share of the limit has been spent (1-100).
  final int alertPercent;

  bool get isOverall => categoryId == null;

  factory Budget.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Budget(
      id: doc.id,
      categoryId: d['categoryId'] as String?,
      limit: (d['limit'] as num?)?.toInt() ?? 0,
      alertPercent: (d['alertPercent'] as num?)?.toInt() ?? 80,
    );
  }
}
