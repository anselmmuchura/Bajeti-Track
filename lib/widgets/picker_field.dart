import 'package:flutter/material.dart';

class PickOption<T> {
  const PickOption({
    required this.value,
    required this.label,
    this.indent = false,
  });

  final T value;
  final String label;

  /// Shown indented (used for subcategories).
  final bool indent;
}

class _Picked<T> {
  const _Picked(this.value);
  final T? value;
}

/// A form field that looks like a text field and opens a bottom sheet list
/// when tapped. Used instead of dropdown widgets so it works the same on
/// every Flutter version and handles long lists with sub-items nicely.
class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hint,
    this.allowClear = false,
    this.enabled = true,
  });

  final String label;
  final List<PickOption<T>> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final String? hint;
  final bool allowClear;
  final bool enabled;

  String? get _selectedLabel {
    for (final o in options) {
      if (o.value == value) return o.label;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<_Picked<T>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              if (allowClear)
                ListTile(
                  title: const Text('None'),
                  onTap: () => Navigator.pop(ctx, _Picked<T>(null)),
                ),
              for (final o in options)
                ListTile(
                  contentPadding: EdgeInsets.only(
                    left: o.indent ? 40 : 16,
                    right: 16,
                  ),
                  title: Text(o.label),
                  selected: o.value == value,
                  trailing: o.value == value ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(ctx, _Picked<T>(o.value)),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedLabel;
    return InkWell(
      onTap: enabled ? () => _open(context) : null,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.arrow_drop_down),
          enabled: enabled,
        ),
        child: Text(
          selected ?? hint ?? 'Select',
          style: selected == null
              ? TextStyle(color: Theme.of(context).hintColor)
              : null,
        ),
      ),
    );
  }
}
