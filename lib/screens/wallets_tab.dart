import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/household.dart';
import '../models/wallet.dart';
import '../providers.dart';
import '../widgets/balance_card.dart';
import 'wallet_form_screen.dart';

class WalletsTab extends ConsumerWidget {
  const WalletsTab({super.key, required this.household});

  final Household household;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = Currency.byCode(household.currency);
    final wallets = ref.watch(walletsProvider(household.id));

    return wallets.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(friendlyError(e))),
      data: (list) {
        final active = list.where((w) => !w.archived).toList();
        final archived = list.where((w) => w.archived).toList();
        final total = active.fold<int>(0, (sum, w) => sum + w.balance);

        Widget tile(Wallet w) => ListTile(
              leading: CircleAvatar(child: Icon(w.type.icon)),
              title: Text(w.name),
              subtitle: Text(w.type.label),
              trailing: Text(
                currency.format(w.balance),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: w.balance < 0
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      WalletFormScreen(household: household, wallet: w),
                ),
              ),
            );

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            BalanceCard(
              total: total,
              currency: currency,
              caption: 'Total across ${active.length} '
                  '${active.length == 1 ? 'wallet' : 'wallets'}',
            ),
            const SizedBox(height: 8),
            if (active.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  'No wallets yet. Tap Wallet to add cash, a bank account, '
                  'a card or an e-wallet.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final w in active) tile(w),
            if (archived.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 4),
                child: Text(
                  'Archived',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final w in archived) tile(w),
            ],
          ],
        );
      },
    );
  }
}
