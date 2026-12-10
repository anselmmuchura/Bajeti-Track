import 'package:cloud_firestore/cloud_firestore.dart';

/// Invitation document at `invites/{lowercased invited email}`.
/// Keying by email means an invite can only be read/accepted by the person
/// whose verified login email matches the document id.
class Invite {
  const Invite({
    required this.email,
    required this.householdId,
    required this.householdName,
    required this.invitedByName,
  });

  final String email;
  final String householdId;
  final String householdName;
  final String invitedByName;

  factory Invite.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Invite(
      email: doc.id,
      householdId: (d['householdId'] as String?) ?? '',
      householdName: (d['householdName'] as String?) ?? 'a household',
      invitedByName: (d['invitedByName'] as String?) ?? 'Your partner',
    );
  }
}
