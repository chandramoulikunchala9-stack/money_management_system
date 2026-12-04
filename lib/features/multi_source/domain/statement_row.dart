import 'payment_evidence.dart';

/// Normalizes mapped statement columns. Callers must explicitly select an
/// account and map the bank's date/debit/credit columns before importing.
class StatementRow {
  static int? parsePaise(String input) {
    final value = input.trim();
    if (!RegExp(r'^(?:\d+|\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})*,\d{3})(?:\.\d{1,2})?$').hasMatch(value)) {
      return null;
    }
    final parts = value.replaceAll(',', '').split('.');
    final whole = int.tryParse(parts.first);
    if (whole == null || whole > 999999999999) return null;
    return whole * 100 + (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  }

  static PaymentEvidence? normalize({
    required String source,
    required String accountId,
    required DateTime date,
    required String debit,
    required String credit,
    String? reference,
  }) {
    if (!{'bank_statement', 'upi_statement'}.contains(source) ||
        accountId.trim().isEmpty) return null;
    final out = debit.trim().isEmpty ? 0 : parsePaise(debit);
    final incoming = credit.trim().isEmpty ? 0 : parsePaise(credit);
    if (out == null || incoming == null || (out > 0) == (incoming > 0)) {
      return null;
    }
    return PaymentEvidence(source: source, accountId: accountId,
      amountPaise: out > 0 ? out : incoming,
      direction: out > 0 ? PaymentDirection.debit : PaymentDirection.credit,
      observedAt: date, reference: reference);
  }
}
