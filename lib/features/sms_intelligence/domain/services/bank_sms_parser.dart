import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class BankSmsParser {
  static final _amountPattern = RegExp(
    r'(?:INR|Rs\.?|₹)\s*([0-9][0-9,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );
  static final _accountPattern = RegExp(
    r'(?:a/c|acct|account|card)\s*(?:no\.?|ending)?\s*(?:x+|\*+|-)*\s*([0-9]{3,4})',
    caseSensitive: false,
  );
  static final _referencePattern = RegExp(
    r'(?:upi\s+ref|ref(?:erence)?(?:\s+no)?|txn(?:\s+id)?)\s*[:#-]?\s*([A-Z0-9]{6,})',
    caseSensitive: false,
  );
  static final _debitMerchantPattern = RegExp(
    r'(?:\bat\b|\bto\b)\s+([A-Z0-9@._&* -]{2,50}?)(?=\s+(?:on|ref|avl|available|bal|via|using|txn|upi|from)\b|[.;,]|$)',
    caseSensitive: false,
  );
  static final _creditMerchantPattern = RegExp(
    r'\bfrom\b\s+([A-Z0-9@._&* -]{2,50}?)(?=\s+(?:on|ref|avl|available|bal|via|using|txn|upi)\b|[.;,]|$)',
    caseSensitive: false,
  );
  static final _otpPattern = RegExp(
    r'\b(OTP|one[ -]time password|verification code|do not share)\b',
    caseSensitive: false,
  );
  static final _failurePattern = RegExp(
    r'\b(failed|declined|unsuccessful|cancelled)\b',
    caseSensitive: false,
  );
  static final _pendingPattern = RegExp(
    r'\b(pending|processing|initiated)\b',
    caseSensitive: false,
  );
  static final _reversedPattern = RegExp(
    r'\b(reversed|reversal|revoked)\b',
    caseSensitive: false,
  );
  static final _refundPattern = RegExp(
    r'\b(refund(?:ed)?|cashback)\b',
    caseSensitive: false,
  );
  static final _creditPattern = RegExp(
    r'\b(credited|received|deposited|credit of|added to)\b',
    caseSensitive: false,
  );
  static final _debitPattern = RegExp(
    r'\b(debited|spent|paid|payment|purchase|transaction of|withdrawn|sent|debit of)\b',
    caseSensitive: false,
  );

  ParsedSmsTransaction parse(RawSms sms) {
    final normalizedBody = sms.body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final fingerprint = sha256
        .convert(
          utf8.encode(
            '${sms.sender.toUpperCase()}|$normalizedBody|'
            '${sms.receivedAt.millisecondsSinceEpoch}',
          ),
        )
        .toString();

    if (normalizedBody.isEmpty) {
      return _ignored(sms, fingerprint, 'empty');
    }
    if (_otpPattern.hasMatch(normalizedBody)) {
      return _ignored(sms, fingerprint, 'otp');
    }

    final amountMatch = _amountPattern.firstMatch(normalizedBody);
    final direction = _direction(normalizedBody);
    if (amountMatch == null || direction == null) {
      return _ignored(sms, fingerprint, 'not_financial');
    }

    final amount = MoneyFormatter.parseToPaise(amountMatch.group(1)!);
    if (amount == null || amount <= 0) {
      return _ignored(sms, fingerprint, 'invalid_amount');
    }

    final bank = _identifyBank(sms.sender, '');
    final account = _accountPattern.firstMatch(normalizedBody)?.group(1);
    final reference = _referencePattern.firstMatch(normalizedBody)?.group(1);
    if (bank == null && (account == null || reference == null)) {
      return _ignored(sms, fingerprint, 'unverified_alert');
    }
    final merchant = _extractMerchant(normalizedBody, direction);
    final status = _failurePattern.hasMatch(normalizedBody)
        ? 'failed'
        : _pendingPattern.hasMatch(normalizedBody)
        ? 'pending'
        : _reversedPattern.hasMatch(normalizedBody)
        ? 'reversed'
        : 'posted';
    var confidence = 0.5;
    if (bank != null) confidence += 0.1;
    if (account != null) confidence += 0.1;
    if (reference != null) confidence += 0.1;
    if (merchant != null) confidence += 0.1;

    return ParsedSmsTransaction(
      raw: sms,
      disposition: SmsParseDisposition.parsed,
      fingerprint: fingerprint,
      amountPaise: amount,
      direction: direction,
      bank: bank,
      accountHint: account,
      merchant: merchant,
      reference: reference?.toUpperCase(),
      status: status,
      confidence: confidence.clamp(0, 0.95),
    );
  }

  TransactionDirection? _direction(String body) {
    if (_refundPattern.hasMatch(body)) return TransactionDirection.refund;
    if (_creditPattern.hasMatch(body)) return TransactionDirection.income;
    if (_debitPattern.hasMatch(body)) return TransactionDirection.expense;
    return null;
  }

  String? _identifyBank(String sender, String body) {
    final source = '${sender.toUpperCase()} ${body.toUpperCase()}';
    const banks = {
      'HDFC': 'HDFC Bank',
      'SBI': 'State Bank of India',
      'ICICI': 'ICICI Bank',
      'AXIS': 'Axis Bank',
      'KOTAK': 'Kotak Mahindra Bank',
      'IDFC': 'IDFC FIRST Bank',
      'YESBANK': 'YES Bank',
      'YES BANK': 'YES Bank',
      'CANARA': 'Canara Bank',
      'BANK OF BARODA': 'Bank of Baroda',
      'BOB': 'Bank of Baroda',
      'PNB': 'Punjab National Bank',
      'INDUSIND': 'IndusInd Bank',
    };
    for (final entry in banks.entries) {
      if (source.contains(entry.key)) return entry.value;
    }
    return null;
  }

  String? _cleanMerchant(String? value) {
    if (value == null) return null;
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return null;
    return cleaned.length > 50 ? cleaned.substring(0, 50) : cleaned;
  }

  String? _extractMerchant(String body, TransactionDirection direction) {
    final pattern = direction.isCredit
        ? _creditMerchantPattern
        : _debitMerchantPattern;
    String? selected;
    for (final match in pattern.allMatches(body)) {
      final candidate = _cleanMerchant(match.group(1));
      if (candidate == null) continue;
      final lower = candidate.toLowerCase();
      if (lower.startsWith('account ') ||
          lower.startsWith('acct ') ||
          lower.startsWith('a/c ') ||
          lower.startsWith('card ')) {
        continue;
      }
      selected = candidate;
    }
    return selected;
  }

  ParsedSmsTransaction _ignored(
    RawSms sms,
    String fingerprint,
    String reason,
  ) => ParsedSmsTransaction(
    raw: sms,
    disposition: SmsParseDisposition.ignored,
    fingerprint: fingerprint,
    status: 'ignored',
    confidence: 0,
    ignoreReason: reason,
  );
}
