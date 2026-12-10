import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/palette.dart';

const _defaultExpense = [
  'Food & drink',
  'Transport',
  'Bills & utilities',
  'Shopping',
  'Health',
  'Entertainment',
  'Education',
  'Home',
  'Other',
];

const _defaultIncome = ['Salary', 'Business', 'Gifts', 'Other'];

DocumentReference<Map<String, dynamic>> _house(
  FirebaseFirestore db,
  String hid,
) =>
    db.collection('households').doc(hid);

void _addCategories(WriteBatch batch, DocumentReference<Map<String, dynamic>> house) {
  var i = 0;
  void add(String name, String type) {
    batch.set(house.collection('categories').doc(), {
      'name': name,
      'type': type,
      'parentId': null,
      'colorValue': categoryColors[i % categoryColors.length],
    });
    i++;
  }

  for (final n in _defaultExpense) {
    add(n, 'expense');
  }
  for (final n in _defaultIncome) {
    add(n, 'income');
  }
}

/// Gives a brand-new household a Cash wallet and a starter set of categories.
/// Runs after the household document exists (the security rules look it up).
Future<void> seedDefaults(FirebaseFirestore db, String hid) async {
  final house = _house(db, hid);
  final batch = db.batch();
  batch.set(house.collection('wallets').doc(), {
    'name': 'Cash',
    'type': 'cash',
    'balance': 0,
    'archived': false,
    'createdAt': FieldValue.serverTimestamp(),
  });
  _addCategories(batch, house);
  await batch.commit();
}

/// Used by the "add default categories" button on an empty categories list.
Future<void> seedDefaultCategories(FirebaseFirestore db, String hid) async {
  final batch = db.batch();
  _addCategories(batch, _house(db, hid));
  await batch.commit();
}
