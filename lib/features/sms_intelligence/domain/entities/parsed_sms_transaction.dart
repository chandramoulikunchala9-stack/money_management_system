import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

enum SmsParseDisposition { parsed, ignored }

class ParsedSmsTransaction {
  const ParsedSmsTransaction({
    required this.raw,
    required this.disposition,
    required this.fingerprint,
    required this.status,
    required this.confidence,
    this.amountPaise,
    this.direction,
    this.bank,
    this.accountHint,
    this.merchant,
    this.reference,
    this.ignoreReason,
    this.occurredAt,
    this.reason,
    this.creditCard = false,
  });

  final RawSms raw;
  final SmsParseDisposition disposition;
  final String fingerprint;
  final int? amountPaise;
  final TransactionDirection? direction;
  final String? bank;
  final String? accountHint;
  final String? merchant;
  final String? reference;
  final String status;
  final double confidence;
  final String? ignoreReason;
  final DateTime? occurredAt;
  final String? reason;
  final bool creditCard;

  bool get shouldCreateTransaction =>
      disposition == SmsParseDisposition.parsed &&
      amountPaise != null &&
      direction != null;
}
