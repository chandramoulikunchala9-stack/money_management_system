/// A normalized observation, not an instruction to post a ledger entry.
enum PaymentDirection { debit, credit }

class PaymentEvidence {
  const PaymentEvidence({
    required this.source,
    required this.amountPaise,
    required this.direction,
    required this.observedAt,
    this.reference,
    this.accountId,
  });

  final String source;
  final int amountPaise;
  final PaymentDirection direction;
  final DateTime observedAt;
  final String? reference;
  final String? accountId;
}

enum EvidenceMatch { distinct, review, samePayment }

/// Never merge on amount alone. Account identity must be resolved by the user
/// or a trusted account mapping before automatic reconciliation.
EvidenceMatch compareEvidence(PaymentEvidence a, PaymentEvidence b) {
  if (a.amountPaise != b.amountPaise || a.direction != b.direction) {
    return EvidenceMatch.distinct;
  }
  if (a.accountId != null && b.accountId != null &&
      a.accountId != b.accountId) {
    return EvidenceMatch.distinct;
  }
  final delta = a.observedAt.difference(b.observedAt).abs();
  final ar = a.reference?.trim().toUpperCase();
  final br = b.reference?.trim().toUpperCase();
  if (ar != null && ar.isNotEmpty && br != null && br.isNotEmpty) {
    if (ar != br) return EvidenceMatch.distinct;
    if (delta > const Duration(days: 7)) return EvidenceMatch.review;
    if (a.accountId != null && a.accountId!.isNotEmpty &&
        a.accountId == b.accountId) {
      return EvidenceMatch.samePayment;
    }
    return EvidenceMatch.review;
  }
  return delta <= const Duration(minutes: 10)
      ? EvidenceMatch.review
      : EvidenceMatch.distinct;
}

/// Conservative parser for explicit successful payment notifications.
/// Unknown, ambiguous, promotional and pending messages are ignored.
/// Package allowlisting is also required at the Android capture boundary.
class PaymentNotificationParser {
  static const packages = {
    'com.google.android.apps.nbu.paisa.user',
    'com.phonepe.app',
    'net.one97.paytm',
    'in.org.npci.upiapp',
    'in.amazon.mShop.android.shopping',
    'com.sbi.lotusintouch',
    'com.csam.icici.bank.imobile',
    'com.axis.mobile',
    'com.snapwork.hdfc',
  };

  PaymentEvidence? parse({
    required String packageName,
    required String text,
    required DateTime observedAt,
  }) {
    if (!packages.contains(packageName) || text.length > 2048) return null;
    final lower = text.toLowerCase();
    if (RegExp(r'\b(failed|pending|processing|declined|request|requested|otp|cashback|reward|reversed|refund|offer|not|unsuccessful|scheduled|reminder|collect)\b').hasMatch(lower)) {
      return null;
    }
    final debit = RegExp(r'\b(paid|sent|debited)\b').hasMatch(lower);
    final credit = RegExp(r'\b(received|credited)\b').hasMatch(lower);
    if (debit == credit) return null;
    final amounts = RegExp(r'(?:₹|\bINR\s*|\bRs\.?\s*)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)(?![0-9.,])', caseSensitive: false).allMatches(text).toList();
    if (amounts.length != 1) return null;
    final raw = amounts.single.group(1)!;
    if (raw.contains(',') && !RegExp(r'^(?:\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})*,\d{3})(?:\.\d{1,2})?$').hasMatch(raw)) return null;
    final parts = raw.replaceAll(',', '').split('.');
    final rupees = int.tryParse(parts.first);
    if (rupees == null || rupees > 999999999999) return null;
    final paise = rupees * 100 + (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
    if (paise <= 0) return null;
    final reference = RegExp(r'\b(?:UTR|UPI\s+ref(?:erence)?)\s*[:#]?\s*(\d{12})\b', caseSensitive: false).firstMatch(text)?.group(1);
    return PaymentEvidence(source: packageName, amountPaise: paise,
      direction: debit ? PaymentDirection.debit : PaymentDirection.credit,
      observedAt: observedAt, reference: reference);
  }
}
