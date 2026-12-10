import 'package:flutter/material.dart';

import '../models/period.dart';

/// Day / Week / Month / Year / Custom chips plus previous / next arrows.
/// Tapping the label jumps to another date.
class PeriodBar extends StatelessWidget {
  const PeriodBar({super.key, required this.period, required this.onChanged});

  final Period period;
  final ValueChanged<Period> onChanged;

  Future<void> _pickCustom(BuildContext context) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: period.mode == PeriodMode.custom
          ? DateTimeRange(start: period.start, end: period.lastDay)
          : null,
    );
    if (range != null) onChanged(Period.custom(range.start, range.end));
  }

  Future<void> _jump(BuildContext context) async {
    if (period.mode == PeriodMode.custom) {
      await _pickCustom(context);
      return;
    }
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: period.start,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) onChanged(Period.containing(period.mode, picked));
  }

  void _selectMode(BuildContext context, PeriodMode mode) {
    if (mode == period.mode) return;
    if (mode == PeriodMode.custom) {
      _pickCustom(context);
      return;
    }
    // Stay near what the person is looking at: today if it is inside the
    // current period, otherwise the start of the current period.
    final today = DateTime.now();
    final anchor = period.contains(today) ? today : period.start;
    onChanged(Period.containing(mode, anchor));
  }

  @override
  Widget build(BuildContext context) {
    final isCustom = period.mode == PeriodMode.custom;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final m in PeriodMode.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(m.label),
                    selected: period.mode == m,
                    onSelected: (_) => _selectMode(context, m),
                  ),
                ),
            ],
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous',
              icon: const Icon(Icons.chevron_left),
              onPressed: isCustom ? null : () => onChanged(period.shifted(-1)),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => _jump(context),
                child: Text(
                  period.label,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next',
              icon: const Icon(Icons.chevron_right),
              onPressed: isCustom ? null : () => onChanged(period.shifted(1)),
            ),
          ],
        ),
      ],
    );
  }
}
