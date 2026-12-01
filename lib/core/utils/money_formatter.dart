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
    final normalized = input
        .trim()
        .replaceFirst('₹', '')
        .trim()
        .replaceAll(',', '');
    final match = RegExp(r'^(-?)(\d{1,12})(?:\.(\d{0,2}))?$')
        .firstMatch(normalized);
    if (match == null) return null;
    final paise =
        int.parse(match[2]!) * 100 +
        int.parse((match[3] ?? '').padRight(2, '0'));
    return match[1] == '-' ? -paise : paise;
  }
}
