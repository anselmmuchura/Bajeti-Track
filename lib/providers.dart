import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/app_user.dart';
import 'models/budget.dart';
import 'models/category.dart';
import 'models/debt.dart';
import 'models/goal.dart';
import 'models/household.dart';
import 'models/invite.dart';
import 'models/money_transaction.dart';
import 'models/wallet.dart';
import 'services/auth_service.dart';
import 'services/export_service.dart';
import 'services/household_service.dart';
import 'services/ledger_service.dart';
import 'services/planning_service.dart';

/// `asyncValue.dataOrNull`: the data when there is some, otherwise null.
extension AsyncValueData<T> on AsyncValue<T> {
  T? get dataOrNull => whenOrNull<T>(data: (v) => v);
}

final firebaseAuthProvider =
    Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

final firestoreProvider =
    Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

/// Emits on sign-in/out, profile changes and email verification.
final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(firebaseAuthProvider).userChanges(),
);

/// The signed-in user's uid (null when signed out). Only changes when the
/// user actually changes, not on every token refresh.
final currentUidProvider = Provider<String?>((ref) {
  return ref.watch(
    authStateProvider.select((v) => v.whenOrNull(data: (u) => u?.uid)),
  );
});

final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

final householdServiceProvider = Provider<HouseholdService>(
  (ref) => HouseholdService(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

final ledgerServiceProvider = Provider<LedgerService>(
  (ref) => LedgerService(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

final planningServiceProvider = Provider<PlanningService>(
  (ref) => PlanningService(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

final exportServiceProvider = Provider<ExportService>(
  (ref) => ExportService(ref.watch(firestoreProvider)),
);

/// `users/{uid}` for the signed-in user.
final userProfileProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream<AppUser?>.value(null);
  return ref
      .watch(firestoreProvider)
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);
});

final householdProvider =
    StreamProvider.family<Household?, String>((ref, householdId) {
  return ref
      .watch(firestoreProvider)
      .collection('households')
      .doc(householdId)
      .snapshots()
      .map((s) => s.exists ? Household.fromDoc(s) : null);
});

CollectionReference<Map<String, dynamic>> _sub(
  Ref ref,
  String householdId,
  String name,
) {
  return ref
      .watch(firestoreProvider)
      .collection('households')
      .doc(householdId)
      .collection(name);
}

/// Wallets of a household, sorted by name (archived ones included).
final walletsProvider =
    StreamProvider.family<List<Wallet>, String>((ref, householdId) {
  return _sub(ref, householdId, 'wallets').snapshots().map((s) {
    final list = s.docs.map(Wallet.fromDoc).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  });
});

final categoriesProvider =
    StreamProvider.family<List<Category>, String>((ref, householdId) {
  return _sub(ref, householdId, 'categories').snapshots().map((s) {
    final list = s.docs.map(Category.fromDoc).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  });
});

/// Household + time span for [transactionsInRangeProvider]. [end] is
/// exclusive. (A record, so equal values share one provider instance.)
typedef RangeKey = ({String hid, DateTime start, DateTime end});

/// Live list of the transactions inside a period, newest first. A range on a
/// single field needs no extra Firestore index.
final transactionsInRangeProvider =
    StreamProvider.family<List<MoneyTransaction>, RangeKey>((ref, key) {
  return _sub(ref, key.hid, 'transactions')
      .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(key.start))
      .where('date', isLessThan: Timestamp.fromDate(key.end))
      .orderBy('date', descending: true)
      .snapshots()
      .map((s) => s.docs.map(MoneyTransaction.fromDoc).toList());
});

/// Most recent [searchLoadLimit] transactions, fetched once for the search
/// screen (Firestore cannot search text, so searching happens on the phone).
const int searchLoadLimit = 5000;

final allTransactionsProvider = FutureProvider.autoDispose
    .family<List<MoneyTransaction>, String>((ref, householdId) async {
  final snap = await _sub(ref, householdId, 'transactions')
      .orderBy('date', descending: true)
      .limit(searchLoadLimit)
      .get();
  return snap.docs.map(MoneyTransaction.fromDoc).toList();
});

/// A document inside a household (goal or debt) whose history is listed.
typedef ItemKey = ({String hid, String id});

final budgetsProvider =
    StreamProvider.family<List<Budget>, String>((ref, householdId) {
  return _sub(ref, householdId, 'budgets')
      .snapshots()
      .map((s) => s.docs.map(Budget.fromDoc).toList());
});

final goalsProvider =
    StreamProvider.family<List<Goal>, String>((ref, householdId) {
  return _sub(ref, householdId, 'goals').snapshots().map((s) {
    final list = s.docs.map(Goal.fromDoc).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  });
});

/// Open debts first (soonest due date first, no date last), then settled.
final debtsProvider =
    StreamProvider.family<List<Debt>, String>((ref, householdId) {
  return _sub(ref, householdId, 'debts').snapshots().map((s) {
    final list = s.docs.map(Debt.fromDoc).toList();
    list.sort((a, b) {
      if (a.settled != b.settled) return a.settled ? 1 : -1;
      final ad = a.dueDate;
      final bd = b.dueDate;
      if (ad != null && bd != null) {
        final c = ad.compareTo(bd);
        if (c != 0) return c;
      } else if (ad != null) {
        return -1;
      } else if (bd != null) {
        return 1;
      }
      return a.person.toLowerCase().compareTo(b.person.toLowerCase());
    });
    return list;
  });
});

final goalContributionsProvider =
    StreamProvider.family<List<GoalContribution>, ItemKey>((ref, key) {
  return _sub(ref, key.hid, 'goals')
      .doc(key.id)
      .collection('contributions')
      .orderBy('date', descending: true)
      .snapshots()
      .map((s) => s.docs.map(GoalContribution.fromDoc).toList());
});

final debtPaymentsProvider =
    StreamProvider.family<List<DebtPayment>, ItemKey>((ref, key) {
  return _sub(ref, key.hid, 'debts')
      .doc(key.id)
      .collection('payments')
      .orderBy('date', descending: true)
      .snapshots()
      .map((s) => s.docs.map(DebtPayment.fromDoc).toList());
});

/// An invitation addressed to the signed-in (and verified) email, if any.
final pendingInviteProvider = StreamProvider<Invite?>((ref) {
  final email = ref.watch(
    authStateProvider.select(
      (v) => v.whenOrNull(
        data: (u) =>
            (u != null && u.emailVerified) ? u.email?.toLowerCase() : null,
      ),
    ),
  );
  if (email == null) return Stream<Invite?>.value(null);
  return ref
      .watch(firestoreProvider)
      .collection('invites')
      .doc(email)
      .snapshots()
      .map((s) => s.exists ? Invite.fromDoc(s) : null);
});
