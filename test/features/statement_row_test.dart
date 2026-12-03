import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/features/multi_source/domain/statement_row.dart';
import 'package:money_matters/features/multi_source/domain/payment_evidence.dart';

void main() {
  test('exact INR amounts', () {
    expect(StatementRow.parsePaise('1,23,456.78'), 12345678);
    expect(StatementRow.parsePaise('0.01'), 1);
    for (final invalid in ['1,2', '-5', '1.234', 'NaN', '1e3']) {
      expect(StatementRow.parsePaise(invalid), isNull);
    }
  });
  test('requires exactly one positive direction and selected account', () {
    PaymentEvidence? row(String debit, String credit, {String account = 'a'}) =>
        StatementRow.normalize(source: 'bank_statement', accountId: account,
          date: DateTime.utc(2026, 12, 3), debit: debit, credit: credit);
    expect(row('50', '')?.direction, PaymentDirection.debit);
    expect(row('', '50')?.direction, PaymentDirection.credit);
    expect(row('50', '50'), isNull);
    expect(row('', ''), isNull);
    expect(row('50', '', account: ''), isNull);
  });
}
