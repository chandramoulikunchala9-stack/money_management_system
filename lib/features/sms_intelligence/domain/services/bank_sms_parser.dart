import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/payment_identity.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class BankSmsParser {
  static final _amountPattern = RegExp(
    r'(?:\bINR|\bRs\.?|₹)\s*([0-9][0-9,]*(?:\.\d{1,2})?)(?!\d|\.\d)',
    caseSensitive: false,
  );
  static final _referencePattern = RegExp(
    r'\b(?:upi\s+(?:ref|transaction id)|ref(?:erence)?|txn|transaction id|utr|rrn)\s*(?:no\.?|number|id)?\s*[:#-]?\s*\b((?=[a-z\d]*\d)[A-Z0-9]{6,40})\b',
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
    r'\b(OTP|PIN|passcode|security code|one[ -]time password|verification code|do not share)\b',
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
    r'\b(debited|deducted|charged|spent|paid|payment|purchase|transaction of|withdrawn|withdrawal|reversal of|sent|debit of)\b',
    caseSensitive: false,
  );

  // Status notices alone do not prove a money movement. In particular, a
  // scheduled mandate can carry a real reference, account and amount.
  static final _future = RegExp(
    r'\b(?:will|would|shall|may|might|about to|going to|due to be|yet to be|to be|scheduled to|scheduled for|will soon|set to)\s+(?:(?:be|get|automatically|auto|soon|shortly|directly|successfully)\s+){0,5}(?:debit\w*|credit\w*|deduct\w*|charg\w*|withdraw\w*|paid|sent|receiv\w*|collect\w*|process\w*|refund\w*)\b|\b(?:upcoming|pre[- ]?debit|pre[- ]?notification|scheduled payment|scheduled debit|payment due|due for payment|pay by|due on|due tomorrow|payment reminder|outstanding amount|insufficient funds|not (?:been )?(?:paid|received|deducted|processed)|could not|payment request|request (?:for|of|received)|money request|request to pay|payment link|loan offer|loan (?:is )?(?:approved|sanctioned|available|eligible)|pre[- ]?approved|credit limit increased|cashback offer|payment unsuccessful)\b',
    caseSensitive: false,
  );
  static final _mandate = RegExp(
    r'\b(auto[ -]?pay|auto[ -]?debit|e[ -]?mandate|mandate|emi|nach|e[ -]?nach|standing instruction|loan|ecs|sip)\b',
    caseSensitive: false,
  );
  static final _movement = RegExp(
    r'\b(debited|credited|spent|withdrawn|deducted|deposited|charged)\b',
    caseSensitive: false,
  );
  static final _confirmed = RegExp(
    r'\b(?:paid|sent)\s+(?:you\b|(?:₹|rs\.?|inr)|to\b)|(?:₹|rs\.?|inr)\s*[\d,.]+\s+(?:was\s+|has been\s+)?(?:paid|sent|received)\b|\breceived\s+(?:a payment of\s+|payment of\s+)?(?:₹|rs\.?|inr)\s*[\d,.]+\s+from\b|\b(?:payment|purchase|transaction)\s+(?:of\s+(?:inr|rs\.?|₹)\s*[\d,.]+\s+)?(?:was\s+|is\s+)?(?:successful|completed|made)\b|\b(?:successfully paid|successfully sent|refunded|cash withdrawn)\b',
    caseSensitive: false,
  );
  static final _exclude = RegExp(
    r'\b(reminder|is due|due date|minimum due|amount due|bill due|pay now|will be (?:debited|charged)|scheduled for|request(?:ed)? money|collect request|approve request|payment request|win up to|offer expires|limited offer|eligible for|apply now|earn cashback|not debited|not credited)\b',
    caseSensitive: false,
  );
  static final _balance = RegExp(
    r'\b(?:(?:avl|avail|available|current|closing|opening|ledger|total)\.?\s*)?(?:bal(?:ance)?|limit)\.?\s*(?:is|of|:|-)?\s*(?:INR|Rs\.?|₹)\s*[\d,.]+',
    caseSensitive: false,
  );
  static DateTime? _eventDate(String text, DateTime received) {
    final match = RegExp(
      r'\b(?:on|dated?)\s*[:\-]?\s*(\d{1,2})[-/](\d{1,2})[-/](\d{4}|\d{2})\b(?:\s+(?:at\s+)?(\d{1,2}):(\d{2}))?',
      caseSensitive: false,
    ).firstMatch(text);
    if (match == null) return null;
    int part(int i) => int.parse(match[i] ?? '0');
    final year = part(3) + (match[3]!.length == 2 ? 2000 : 0);
    final value = DateTime(year, part(2), part(1), part(4), part(5));
    if (value.month != part(2) ||
        value.day != part(1) ||
        value.isAfter(received.add(const Duration(days: 1))) ||
        received.difference(value).inDays > 90) {
      return null;
    }
    return value;
  }

  ParsedSmsTransaction parse(RawSms sms) {
    final normalizedBody = sms.body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final sourceKey = sms.source == 'sms' ? '' : '${sms.source}|';
    final fingerprint = sha256
        .convert(
          utf8.encode(
            '$sourceKey${sms.sender.toUpperCase()}|$normalizedBody|'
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

    final scheduleText = normalizedBody.replaceAll(
      RegExp(r'\bauto[- ](?=debit|deduct|charge)', caseSensitive: false),
      '',
    );
    if (_exclude.hasMatch(scheduleText) ||
        _future.hasMatch(scheduleText) ||
        RegExp(
          r'\b(?:scheduled|mandate (?:registration|registered|created|activated|approved|set up)|please maintain|ensure sufficient|keep sufficient|maintain sufficient|will (?:be )?reversed|if (?:any )?amount (?:is |was )?(?:debited|deducted))\b',
          caseSensitive: false,
        ).hasMatch(scheduleText)) {
      return _ignored(sms, fingerprint, 'reminder');
    }
    final hasMovement = _movement.hasMatch(normalizedBody);
    final statusOnly =
        _failurePattern.hasMatch(normalizedBody) ||
        _pendingPattern.hasMatch(normalizedBody) ||
        _reversedPattern.hasMatch(normalizedBody);
    if (_mandate.hasMatch(normalizedBody) && !hasMovement) {
      return _ignored(sms, fingerprint, 'mandate_notice');
    }
    if (!hasMovement && !statusOnly && !_confirmed.hasMatch(normalizedBody)) {
      return _ignored(sms, fingerprint, 'unconfirmed');
    }
    final amounts = _amountPattern
        .allMatches(normalizedBody.replaceAll(_balance, ' '))
        .toList();
    final amountMatch = amounts.firstOrNull;
    final direction = _direction(normalizedBody);
    if (amountMatch == null || direction == null) {
      return _ignored(sms, fingerprint, 'not_financial');
    }

    final amount = MoneyFormatter.parseToPaise(amountMatch.group(1)!);
    if (amount == null || amount <= 0) {
      return _ignored(sms, fingerprint, 'invalid_amount');
    }

    final bank = PaymentIdentity.bank(sms.sender, normalizedBody, sms.source);
    final identity = PaymentIdentity.account(normalizedBody);
    final account = identity.suffix;
    final reference = _referencePattern.firstMatch(normalizedBody)?.group(1);
    if (sms.source == 'sms' &&
        bank == null &&
        (account == null || reference == null)) {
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
    final atm =
        RegExp(r'\bATM\b', caseSensitive: false).hasMatch(normalizedBody) &&
        RegExp(
          r'\b(withdrawn|withdrawal|cash|debited)\b',
          caseSensitive: false,
        ).hasMatch(normalizedBody);
    final settlement = RegExp(
      r'\b(?:credit card|cc)\s*(?:bill\s*)?(?:payment|paid|settlement)|\b(?:paid|payment|debited)\b.*\b(?:towards|for|to)\s+(?:your )?(?:\w+ )?credit card\b',
      caseSensitive: false,
    ).hasMatch(normalizedBody);
    final mixed =
        _creditPattern.hasMatch(normalizedBody) &&
        _debitPattern.hasMatch(normalizedBody);
    final reason = identity.ambiguous
        ? 'Choose account'
        : atm
        ? 'ATM withdrawal'
        : settlement
        ? 'Card settlement'
        : amounts.map((m) => m[1]).toSet().length > 1
        ? 'Check the amount'
        : mixed
        ? 'Check the direction'
        : null;
    var confidence = 0.5;
    if (bank != null) confidence += 0.1;
    if (account != null) confidence += 0.1;
    if (reference != null) confidence += 0.1;
    if (merchant != null) confidence += 0.1;

    return ParsedSmsTransaction(
      raw: sms,
      occurredAt: _eventDate(normalizedBody, sms.receivedAt),
      reason: reason,
      creditCard:
          !settlement &&
          RegExp(
            r'\bcredit card\b',
            caseSensitive: false,
          ).hasMatch(normalizedBody),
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
    if (RegExp(r'\b(?:sent|paid) you\b', caseSensitive: false).hasMatch(body)) {
      return TransactionDirection.income;
    }
    if (RegExp(
      r'\bdebited\b.*\bcredited to\b',
      caseSensitive: false,
    ).hasMatch(body)) {
      return TransactionDirection.expense;
    }
    if (_refundPattern.hasMatch(body)) return TransactionDirection.refund;
    if (_creditPattern.hasMatch(body)) return TransactionDirection.income;
    if (_debitPattern.hasMatch(body)) return TransactionDirection.expense;
    return null;
  }

  String? _cleanMerchant(String? value) {
    if (value == null) return null;
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return null;
    return cleaned.length > 50 ? cleaned.substring(0, 50) : cleaned;
  }

  String? _extractMerchant(String body, TransactionDirection direction) {
    if (!direction.isCredit) {
      final handle = RegExp(
        r'(?:\bto\b|\bpayee(?:\s+vpa)?\b|\bvpa\b|\bupi id\b)\s*[:/-]?\s*(?:vpa\s*)?([a-z0-9_.-]{2,80}@[a-z][a-z0-9.-]{1,32})',
        caseSensitive: false,
      ).firstMatch(body);
      if (handle != null) {
        return handle[1]!.replaceFirst(RegExp(r'\.$'), '').toLowerCase();
      }
      final payee = RegExp(
        r'\b(?:merchant(?: name)?|payee(?: name)?|beneficiary)\s*[:=-]\s*([^,;|\n]{2,55}?)(?=\s+(?:ref|on|upi|via|txn|avl|rrn|utr)\b|[.;,|]|$)',
        caseSensitive: false,
      ).firstMatch(body);
      if (payee != null) return _cleanMerchant(payee[1]);
    }
    final pattern = direction.isCredit
        ? _creditMerchantPattern
        : _debitMerchantPattern;
    for (final match in pattern.allMatches(body)) {
      final candidate = _cleanMerchant(match.group(1));
      if (candidate == null) continue;
      if (RegExp(
        r'^(?:(?:your|bank|hdfc|icici|sbi|axis|credit|debit)\s+)*(?:a/c|acct|ac|account|card|bank account|your|vpa|upi)\b|^(?:x+|\*+)?\d+$',
        caseSensitive: false,
      ).hasMatch(candidate)) {
        continue;
      }
      return candidate;
    }
    if (direction.isCredit) {
      return RegExp(
        r'^([\w .&-]{2,45})\s+(?:paid|sent) you\b',
        caseSensitive: false,
      ).firstMatch(body)?.group(1);
    }
    return null;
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
