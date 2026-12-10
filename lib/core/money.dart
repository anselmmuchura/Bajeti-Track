import 'package:intl/intl.dart';

/// A currency the household tracks money in. Amounts are stored everywhere as
/// integers in the smallest unit (cents), never as doubles, so sums are exact.
class Currency {
  const Currency(this.code, this.name, {this.decimals = 2});

  final String code;
  final String name;

  /// Digits after the decimal point (0 for currencies without minor units).
  final int decimals;

  static const usd = Currency('USD', 'US dollar');
  static const eur = Currency('EUR', 'Euro');
  static const gbp = Currency('GBP', 'British pound');
  static const kes = Currency('KES', 'Kenyan shilling');
  static const ugx = Currency('UGX', 'Ugandan shilling', decimals: 0);
  static const tzs = Currency('TZS', 'Tanzanian shilling');
  static const ngn = Currency('NGN', 'Nigerian naira');
  static const zar = Currency('ZAR', 'South African rand');
  static const inr = Currency('INR', 'Indian rupee');

  static const List<Currency> all = [
    usd,
    eur,
    gbp,
    kes,
    ugx,
    tzs,
    ngn,
    zar,
    inr,
  ];

  static Currency byCode(String? code) {
    for (final c in all) {
      if (c.code == code) return c;
    }
    return usd;
  }

  int get _factor {
    var f = 1;
    for (var i = 0; i < decimals; i++) {
      f *= 10;
    }
    return f;
  }

  /// "KES 12,345.50" (integer maths only, so no rounding surprises).
  String format(int minor, {bool showPlus = false}) {
    final negative = minor < 0;
    final abs = minor.abs();
    final whole = NumberFormat.decimalPattern('en_US').format(abs ~/ _factor);
    final frac = decimals == 0
        ? ''
        : '.${(abs % _factor).toString().padLeft(decimals, '0')}';
    final sign = negative ? '-' : (showPlus && minor > 0 ? '+' : '');
    return '$sign$code $whole$frac';
  }

  /// Plain text for an input box: 1250 -> "12.50".
  String toInput(int minor) {
    final abs = minor.abs();
    if (decimals == 0) return '$abs';
    final frac = (abs % _factor).toString().padLeft(decimals, '0');
    return '${abs ~/ _factor}.$frac';
  }

  /// "12.5" -> 1250. Returns null if the text is not a valid amount.
  int? parse(String input) {
    final cleaned = input.trim().replaceAll(',', '');
    final m = RegExp(r'^(\d+)(?:\.(\d*))?$').firstMatch(cleaned);
    if (m == null) return null;
    final whole = int.tryParse(m.group(1)!);
    if (whole == null) return null;
    final fracText = m.group(2) ?? '';
    if (fracText.length > decimals) return null;
    final padded = fracText.padRight(decimals, '0');
    final frac = decimals == 0 ? 0 : int.parse(padded);
    return whole * _factor + frac;
  }
}
