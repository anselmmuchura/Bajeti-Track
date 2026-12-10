import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/household.dart';
import '../models/wallet.dart';
import '../providers.dart';
import '../widgets/picker_field.dart';

/// Create a wallet, or (with [wallet]) rename / retype / archive one.
/// The balance itself is only ever changed by transactions.
class WalletFormScreen extends ConsumerStatefulWidget {
  const WalletFormScreen({super.key, required this.household, this.wallet});

  final Household household;
  final Wallet? wallet;

  @override
  ConsumerState<WalletFormScreen> createState() => _WalletFormScreenState();
}

class _WalletFormScreenState extends ConsumerState<WalletFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _opening = TextEditingController();
  late WalletType _type;
  late bool _archived;
  bool _busy = false;

  Currency get _currency => Currency.byCode(widget.household.currency);

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.wallet?.name ?? '');
    _type = widget.wallet?.type ?? WalletType.cash;
    _archived = widget.wallet?.archived ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final ledger = ref.read(ledgerServiceProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final existing = widget.wallet;
      if (existing == null) {
        await ledger.addWallet(
          widget.household.id,
          name: _name.text,
          type: _type,
          openingBalance:
              _opening.text.trim().isEmpty ? 0 : _currency.parse(_opening.text)!,
        );
      } else {
        await ledger.updateWallet(
          widget.household.id,
          existing,
          name: _name.text,
          type: _type,
          archived: _archived,
        );
      }
      navigator.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.wallet;

    return Scaffold(
      appBar: AppBar(title: Text(existing == null ? 'New wallet' : 'Edit wallet')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              autofocus: existing == null,
              textCapitalization: TextCapitalization.words,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Cash, Family bank account',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 8),
            PickerField<WalletType>(
              label: 'Type',
              options: [
                for (final t in WalletType.values)
                  PickOption(value: t, label: t.label),
              ],
              value: _type,
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 16),
            if (existing == null)
              TextFormField(
                controller: _opening,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Opening balance (optional)',
                  prefixText: '${_currency.code} ',
                  border: const OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  return _currency.parse(v) == null ? 'Enter a valid amount' : null;
                },
              )
            else ...[
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Current balance',
                  border: OutlineInputBorder(),
                ),
                child: Text(_currency.format(existing.balance)),
              ),
              const SizedBox(height: 4),
              Text(
                'The balance changes when you add transactions.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Archived'),
                subtitle: const Text(
                  'Hide this wallet from lists and totals. Old '
                  'transactions are kept.',
                ),
                value: _archived,
                onChanged: (v) => setState(() => _archived = v),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
