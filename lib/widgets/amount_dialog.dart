import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/money.dart';

/// What [showAmountDialog] returns: a positive amount in minor units and an
/// optional note.
typedef AmountEntry = ({int amount, String note});

/// Small dialog asking for an amount and an optional note (used for goal
/// deposits/withdrawals and debt repayments). Returns null when cancelled.
Future<AmountEntry?> showAmountDialog(
  BuildContext context, {
  required String title,
  required Currency currency,
  String confirmLabel = 'Save',
  int? maxAmount,
  String? helper,
}) {
  return showDialog<AmountEntry>(
    context: context,
    builder: (_) => _AmountDialog(
      title: title,
      currency: currency,
      confirmLabel: confirmLabel,
      maxAmount: maxAmount,
      helper: helper,
    ),
  );
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({
    required this.title,
    required this.currency,
    required this.confirmLabel,
    this.maxAmount,
    this.helper,
  });

  final String title;
  final Currency currency;
  final String confirmLabel;
  final int? maxAmount;
  final String? helper;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final minor = widget.currency.parse(_amount.text);
    if (minor == null || minor <= 0) {
      setState(() => _error = 'Enter an amount');
      return;
    }
    final max = widget.maxAmount;
    if (max != null && minor > max) {
      setState(
        () => _error = 'The most you can enter is ${widget.currency.format(max)}',
      );
      return;
    }
    Navigator.pop(context, (amount: minor, note: _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '${widget.currency.code} ',
                helperText: widget.helper,
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
