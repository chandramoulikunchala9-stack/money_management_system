import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/bank_sms_parser.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

void main() {
  final parser = BankSmsParser();
  final receivedAt = DateTime(2026, 12, 1, 10);

  ParsedSmsTransaction parse(String sender, String body) => parser.parse(
    RawSms(
      id: body.hashCode.toString(),
      sender: sender,
      body: body,
      receivedAt: receivedAt,
    ),
  );

  test('parses HDFC debit amount, account, merchant, and reference', () {
    final result = parse(
      'VK-HDFCBK',
      'Rs.1,250.50 debited from a/c XX1234 to SWIGGY on 01-12-26. '
          'Ref 123456789. Avl bal Rs.20,000.',
    );

    expect(result.disposition, SmsParseDisposition.parsed);
    expect(result.amountPaise, 125050);
    expect(result.direction, TransactionDirection.expense);
    expect(result.bank, 'HDFC Bank');
    expect(result.accountHint, '1234');
    expect(result.merchant, 'SWIGGY');
    expect(result.reference, '123456789');
  });

  test('parses SBI salary credit', () {
    final result = parse(
      'SBIINB',
      'INR 50,000.00 credited to account ending 6789 from ACME SALARY '
          'on 01-12-26. Ref No ABC123456.',
    );

    expect(result.amountPaise, 5000000);
    expect(result.direction, TransactionDirection.income);
    expect(result.bank, 'State Bank of India');
    expect(result.merchant, 'ACME SALARY');
  });

  test('marks card transaction pending and payment failed', () {
    final pending = parse(
      'ICICIB',
      'Transaction of INR 999.00 on card XX4567 at AMAZON is pending. '
          'Ref ABCD123456.',
    );
    final failed = parse(
      'AXISBK',
      'Payment of INR 240.00 to UBER from card XX4321 failed. '
          'Ref AXIS123456.',
    );

    expect(pending.status, 'pending');
    expect(pending.direction, TransactionDirection.expense);
    expect(failed.status, 'failed');
    expect(failed.direction, TransactionDirection.expense);
  });

  test('recognizes refund and ignores OTP', () {
    final refund = parse(
      'KOTAKB',
      'Refund of INR 499.00 credited to A/C XX9001 from FLIPKART. '
          'Ref KTK123456.',
    );
    final otp = parse(
      'HDFCBK',
      'OTP 482901 for transaction of Rs. 1,000. Do not share this OTP.',
    );

    expect(refund.direction, TransactionDirection.refund);
    expect(otp.disposition, SmsParseDisposition.ignored);
    expect(otp.ignoreReason, 'otp');
  });
}
