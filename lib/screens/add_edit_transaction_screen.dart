import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/budget_math.dart';
import '../core/error_text.dart';
import '../core/money.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/money_transaction.dart';
import '../models/tx_type.dart';
import '../models/wallet.dart';
import '../providers.dart';
import '../widgets/picker_field.dart';

class AddEditTransactionScreen extends ConsumerStatefulWidget {
  const AddEditTransactionScreen({
    super.key,
    required this.household,
    this.existing,
  });

  final Household household;
  final MoneyTransaction? existing;

  @override
  ConsumerState<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState
    extends ConsumerState<AddEditTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;

  late TxType _type;
  String? _walletId;
  String? _toWalletId;
  String? _categoryId;
  late DateTime _date;
  bool _busy = false;

  Currency get _currency => Currency.byCode(widget.household.currency);
  String get _hid => widget.household.id;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? TxType.expense;
    _walletId = e?.walletId;
    _toWalletId = e?.toWalletId;
    _categoryId = e?.categoryId;
    _date = e?.date ?? DateTime.now();
    _amount = TextEditingController(
      text: e == null ? '' : _currency.toInput(e.amount),
    );
    _note = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  List<PickOption<String>> _categoryOptions(List<Category> all) {
    final ofType = all.where((c) => c.type == _type).toList();
    final out = <PickOption<String>>[];
    for (final parent in ofType.where((c) => c.parentId == null)) {
      out.add(PickOption(value: parent.id, label: parent.name));
      for (final child in ofType.where((c) => c.parentId == parent.id)) {
        out.add(PickOption(value: child.id, label: child.name, indent: true));
      }
    }
    return out;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null) return;
    // Keep the time of day so entries made the same day stay in order.
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  /// Budgets this expense pushes past their warning level or limit, as
  /// ready-to-show messages. Never blocks saving: if anything goes wrong
  /// (or the month's data is not available) there is simply no warning.
  Future<List<String>> _budgetWarnings(
    TxInput input,
    MoneyTransaction? existing,
  ) async {
    if (input.type != TxType.expense) return const [];
    try {
      final budgets =
          ref.read(budgetsProvider(_hid)).dataOrNull ?? const <Budget>[];
      if (budgets.isEmpty) return const [];
      final categories =
          ref.read(categoriesProvider(_hid)).dataOrNull ?? const <Category>[];

      final start = DateTime(input.date.year, input.date.month, 1);
      final end = DateTime(input.date.year, input.date.month + 1, 1);
      final before = await ref
          .read(
            transactionsInRangeProvider((hid: _hid, start: start, end: end))
                .future,
          )
          .timeout(const Duration(seconds: 2));

      final added = MoneyTransaction(
        id: existing?.id ?? '_new',
        type: input.type,
        amount: input.amount,
        walletId: input.walletId,
        date: input.date,
        createdByUid: '',
        createdByName: '',
        categoryId: input.categoryId,
      );
      // When editing, the old version is replaced by the new one.
      final after = [...before.where((t) => t.id != existing?.id), added];

      final byId = {for (final c in categories) c.id: c};
      return [
        for (final s in crossedAlerts(budgets, categories, before, after))
          describeStatus(s, _currency, byId),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save(List<Wallet> wallets) async {
    if (!_formKey.currentState!.validate()) return;

    final walletId = _walletId ?? (wallets.isNotEmpty ? wallets.first.id : null);
    if (walletId == null) {
      _toast('Add a wallet first (Wallets tab).');
      return;
    }
    if (_type == TxType.transfer &&
        (_toWalletId == null || _toWalletId == walletId)) {
      _toast('Pick two different wallets for a transfer.');
      return;
    }

    final input = TxInput(
      type: _type,
      amount: _currency.parse(_amount.text)!,
      walletId: walletId,
      toWalletId: _type == TxType.transfer ? _toWalletId : null,
      categoryId: _type == TxType.transfer ? null : _categoryId,
      note: _note.text,
      date: _date,
    );

    setState(() => _busy = true);
    final ledger = ref.read(ledgerServiceProvider);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final existing = widget.existing;
      // Worked out before saving, while the month still shows the old state.
      final warnings = await _budgetWarnings(input, existing);
      if (existing == null) {
        await ledger.addTransaction(_hid, input);
      } else {
        await ledger.updateTransaction(_hid, existing, input);
      }
      navigator.pop();
      if (warnings.isNotEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(warnings.join('\n')),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      _toast(friendlyError(e));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this transaction?'),
        content: const Text('The wallet balance will be adjusted back.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final navigator = Navigator.of(context);
    try {
      await ref.read(ledgerServiceProvider).deleteTransaction(_hid, existing);
      navigator.pop();
    } catch (e) {
      _toast(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final allWallets =
        ref.watch(walletsProvider(_hid)).dataOrNull ?? const <Wallet>[];
    final categories =
        ref.watch(categoriesProvider(_hid)).dataOrNull ?? const <Category>[];
    // Keeps the budgets loaded so saving an expense can warn about them.
    ref.watch(budgetsProvider(_hid));

    // Archived wallets are hidden unless this transaction already uses them.
    final wallets = allWallets
        .where((w) =>
            !w.archived || w.id == existing?.walletId || w.id == existing?.toWalletId)
        .toList();

    final walletOptions = [
      for (final w in wallets) PickOption(value: w.id, label: w.name),
    ];
    final effectiveWalletId =
        _walletId ?? (wallets.isNotEmpty ? wallets.first.id : null);

    final categoryOptions = _categoryOptions(categories);
    final categoryValue = categoryOptions.any((o) => o.value == _categoryId)
        ? _categoryId
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'Add transaction' : 'Edit transaction'),
        actions: [
          if (existing != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<TxType>(
              segments: const [
                ButtonSegment(value: TxType.expense, label: Text('Expense')),
                ButtonSegment(value: TxType.income, label: Text('Income')),
                ButtonSegment(value: TxType.transfer, label: Text('Transfer')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _categoryId = null;
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              autofocus: existing == null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              style: Theme.of(context).textTheme.headlineSmall,
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '${_currency.code} ',
                border: const OutlineInputBorder(),
              ),
              validator: (v) {
                final minor = _currency.parse(v ?? '');
                if (minor == null || minor <= 0) return 'Enter an amount';
                return null;
              },
            ),
            const SizedBox(height: 16),
            PickerField<String>(
              label: _type == TxType.transfer ? 'From wallet' : 'Wallet',
              options: walletOptions,
              value: effectiveWalletId,
              hint: 'Add a wallet first',
              onChanged: (v) => setState(() => _walletId = v),
            ),
            const SizedBox(height: 16),
            if (_type == TxType.transfer)
              PickerField<String>(
                label: 'To wallet',
                options: [
                  for (final o in walletOptions)
                    if (o.value != effectiveWalletId) o,
                ],
                value: _toWalletId,
                hint: 'Select wallet',
                onChanged: (v) => setState(() => _toWalletId = v),
              )
            else
              PickerField<String>(
                label: 'Category',
                options: categoryOptions,
                value: categoryValue,
                hint: 'Uncategorized',
                allowClear: true,
                onChanged: (v) => setState(() => _categoryId = v),
              ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(DateFormat.yMMMEd().format(_date)),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : () => _save(wallets),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(existing == null ? 'Save' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
  }
}
