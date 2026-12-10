import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/goal.dart';
import '../models/household.dart';
import '../providers.dart';

/// Create a savings goal, or (with [existing]) change its name, target or
/// date. The saved amount only changes through deposits and withdrawals.
class GoalFormScreen extends ConsumerStatefulWidget {
  const GoalFormScreen({super.key, required this.household, this.existing});

  final Household household;
  final Goal? existing;

  @override
  ConsumerState<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends ConsumerState<GoalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _target;
  DateTime? _date;
  bool _busy = false;

  Currency get _currency => Currency.byCode(widget.household.currency);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _target = TextEditingController(text: e == null ? '' : _currency.toInput(e.target));
    _date = e?.targetDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(now.year, now.month + 1, now.day),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 30, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final service = ref.read(planningServiceProvider);
    final navigator = Navigator.of(context);
    try {
      await service.saveGoal(
        widget.household.id,
        existing: widget.existing,
        name: _name.text,
        target: _currency.parse(_target.text)!,
        targetDate: _date,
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
        title: Text('Delete "${existing.name}"?'),
        content: const Text('The goal and its history will be removed.'),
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
          .deleteGoal(widget.household.id, existing);
      // Back to the goals list (past the detail screen).
      navigator.pop();
      navigator.pop();
    } catch (e) {
      _toast(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'New goal' : 'Edit goal'),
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
            TextFormField(
              controller: _name,
              autofocus: existing == null,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Goal',
                hintText: 'e.g. Family holiday',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Target amount',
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
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Target date (optional)',
                  border: const OutlineInputBorder(),
                  suffixIcon: _date == null
                      ? const Icon(Icons.calendar_today_outlined)
                      : IconButton(
                          tooltip: 'Clear date',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _date = null),
                        ),
                ),
                child: Text(
                  _date == null ? 'No date' : DateFormat.yMMMEd().format(_date!),
                ),
              ),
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
