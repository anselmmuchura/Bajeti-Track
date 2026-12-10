import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../providers.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'join_or_create_screen.dart';
import 'verify_email_screen.dart';

/// Decides which screen to show:
/// signed out -> sign in / sign up
/// unverified -> verify email
/// no household yet -> accept invite or create household
/// otherwise -> home
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);

    return auth.when(
      loading: () => const _Splash(),
      error: (e, _) => _Splash(message: friendlyError(e)),
      data: (user) {
        if (user == null) return const AuthScreen();
        if (!user.emailVerified) return const VerifyEmailScreen();

        final profile = ref.watch(userProfileProvider);
        return profile.when(
          loading: () => const _Splash(),
          error: (e, _) => _Splash(message: friendlyError(e)),
          data: (p) {
            final householdId = p?.householdId;
            if (householdId == null) return const JoinOrCreateScreen();
            return HomeScreen(householdId: householdId);
          },
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: message == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Text(message!, textAlign: TextAlign.center),
              ),
      ),
    );
  }
}
