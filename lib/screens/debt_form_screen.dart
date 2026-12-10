import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/debt.dart';
import '../models/household.dart';
import '../providers.dart';

/// Record a debt, or (with [existing]) change who, how much, the due date or
/// the note. Repayments are recorded from the debt's detail screen.
class DebtFormScreen extends ConsumerStatefulWidget {
  const DebtFormScreen({
    super.key,
    required this.household,
    this.existing,
    this.initialDirection = DebtDirection.owe,
  });

  final Household household;
  final Debt? existing;
  final DebtDirection initialDirection;

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _person;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DebtDirection _direction;
  DateTime? _due;
  bool _busy = false;

  Currency get _currency => Currency.byCode(widget.household.currency);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _direction = e?.direction ?? widget.initialDirection;
    _person = TextEditingController(text: e?.person ?? '');
    _amount = TextEditingController(text: e == null ? '' : _currency.toInput(e.amount));
    _note = TextEditingController(text: e?.note ?? '');
    _due = e?.dueDate;
  }

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? DateTime(now.year, now.month, now.day + 7),
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 30, 12, 31),
    );
    if (picked != null) setState(() => _due = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final service = ref.read(planningServiceProvider);
    final navigator = Navigator.of(context);
    try {
      await service.saveDebt(
        widget.household.id,
        existing: widget.existing,
        direction: _direction,
        person: _person.text,
        amount: _currency.parse(_amount.text)!,
        dueDate: _due,
        note: _note.text,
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
        title: Text('Delete debt with ${existing.person}?'),
        content: const Text('The debt and its repayment history will be removed.'),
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
      await ref
          .read(planningServiceProvider)
          .deleteDebt(widget.household.id, existing);
      // Back to the debts list (past the detail screen).
      navigator.pop();
      navigator.pop();
    } catch (e) {
      _toast(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final owe = _direction == DebtDirection.owe;

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'New debt' : 'Edit debt'),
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
            SegmentedButton<DebtDirection>(
              segments: [
                for (final d in DebtDirection.values)
                  ButtonSegment(value: d, label: Text(d.label)),
              ],
              selected: {_direction},
              onSelectionChanged: (s) => setState(() => _direction = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _person,
              autofocus: existing == null,
              textCapitalization: TextCapitalization.words,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: owe ? 'Who do you owe?' : 'Who owes you?',
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '${_currency.code} ',
                border: const OutlineInputBorder(),
                helperText: existing != null && existing.paid > 0
                    ? 'Already repaid: ${_currency.format(existing.paid)}'
                    : null,
              ),
              validator: (v) {
                final minor = _currency.parse(v ?? '');
                if (minor == null || minor <= 0) return 'Enter an amount';
                if (existing != null && minor < existing.paid) {
                  return 'Cannot be less than what is already repaid';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDue,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Due date (optional)',
                  border: const OutlineInputBorder(),
                  suffixIcon: _due == null
                      ? const Icon(Icons.calendar_today_outlined)
                      : IconButton(
                          tooltip: 'Clear date',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _due = null),
                        ),
                ),
                child: Text(
                  _due == null ? 'No due date' : DateFormat.yMMMEd().format(_due!),
                ),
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
