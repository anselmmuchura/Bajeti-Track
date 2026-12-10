import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/passcode_store.dart';

/// Four dots and a number pad. Calls [onCompleted] with the digits once the
/// last one is entered and then clears the dots again, so a wrong entry can
/// simply be retried. Deliberately not a text field: no keyboard, no
/// clipboard, nothing for an Overlay.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.onCompleted, this.bottomLeft});

  final Future<void> Function(String pin) onCompleted;

  /// Shown left of the 0 key, for example a fingerprint button.
  final Widget? bottomLeft;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  bool _busy = false;

  Future<void> _digit(String d) async {
    if (_busy || _pin.length >= PasscodeStore.pinLength) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += d);
    if (_pin.length < PasscodeStore.pinLength) return;

    _busy = true;
    final pin = _pin;
    try {
      await widget.onCompleted(pin);
    } finally {
      if (mounted) {
        setState(() {
          _pin = '';
          _busy = false;
        });
      }
    }
  }

  void _backspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: SizedBox(width: 76, height: 76, child: child),
        );

    Widget key(String label) => cell(
          TextButton(
            style: TextButton.styleFrom(shape: const CircleBorder()),
            onPressed: () => _digit(label),
            child: Text(label, style: theme.textTheme.headlineMedium),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: '${_pin.length} of ${PasscodeStore.pinLength} digits entered',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < PasscodeStore.pinLength; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.primary, width: 2),
                    color: i < _pin.length ? scheme.primary : Colors.transparent,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (final d in row) key(d)],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              cell(widget.bottomLeft ?? const SizedBox.shrink()),
              key('0'),
              cell(
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.backspace_outlined),
                  onPressed: _backspace,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
