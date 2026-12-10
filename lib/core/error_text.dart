import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/export_service.dart';
import '../services/household_service.dart';
import '../services/ledger_service.dart';
import '../services/planning_service.dart';

/// Turns exceptions into short messages that are safe to show to people.
String friendlyError(Object error) {
  if (error is HouseholdException) return error.message;
  if (error is LedgerException) return error.message;
  if (error is PlanningException) return error.message;
  if (error is ExportException) return error.message;

  // FirebaseAuthException is a FirebaseException, so check it first.
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Choose a stronger password (at least 6 characters).';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
    }
    return error.message ?? 'Authentication failed.';
  }

  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'You do not have permission to do that.';
      case 'unavailable':
        return 'No connection. Please try again when you are online.';
    }
    return error.message ?? 'Something went wrong.';
  }

  return 'Something went wrong. Please try again.';
}
