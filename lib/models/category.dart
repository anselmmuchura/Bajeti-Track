import 'package:cloud_firestore/cloud_firestore.dart';

import 'tx_type.dart';

/// `households/{hid}/categories/{id}`. A category with a [parentId] is a
/// subcategory of that parent (one level deep).
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.type,
    required this.colorValue,
    this.parentId,
  });

  final String id;
  final String name;

  /// Only [TxType.expense] or [TxType.income].
  final TxType type;
  final int colorValue;
  final String? parentId;

  bool get isSub => parentId != null;

  factory Category.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Category(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Category',
      type: TxType.fromName(d['type'] as String?),
      colorValue: (d['colorValue'] as num?)?.toInt() ?? 0xFF78909C,
      parentId: d['parentId'] as String?,
    );
  }
}
