import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/features/multi_source/domain/payment_evidence.dart';

void main() {
  final now = DateTime.utc(2026, 12, 3);
  final parser = PaymentNotificationParser();
  PaymentEvidence? parse(String text, {String package = 'com.phonepe.app'}) =>
      parser.parse(packageName: package, text: text, observedAt: now);

  test('parses integer paise and explicit reference', () {
    final result = parse('Paid ₹1,250.50 to shop. UTR: 123456789012')!;
    expect(result.amountPaise, 125050);
    expect(result.direction, PaymentDirection.debit);
    expect(result.reference, '123456789012');
  });
  test('supports all three allowlisted packages', () {
    for (final package in PaymentNotificationParser.packages) {
      expect(parse('Received INR 50.5', package: package)?.amountPaise, 5050);
    }
  });
  test('ignores unsafe and ambiguous inputs', () {
    for (final text in [
      'Paid ₹50 failed', 'Request received ₹50', 'Paid ₹50 pending',
      'Paid ₹50 received ₹50', 'Paid ₹1.234', 'Paid ₹0',
      'Paid ₹1,2', 'Paid ₹50 cashback', 'Paid ₹50 balance ₹500',
    ]) {
      expect(parse(text), isNull, reason: text);
    }
    expect(parse('Paid ₹50', package: 'unknown.app'), isNull);
  });
  PaymentEvidence evidence({String? account, String? reference, int minutes = 0}) =>
      PaymentEvidence(source: 'sms', amountPaise: 5000,
        direction: PaymentDirection.debit,
        observedAt: now.add(Duration(minutes: minutes)),
        accountId: account, reference: reference);
  test('amount alone never automatically merges', () {
    expect(compareEvidence(evidence(), evidence()), EvidenceMatch.review);
    expect(compareEvidence(evidence(), evidence(minutes: 11)), EvidenceMatch.distinct);
  });
  test('requires matching resolved account and reference', () {
    final a = evidence(account: 'a', reference: '123456789012');
    expect(compareEvidence(a, evidence(account: 'a', reference: '123456789012')), EvidenceMatch.samePayment);
    expect(compareEvidence(a, evidence(account: 'b', reference: '123456789012')), EvidenceMatch.distinct);
    expect(compareEvidence(a, evidence(reference: '123456789012')), EvidenceMatch.review);
    expect(compareEvidence(a, evidence(account: 'a', reference: '123456789013')), EvidenceMatch.distinct);
  });
}
