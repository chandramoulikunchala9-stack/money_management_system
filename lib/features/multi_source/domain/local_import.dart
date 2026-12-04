import 'dart:convert';
import 'package:csv/csv.dart';
import 'payment_evidence.dart';
import 'statement_row.dart';

class LocalImport {
  static List<PaymentEvidence> statement(List<int> bytes, String source, String account) {
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
      throw const FormatException('Choose a CSV under 8 MB.');
    }
    final rows = Csv(autoDetect: false).decode(utf8.decode(bytes).replaceFirst(RegExp(r'^\uFEFF'), ''));
    if (rows.isEmpty) throw const FormatException('Empty statement.');
    final headers = rows.first.map((v) => v.toString().trim().toLowerCase()).toList();
    for (final name in ['date', 'debit', 'credit']) {
      if (!headers.contains(name)) throw FormatException('Missing column: $name');
    }
    final result = <PaymentEvidence>[];
    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      String field(String name) {
        final index = headers.indexOf(name);
        return index < 0 || index >= row.length ? '' : row[index].toString().trim();
      }
      if (row.every((v) => v.toString().trim().isEmpty)) continue;
      final raw = field('date');
      final date = DateTime.tryParse(raw);
      if (date == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw) ||
          date.toIso8601String().substring(0, 10) != raw) {
        throw FormatException('Use YYYY-MM-DD in row ${i + 1}.');
      }
      final item = StatementRow.normalize(source: source, accountId: account,
        date: date, debit: field('debit'), credit: field('credit'),
        reference: field('reference').isEmpty ? null : field('reference'));
      if (item == null) throw FormatException('Invalid amount in row ${i + 1}.');
      result.add(item);
      if (result.length > 5000) throw const FormatException('Maximum 5000 rows.');
    }
    return result;
  }

  /// User supplies a single alert and its actual transaction date.
  /// The alert is untrusted and must be reviewed before posting.
  static PaymentEvidence? email(String text, DateTime date) {
    final parsed = PaymentNotificationParser().parse(
      packageName: 'com.phonepe.app', text: text, observedAt: date);
    if (parsed == null) return null;
    return PaymentEvidence(source: 'email_alert', amountPaise: parsed.amountPaise,
      direction: parsed.direction, observedAt: date, reference: parsed.reference);
  }
}
