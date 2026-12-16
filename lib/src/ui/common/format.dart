import 'package:intl/intl.dart';

import '../../domain/catalog.dart';

/// Number, money and date formats used across the app (US conventions).
class Fmt {
  Fmt._();

  static final _money = NumberFormat.simpleCurrency(locale: 'en_US');
  static final _money0 = NumberFormat.simpleCurrency(locale: 'en_US', decimalDigits: 0);
  static final _compact = NumberFormat.compactSimpleCurrency(locale: 'en_US');
  static final _n0 = NumberFormat('#,##0', 'en_US');
  static final _n1 = NumberFormat('#,##0.0', 'en_US');
  static final _n2 = NumberFormat('#,##0.##', 'en_US');
  static final _date = DateFormat.yMMMd('en_US');
  static final _dateShort = DateFormat.MMMd('en_US');
  static final _dateNumeric = DateFormat.yMd('en_US');
  static final _dateTime = DateFormat("MMM d, y 'at' h:mm a", 'en_US');

  static String money(num? v) => v == null ? '—' : _money.format(v);
  static String money0(num? v) => v == null ? '—' : _money0.format(v);

  /// "$38K" for tight spaces; whole dollars under $10,000.
  static String moneyCompact(num v) => v.abs() < 10000 ? _money0.format(v) : _compact.format(v);

  static String moneyRange(num low, num high) {
    if (low == 0 && high == 0) return '—';
    if ((high - low).abs() < 1) return money0(low);
    return '${moneyCompact(low)} – ${moneyCompact(high)}';
  }

  static String number(num? v, {int digits = 2}) {
    if (v == null) return '—';
    switch (digits) {
      case 0:
        return _n0.format(v);
      case 1:
        return _n1.format(v);
      default:
        return _n2.format(v);
    }
  }

  static String acres(num v) => '${_n1.format(v)} ac';

  /// "1,180 tons", "42.6 MBF Doyle", "18 cords".
  static String volume(num v, VolumeUnit unit) {
    final n = unit.isBoardFeet ? _n1.format(v) : (v >= 100 ? _n0.format(v) : _n1.format(v));
    return '$n ${unit.label}';
  }

  /// Price per unit: "$27.50/ton".
  static String rate(num v, VolumeUnit unit) => '${_money.format(v)}/${unit.short}';

  static String date(DateTime? d) => d == null ? '—' : _date.format(d);
  static String dateShort(DateTime d) => _dateShort.format(d);
  static String dateNumeric(DateTime d) => _dateNumeric.format(d);
  static String dateTime(DateTime d) => _dateTime.format(d);

  static String percent(double fraction) => '${(fraction * 100).round()}%';

  static String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

  /// Parses user input like "1,250.50" or "$9.50"; null when blank.
  static double? parse(String text) {
    final t = text.replaceAll(RegExp(r'[,\$\s]'), '');
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  /// A number for an input field, without trailing zeros.
  static String input(num? v) {
    if (v == null) return '';
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
}
