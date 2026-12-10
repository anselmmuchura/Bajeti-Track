import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../models/household.dart';
import '../providers.dart';
import 'budgets_screen.dart';
import 'categories_screen.dart';
import 'debts_screen.dart';
import 'export_screen.dart';
import 'goals_screen.dart';
import 'invite_partner_screen.dart';
import 'security_screen.dart';

/// "More" tab: the two people on the account, the spouse invite,
/// categories and sign out.
class AccountTab extends ConsumerWidget {
  const AccountTab({super.key, required this.household});

  final Household household;

  Future<void> _cancelInvite(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(householdServiceProvider).cancelInvite(household);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(currentUidProvider);
    final theme = Theme.of(context);
    final pending = household.pendingInviteEmail;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Members', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (final m in household.members)
                ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      m.displayName.isNotEmpty
                          ? m.displayName[0].toUpperCase()
                          : '?',
                    ),
                  ),
                  title: Text(
                    m.uid == myUid ? '${m.displayName} (you)' : m.displayName,
                  ),
                  subtitle: Text(m.email),
                  trailing: m.uid == household.ownerUid
                      ? const Chip(label: Text('Owner'))
                      : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: household.isFull
                ? const Row(
                    children: [
                      Icon(Icons.favorite, color: Colors.pink),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Both of you are connected. Entries sync '
                          'between your phones.',
                        ),
                      ),
                    ],
                  )
                : pending != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Invitation sent to $pending',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'They need to sign up or sign in with this '
                            'email and tap Accept.',
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => _cancelInvite(context, ref),
                            child: const Text('Cancel invitation'),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Share this account with your spouse',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Up to two people can use one account. '
                            'Everything you record syncs to both phones.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            icon: const Icon(Icons.person_add_alt_1),
                            label: const Text('Invite your spouse'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    InvitePartnerScreen(household: household),
                              ),
                            ),
                          ),
                        ],
                      ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.pie_chart_outline),
                title: const Text('Budgets'),
                subtitle: const Text('Monthly limits with warnings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BudgetsScreen(household: household),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Savings goals'),
                subtitle: const Text('Save towards something together'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GoalsScreen(household: household),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.money_off_outlined),
                title: const Text('Debts'),
                subtitle: const Text('Money you owe and money owed to you'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DebtsScreen(household: household),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.category_outlined),
                title: const Text('Categories'),
                subtitle: const Text('Add, rename or remove categories'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CategoriesScreen(household: household),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: const Text('Export data'),
                subtitle: const Text('CSV or Excel, for backup or analysis'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ExportScreen(household: household),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Security'),
                subtitle: const Text('Passcode lock'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SecurityScreen(),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: () => ref.read(authServiceProvider).signOut(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
