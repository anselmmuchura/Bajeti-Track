import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/error_text.dart';
import '../core/money.dart';
import '../models/category.dart';
import '../models/household.dart';
import '../models/period.dart';
import '../models/wallet.dart';
import '../providers.dart';
import '../services/export_service.dart';

enum _RangeKind {
  thisMonth('This month'),
  lastMonth('Last month'),
  thisYear('This year'),
  all('All time'),
  custom('Custom');

  const _RangeKind(this.label);

  final String label;
}

/// More → Export data: pick a period and a format, then share the file.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.household});

  final Household household;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  _RangeKind _kind = _RangeKind.thisMonth;
  DateTimeRange? _custom;
  ExportFormat _format = ExportFormat.xlsx;
  bool _busy = false;

  Currency get _currency => Currency.byCode(widget.household.currency);

  Future<void> _selectKind(_RangeKind kind) async {
    if (kind != _RangeKind.custom) {
      setState(() => _kind = kind);
      return;
    }
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _custom,
    );
    if (picked != null) {
      setState(() {
        _custom = picked;
        _kind = _RangeKind.custom;
      });
    }
  }

  /// Start (included) and end (excluded); null means no limit.
  (DateTime?, DateTime?) _bounds() {
    final now = DateTime.now();
    switch (_kind) {
      case _RangeKind.thisMonth:
        final p = Period.containing(PeriodMode.month, now);
        return (p.start, p.end);
      case _RangeKind.lastMonth:
        final p = Period.containing(
          PeriodMode.month,
          DateTime(now.year, now.month - 1, 1),
        );
        return (p.start, p.end);
      case _RangeKind.thisYear:
        final p = Period.containing(PeriodMode.year, now);
        return (p.start, p.end);
      case _RangeKind.all:
        return (null, null);
      case _RangeKind.custom:
        final c = _custom;
        if (c == null) return (null, null);
        final p = Period.custom(c.start, c.end);
        return (p.start, p.end);
    }
  }

  String get _rangeText {
    final f = DateFormat.yMMMd();
    switch (_kind) {
      case _RangeKind.custom:
        final c = _custom;
        return c == null ? 'Pick a date range' : '${f.format(c.start)} – ${f.format(c.end)}';
      case _RangeKind.all:
        return 'Every transaction in this account';
      default:
        final (start, end) = _bounds();
        return '${f.format(start!)} – ${f.format(end!.subtract(const Duration(days: 1)))}';
    }
  }

  Future<void> _export(BuildContext buttonContext) async {
    if (_kind == _RangeKind.custom && _custom == null) {
      await _selectKind(_RangeKind.custom);
      if (_custom == null) return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = (box != null && box.hasSize)
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    final hid = widget.household.id;
    final categories =
        ref.read(categoriesProvider(hid)).dataOrNull ?? const <Category>[];
    final wallets =
        ref.read(walletsProvider(hid)).dataOrNull ?? const <Wallet>[];
    final (start, end) = _bounds();
    final service = ref.read(exportServiceProvider);

    setState(() => _busy = true);
    try {
      final result = await service.export(
        hid: hid,
        format: _format,
        currency: _currency,
        categories: categories,
        wallets: wallets,
        start: start,
        end: end,
      );
      if (result == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No transactions in that period.')),
        );
        return;
      }
      await service.share(result.file, _format, origin: origin);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Exported ${result.count} '
            '${result.count == 1 ? 'transaction' : 'transactions'}.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Export data')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Period', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final k in _RangeKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  selected: _kind == k,
                  onSelected: _busy ? null : (_) => _selectKind(k),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(_rangeText, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          Text('Format', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ExportFormat>(
            segments: [
              for (final f in ExportFormat.values)
                ButtonSegment(value: f, label: Text(f.label)),
            ],
            selected: {_format},
            onSelectionChanged:
                _busy ? null : (s) => setState(() => _format = s.first),
          ),
          const SizedBox(height: 8),
          Text(
            _format == ExportFormat.xlsx
                ? 'An Excel workbook with a Transactions sheet and a Wallets '
                    'sheet (current balances).'
                : 'One CSV file with the transactions. Opens in Excel, '
                    'Google Sheets and Numbers.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          Builder(
            builder: (buttonContext) => FilledButton.icon(
              icon: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share),
              label: Text(_busy ? 'Preparing…' : 'Export and share'),
              onPressed: _busy ? null : () => _export(buttonContext),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Each row has the date, type, category and subcategory, wallet, '
            'amount (and a signed amount: income plus, expense minus), note '
            'and who added it. Transfers between your own wallets are listed '
            'but have no signed amount.\n\n'
            'The file is created on this phone and handed to the share sheet; '
            'you choose where it goes (Files, Drive, email, ...). Exporting '
            'reads each transaction once from your account. Anyone who gets '
            'the file can read your finances, so share it with care.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
