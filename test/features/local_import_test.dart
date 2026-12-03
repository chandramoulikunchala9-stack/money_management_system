import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/features/multi_source/domain/local_import.dart';
import 'package:money_matters/features/multi_source/domain/payment_evidence.dart';

void main() {
  test('bank and UPI CSV rows retain account and source', () {
    for (final source in ['bank_statement', 'upi_statement']) {
      final rows = LocalImport.statement(utf8.encode(
        'date,debit,credit,reference\n2026-12-03,50.25,,123456789012\n2026-12-03,,100,'
      ), source, 'account-a');
      expect(rows.length, 2);
      expect(rows.first.amountPaise, 5025);
      expect(rows.first.accountId, 'account-a');
      expect(rows.first.source, source);
      expect(rows.last.direction, PaymentDirection.credit);
    }
  });
  test('rejects invalid date and ambiguous amounts', () {
    for (final row in ['2026-02-30,50,', '2026-12-03,50,50']) {
      expect(() => LocalImport.statement(utf8.encode('date,debit,credit\n$row'),
        'bank_statement', 'a'), throwsFormatException);
    }
  });
  test('email is a candidate, not an authenticated transaction', () {
    final date = DateTime(2026, 12, 3);
    expect(LocalImport.email('Your account was debited INR 50', date)?.source, 'email_alert');
    expect(LocalImport.email('Payment request received INR 50', date), isNull);
  });
}
