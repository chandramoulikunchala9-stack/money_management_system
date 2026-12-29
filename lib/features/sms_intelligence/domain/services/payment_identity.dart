import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';

/// Only trust a recognized sender or the institution attached to the payer's
/// account. A payee name or VPA suffix must never determine the bank.
abstract final class PaymentIdentity {
  static const banks = <String, List<String>>{
    'HDFC Bank': ['HDFC', 'HDFCBK', 'HDFCBANK', 'HDFCCC'],
    'State Bank of India': [
      'SBI',
      'SBIINB',
      'SBIPSG',
      'SBIUPI',
      'SBICRD',
      'SBIBNK',
      'SBIATM',
      'SBIKBP',
      'SBIPAY',
      'SBIYNO',
      'SBIN',
    ],
    'ICICI Bank': [
      'ICICI',
      'ICICIB',
      'ICICIBANK',
      'ICICIC',
      'ICICIT',
      'ICIUPI',
    ],
    'Axis Bank': ['AXIS', 'AXISBK', 'AXISBANK', 'AXISIB', 'AXISBN', 'AXISCC'],
    'Kotak Mahindra Bank': ['KOTAK', 'KOTAKB', 'KOTAKBANK', 'KOTAKMAHINDRA'],
    'IDFC FIRST Bank': ['IDFC', 'IDFCFB', 'IDFCFIRST', 'IDFCBK'],
    'YES Bank': ['YESBANK', 'YESBNK', 'YESBK'],
    'Canara Bank': ['CANARA', 'CANBNK', 'CNRBNK', 'CANBKA', 'CANBK'],
    'Bank of Baroda': ['BOB', 'BOBBNK', 'BOBIBK', 'BOBTXN', 'BOBSMS'],
    'Punjab National Bank': ['PNB', 'PNBSMS', 'PNBNK', 'PNBOTP'],
    'IndusInd Bank': ['INDUSIND', 'INDBNK', 'INDUSB'],
    'Bank of India': ['BOI', 'BOIIND', 'BOIBNK'],
    'Union Bank of India': ['UBI', 'UNIONBANK', 'UNIONB', 'UBINBK', 'UBISMS'],
    'Indian Bank': ['INDBAN', 'INDSMS', 'INDBNS', 'INDIANB'],
    'Federal Bank': ['FEDERAL', 'FEDBNK', 'FEDBKL'],
    'Bank of Maharashtra': ['MAHABK', 'BOMBNK'],
    'Indian Overseas Bank': ['IOB', 'IOBCHN', 'IOBBNK'],
    'AU Small Finance Bank': ['AUBANK', 'AUSFB'],
    'RBL Bank': ['RBL', 'RBLBNK', 'RBLBKK'],
    'Karnataka Bank': ['KBLBNK', 'KARBNK'],
    'Jio Payments Bank': ['JIOPB', 'JIOBNK'],
    'Airtel Payments Bank': ['AIRBNK', 'AIRTELBANK'],
    'Paytm Payments Bank': ['PAYTMB', 'PAYTMBANK'],
  };
  static String _key(String v) =>
      v.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  static final _alias = {
    for (final bank in banks.entries)
      for (final name in [bank.key, ...bank.value]) _key(name): bank.key,
  };
  static String? institution(String? v) {
    if (v == null) return null;
    return _alias[_key(v)];
  }

  static String? bank(String sender, String body, String source) {
    final tag = sender
        .toUpperCase()
        .trim()
        .replaceFirst(RegExp(r'^[A-Z]{2}-'), '')
        .replaceFirst(RegExp(r'-[PTSG]$'), '');
    final trusted = institution(tag);
    if (trusted != null) return trusted;
    if (source == 'sms') return null;
    if (source == 'gmail') {
      final name = sender.split('<').first.trim();
      if (!name.contains('@') && institution(name) != null) {
        return institution(name);
      }
    }
    final found = RegExp(
      r'\b(HDFC|SBI|State Bank of India|Axis|ICICI|Canara|Kotak(?: Mahindra)?|IDFC FIRST|IndusInd|Bank of Baroda|Union Bank of India|Federal|PNB|Indian Bank|Bank of India|Indian Overseas Bank|Yes Bank)(?: Bank)?\s+(?:A/?C\b|Acct\b|Account\b|Savings\b|Credit Card\b|Debit Card\b)',
      caseSensitive: false,
    ).firstMatch(body);
    return institution(found?[1]);
  }

  static final _number = RegExp(
    r'\b(a\s*/\s*c|ac|acct|account|(?:credit |debit )?card)\b\s*(?:no\.?|number|ending(?:\s+(?:with|in))?|last\s*4\s*digits)?\s*[:.#-]?\s*(?:[xX*•-]\s*)*(\d{3,19})(?!\d)',
    caseSensitive: false,
  );
  static ({String? suffix, bool ambiguous, bool card}) account(String text) {
    final found = <(String, bool)>[];
    for (final m in _number.allMatches(text)) {
      final before = text.substring(0, m.start);
      if (RegExp(
        r'(?:beneficiary|recipient|payee|loan|mandate|ref|upi id)\s*(?:bank\s*)?$',
        caseSensitive: false,
      ).hasMatch(before)) {
        continue;
      }
      if (RegExp(
        r'\b(?:debited|paid|sent)\b.*\b(?:to|towards)\s*(?:[a-z]+ ){0,3}$',
        caseSensitive: false,
      ).hasMatch(before)) {
        continue;
      }
      if (RegExp(
        r'\bcredited\b.*\bfrom\s*(?:[a-z]+ ){0,3}$',
        caseSensitive: false,
      ).hasMatch(before)) {
        continue;
      }
      final digits = m[2]!;
      found.add((
        digits.length <= 4 ? digits : digits.substring(digits.length - 4),
        m[1]!.toLowerCase().contains('card'),
      ));
    }
    final unique = found.toSet();
    return (
      suffix: unique.length == 1 ? unique.single.$1 : null,
      ambiguous: unique.length > 1,
      card: unique.length == 1 && unique.single.$2,
    );
  }

  static bool matches(Account a, ParsedSmsTransaction p) {
    if (a.type == 'cash' || a.type == 'wallet' || p.accountHint == null) {
      return false;
    }
    final card = account(p.raw.body).card;
    if (p.creditCard && a.type != 'credit_card') return false;
    if (!card && a.type == 'credit_card') return false;
    if (a.maskedNumber?.replaceAll(RegExp(r'\D'), '') != p.accountHint) {
      return false;
    }
    final known = institution(a.institution) ?? institution(a.name);
    if (p.bank == null) return true;
    if (known != null) return known == p.bank;
    return (a.institution ?? '').trim().isEmpty;
  }

  static String merchantKey(String name) {
    final lower = name.toLowerCase().trim();
    if (lower.contains('@')) return 'vpa:$lower';
    return lower.replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
  }
}
