import 'package:intl/intl.dart';

abstract final class MoneyFormatter {
  static final _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static String format(int paise, {bool showSign = false}) {
    final value = paise / 100;
    final formatted = _inr.format(value.abs());
    if (paise < 0) return '-$formatted';
    if (showSign && paise > 0) return '+$formatted';
    return formatted;
  }

  static int? parseToPaise(String input) {
    final normalized = input.replaceAll(RegExp(r'[^0-9.]'), '');
    final value = double.tryParse(normalized);
    if (value == null) return null;
    return (value * 100).round();
  }
}
