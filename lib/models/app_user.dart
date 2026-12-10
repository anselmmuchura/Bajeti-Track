import 'package:cloud_firestore/cloud_firestore.dart';

/// Profile document at `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.householdId,
  });

  final String uid;
  final String email;
  final String displayName;

  /// The household (shared account) this user belongs to, if any.
  final String? householdId;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return AppUser(
      uid: doc.id,
      email: (d['email'] as String?) ?? '',
      displayName: (d['displayName'] as String?) ?? '',
      householdId: d['householdId'] as String?,
    );
  }
}
