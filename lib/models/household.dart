import 'package:cloud_firestore/cloud_firestore.dart';

class HouseholdMember {
  const HouseholdMember({
    required this.uid,
    required this.displayName,
    required this.email,
  });

  final String uid;
  final String displayName;
  final String email;
}

/// The shared account. Document at `households/{id}`.
/// Holds at most [maxMembers] people (enforced in firestore.rules).
class Household {
  const Household({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.memberUids,
    required this.members,
    this.currency = 'USD',
    this.pendingInviteEmail,
  });

  static const int maxMembers = 2;

  final String id;
  final String name;
  final String ownerUid;
  final List<String> memberUids;
  final List<HouseholdMember> members;

  /// ISO code of the currency everything in this account is tracked in.
  final String currency;
  final String? pendingInviteEmail;

  bool get isFull => memberUids.length >= maxMembers;

  factory Household.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    final rawMembers = (d['members'] as Map<String, dynamic>?) ?? {};
    final members = rawMembers.entries.map((e) {
      final m = (e.value as Map<String, dynamic>?) ?? {};
      return HouseholdMember(
        uid: e.key,
        displayName: (m['displayName'] as String?) ?? '',
        email: (m['email'] as String?) ?? '',
      );
    }).toList();

    return Household(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Household',
      ownerUid: (d['ownerUid'] as String?) ?? '',
      memberUids: List<String>.from((d['memberUids'] as List?) ?? const []),
      members: members,
      currency: (d['currency'] as String?) ?? 'USD',
      pendingInviteEmail: d['pendingInviteEmail'] as String?,
    );
  }
}
