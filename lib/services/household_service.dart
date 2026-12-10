import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/household.dart';
import '../models/invite.dart';
import 'default_data.dart';

class HouseholdException implements Exception {
  HouseholdException(this.message);
  final String message;

  @override
  String toString() => message;
}

class HouseholdService {
  HouseholdService(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _households =>
      _db.collection('households');
  CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection('invites');
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  User get _user {
    final u = _auth.currentUser;
    if (u == null) throw HouseholdException('You are signed out.');
    return u;
  }

  Map<String, dynamic> _memberMap(User u) => {
        'displayName': u.displayName ?? '',
        'email': (u.email ?? '').toLowerCase(),
      };

  /// Creates a new household with the current user as its only member.
  Future<String> createHousehold(String name, String currencyCode) async {
    final user = _user;
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw HouseholdException('Please give your household a name.');
    }
    final ref = _households.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'name': trimmed,
      'ownerUid': user.uid,
      'currency': currencyCode,
      'memberUids': [user.uid],
      'members': {user.uid: _memberMap(user)},
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _users.doc(user.uid),
      {
        'email': (user.email ?? '').toLowerCase(),
        'displayName': user.displayName ?? '',
        'householdId': ref.id,
      },
      SetOptions(merge: true),
    );
    await batch.commit();
    // Starter wallet and categories. Not critical: if this fails the person
    // can add the defaults from the categories screen.
    try {
      await seedDefaults(_db, ref.id);
    } catch (_) {}
    return ref.id;
  }

  /// Invites a spouse by email. A household holds at most two people, so
  /// this is refused (client side and in firestore.rules) once it is full.
  Future<void> inviteSpouse(Household household, String email) async {
    final user = _user;
    final target = email.trim().toLowerCase();

    if (target.isEmpty || !target.contains('@')) {
      throw HouseholdException('Enter a valid email address.');
    }
    if (target == (user.email ?? '').toLowerCase()) {
      throw HouseholdException('You cannot invite yourself.');
    }
    if (household.isFull) {
      throw HouseholdException(
        'This account already has ${Household.maxMembers} members.',
      );
    }

    final batch = _db.batch();
    final old = household.pendingInviteEmail;
    if (old != null && old != target) {
      batch.delete(_invites.doc(old));
    }
    batch.set(_invites.doc(target), {
      'invitedEmail': target,
      'householdId': household.id,
      'householdName': household.name,
      'invitedByUid': user.uid,
      'invitedByName': user.displayName ?? user.email ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_households.doc(household.id), {'pendingInviteEmail': target});
    await batch.commit();
  }

  /// Withdraws the pending invitation (if any).
  Future<void> cancelInvite(Household household) async {
    final email = household.pendingInviteEmail;
    if (email == null) return;
    try {
      await _invites.doc(email).delete();
    } on FirebaseException catch (e) {
      // The invitee may have declined already (doc gone) - nothing to delete.
      if (e.code != 'permission-denied') rethrow;
    }
    await _households.doc(household.id).update({
      'pendingInviteEmail': FieldValue.delete(),
    });
  }

  /// Joins the inviting household. Needs a connection (no offline queueing
  /// is wanted for something that depends on the server-side invite).
  Future<void> acceptInvite(Invite invite) async {
    final user = _user;
    final batch = _db.batch();
    batch.update(_households.doc(invite.householdId), {
      'memberUids': FieldValue.arrayUnion([user.uid]),
      'members.${user.uid}': _memberMap(user),
      'pendingInviteEmail': FieldValue.delete(),
    });
    batch.delete(_invites.doc(invite.email));
    batch.set(
      _users.doc(user.uid),
      {
        'email': (user.email ?? '').toLowerCase(),
        'displayName': user.displayName ?? '',
        'householdId': invite.householdId,
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> declineInvite(Invite invite) async {
    await _invites.doc(invite.email).delete();
  }
}
