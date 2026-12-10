import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../models/household.dart';
import '../providers.dart';
import 'account_tab.dart';
import 'add_edit_transaction_screen.dart';
import 'search_screen.dart';
import 'transactions_tab.dart';
import 'wallet_form_screen.dart';
import 'wallets_tab.dart';

/// Loads the household, then shows the main app with bottom navigation.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.householdId});

  final String householdId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final household = ref.watch(householdProvider(householdId));

    return household.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => _Problem(message: friendlyError(e)),
      data: (h) => h == null
          ? const _Problem(message: 'We could not find your account.')
          : _HomeShell(household: h),
    );
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.household});

  final Household household;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _index = 0;

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.household;

    final title = switch (_index) {
      0 => 'Transactions',
      1 => 'Wallets',
      _ => h.name,
    };

    final Widget? fab = switch (_index) {
      0 => FloatingActionButton.extended(
          onPressed: () => _push(AddEditTransactionScreen(household: h)),
          icon: const Icon(Icons.add),
          label: const Text('Add'),
        ),
      1 => FloatingActionButton.extended(
          onPressed: () => _push(WalletFormScreen(household: h)),
          icon: const Icon(Icons.add),
          label: const Text('Wallet'),
        ),
      _ => null,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (_index == 0)
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search),
              onPressed: () => _push(SearchScreen(household: h)),
            ),
        ],
      ),
      // IndexedStack keeps each tab alive, so the chosen period survives
      // switching to Wallets and back.
      body: IndexedStack(
        index: _index,
        children: [
          TransactionsTab(household: h),
          WalletsTab(household: h),
          AccountTab(household: h),
        ],
      ),
      floatingActionButton: fab,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Wallets',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

class _Problem extends ConsumerWidget {
  const _Problem({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => ref.read(authServiceProvider).signOut(),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
