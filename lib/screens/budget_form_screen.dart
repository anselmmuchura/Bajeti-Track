import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/budget_math.dart';
import '../core/error_text.dart';
import '../core/money.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/tx_type.dart';
import '../providers.dart';
import '../widgets/picker_field.dart';

/// Create a monthly budget, or (with [existing]) change its limit / alert
/// level or delete it. Which category a budget belongs to cannot be changed.
class BudgetFormScreen extends ConsumerStatefulWidget {
  const BudgetFormScreen({super.key, required this.household, this.existing});

  final Household household;
  final Budget? existing;

  @override
  ConsumerState<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends ConsumerState<BudgetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limit;
  String? _budgetId;
  late double _alert;
  bool _busy = false;

  String get _hid => widget.household.id;
  Currency get _currency => Currency.byCode(widget.household.currency);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _budgetId = e?.id;
    _limit = TextEditingController(text: e == null ? '' : _currency.toInput(e.limit));
    final pct = e?.alertPercent ?? 80;
    _alert = (pct < 50 ? 50 : (pct > 100 ? 100 : pct)).toDouble();
  }

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final id = _budgetId;
    if (id == null) {
      _toast('Choose what this budget is for.');
      return;
    }
    setState(() => _busy = true);
    final service = ref.read(planningServiceProvider);
    final navigator = Navigator.of(context);
    try {
      await service.saveBudget(
        _hid,
        budgetId: id,
        limit: _currency.parse(_limit.text)!,
        alertPercent: _alert.round(),
      );
      navigator.pop();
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
        title: const Text('Delete this budget?'),
        content: const Text('Your transactions are not affected.'),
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
      await ref.read(planningServiceProvider).deleteBudget(_hid, existing.id);
      navigator.pop();
    } catch (e) {
      _toast(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final categories =
        ref.watch(categoriesProvider(_hid)).dataOrNull ?? const <Category>[];
    final budgets = ref.watch(budgetsProvider(_hid)).dataOrNull ?? const <Budget>[];
    final byId = {for (final c in categories) c.id: c};
    final taken = {for (final b in budgets) b.id};

    // Everything that does not have a budget yet: all spending, then the
    // expense categories with their subcategories.
    final options = <PickOption<String>>[];
    if (!taken.contains(Budget.overallId)) {
      options.add(const PickOption(value: Budget.overallId, label: 'All spending'));
    }
    final expense = categories.where((c) => c.type == TxType.expense).toList();
    for (final parent in expense.where((c) => c.parentId == null)) {
      if (!taken.contains(parent.id)) {
        options.add(PickOption(value: parent.id, label: parent.name));
      }
      for (final child in expense.where((c) => c.parentId == parent.id)) {
        if (!taken.contains(child.id)) {
          options.add(
            PickOption(value: child.id, label: child.name, indent: true),
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'New budget' : 'Edit budget'),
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
            if (existing != null)
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Budget for',
                  border: OutlineInputBorder(),
                ),
                child: Text(budgetName(existing, byId)),
              )
            else
              PickerField<String>(
                label: 'Budget for',
                hint: options.isEmpty ? 'Everything already has a budget' : 'Select',
                options: options,
                value: _budgetId,
                enabled: options.isNotEmpty,
                onChanged: (v) => setState(() => _budgetId = v),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _limit,
              autofocus: existing == null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Monthly limit',
                prefixText: '${_currency.code} ',
                border: const OutlineInputBorder(),
              ),
              validator: (v) {
                final minor = _currency.parse(v ?? '');
                if (minor == null || minor <= 0) return 'Enter an amount';
                return null;
              },
            ),
            const SizedBox(height: 20),
            Text('Warn me at ${_alert.round()}% of the limit'),
            Slider(
              min: 50,
              max: 100,
              divisions: 10,
              value: _alert,
              label: '${_alert.round()}%',
              onChanged: (v) => setState(() => _alert = v),
            ),
            Text(
              'The budget restarts every month. A category budget also counts '
              'its subcategories. You are warned when you save an expense that '
              'crosses the warning level or the limit.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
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
