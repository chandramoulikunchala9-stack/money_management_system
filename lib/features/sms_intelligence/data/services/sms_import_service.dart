import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/bank_sms_parser.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/merchant_categorizer.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:uuid/uuid.dart';

class SmsImportService {
  SmsImportService(
    this._database,
    this._platform, {
    BankSmsParser? parser,
    MerchantCategorizer? categorizer,
    Uuid? uuid,
  }) : _parser = parser ?? BankSmsParser(),
       _categorizer = categorizer ?? MerchantCategorizer(_database),
       _uuid = uuid ?? const Uuid();

  final AppDatabase _database;
  final SmsPlatformService _platform;
  final BankSmsParser _parser;
  final MerchantCategorizer _categorizer;
  final Uuid _uuid;
  static const _checkpoint = 'sms-inbox';
  Future<SmsImportSummary>? _scan;

  Future<SmsImportSummary> importHistory({DateTime? since, int limit = 1000}) =>
      _scan ??= _readInbox(since, limit).whenComplete(() => _scan = null);

  Future<void> catchUp() async {
    final row = await (_database.select(
      _database.syncState,
    )..where((table) => table.key.equals(_checkpoint))).getSingleOrNull();
    if (row?.checkpointAt != null) {
      await importHistory(since: row!.checkpointAt);
    }
  }

  Future<SmsImportSummary> _readInbox(DateTime? since, int limit) async {
    final scanStarted = DateTime.now();
    final messages = await _platform.scanInbox(since: since, limit: limit);
    final summary = await processAll(messages);
    final checkpoint = since != null && messages.isNotEmpty
        ? messages.last.receivedAt
        : scanStarted;
    await _database
        .into(_database.syncState)
        .insertOnConflictUpdate(
          SyncStateCompanion.insert(
            key: _checkpoint,
            checkpointAt: Value(checkpoint),
          ),
        );
    return summary;
  }

  Future<SmsImportSummary> processAll(Iterable<RawSms> messages) async {
    var summary = const SmsImportSummary();
    for (final message in messages) {
      summary = summary.add(await processMessage(message));
    }
    return summary;
  }

  Future<SmsImportOutcome> processMessage(RawSms raw) =>
      _database.transaction(() => _processMessage(raw));

  Future<SmsImportOutcome> _processMessage(RawSms raw) async {
    final parsed = _parser.parse(raw);
    final existingFingerprint =
        await (_database.select(_database.smsRecords)
              ..where((table) => table.fingerprint.equals(parsed.fingerprint)))
            .getSingleOrNull();
    if (existingFingerprint != null) {
      return const SmsImportOutcome(duplicate: true);
    }

    if (!parsed.shouldCreateTransaction) {
      return const SmsImportOutcome(ignored: true);
    }
    final smsId = _uuid.v4();

    final dedupeKey = _dedupeKey(parsed);
    final duplicateTransaction = await (_database.select(
      _database.transactions,
    )..where((table) => table.dedupeKey.equals(dedupeKey))).getSingleOrNull();
    if (duplicateTransaction != null) {
      await _database
          .into(_database.smsRecords)
          .insert(
            SmsRecordsCompanion.insert(
              id: smsId,
              fingerprint: parsed.fingerprint,
              sender: raw.sender,
              receivedAt: raw.receivedAt,
              processedAt: Value(DateTime.now()),
              parseStatus: const Value('duplicate'),
              parsedTransactionId: Value(duplicateTransaction.id),
            ),
          );
      return const SmsImportOutcome(duplicate: true);
    }

    final categoryId = await _categorizer.categorize(parsed);
    final needsReview =
        parsed.confidence < 0.75 ||
        parsed.merchant == null ||
        parsed.status != 'posted';
    final transactionId = _uuid.v4();
    await _database.transaction(() async {
      final accountId = await _findOrCreateAccount(parsed);
      final merchantId = await _findOrCreateMerchant(parsed.merchant);
      await _database
          .into(_database.smsRecords)
          .insert(
            SmsRecordsCompanion.insert(
              id: smsId,
              fingerprint: parsed.fingerprint,
              sender: raw.sender,
              receivedAt: raw.receivedAt,
              processedAt: Value(DateTime.now()),
              parseStatus: Value(needsReview ? 'review' : 'parsed'),
            ),
          );
      final now = DateTime.now();
      await _database
          .into(_database.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: transactionId,
              accountId: accountId,
              categoryId: Value(categoryId),
              merchantId: Value(merchantId),
              smsRecordId: Value(smsId),
              amountPaise: parsed.amountPaise!,
              direction: parsed.direction!.value,
              status: Value(parsed.status),
              source: const Value('sms'),
              description:
                  parsed.merchant ?? '${parsed.bank ?? 'Bank'} transaction',
              externalReference: Value(parsed.reference),
              dedupeKey: Value(dedupeKey),
              isExcluded: Value(parsed.status != 'posted'),
              needsReview: Value(needsReview),
              occurredAt: raw.receivedAt,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await (_database.update(
        _database.smsRecords,
      )..where((table) => table.id.equals(smsId))).write(
        SmsRecordsCompanion(parsedTransactionId: Value(transactionId)),
      );
    });
    return SmsImportOutcome(imported: true, needsReview: needsReview);
  }

  Stream<SmsImportOutcome> get liveImports =>
      _platform.liveMessages.asyncMap(processMessage);

  Future<void> approve(String transactionId) async {
    await (_database.update(
      _database.transactions,
    )..where((table) => table.id.equals(transactionId))).write(
      TransactionsCompanion(
        needsReview: const Value(false),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> exclude(String transactionId) async {
    await (_database.update(
      _database.transactions,
    )..where((table) => table.id.equals(transactionId))).write(
      TransactionsCompanion(
        needsReview: const Value(false),
        isExcluded: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<String> _findOrCreateAccount(ParsedSmsTransaction parsed) async {
    final accounts = await _database.select(_database.accounts).get();
    for (final account in accounts) {
      final hintMatches =
          parsed.accountHint != null &&
          account.maskedNumber == parsed.accountHint &&
          (parsed.bank == null ||
              account.institution == null ||
              account.institution == parsed.bank);
      final bankMatches =
          parsed.bank != null && account.institution == parsed.bank;
      if (hintMatches || (parsed.accountHint == null && bankMatches)) {
        return account.id;
      }
    }

    final id = _uuid.v4();
    final now = DateTime.now();
    await _database
        .into(_database.accounts)
        .insert(
          AccountsCompanion.insert(
            id: id,
            name: parsed.accountHint == null
                ? parsed.bank ?? 'Imported bank account'
                : '${parsed.bank ?? 'Bank'} •${parsed.accountHint}',
            type: const Value('bank'),
            institution: Value(parsed.bank),
            maskedNumber: Value(parsed.accountHint),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<String?> _findOrCreateMerchant(String? merchantName) async {
    if (merchantName == null || merchantName.trim().isEmpty) return null;
    final canonical = merchantName.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    final existing =
        await (_database.select(_database.merchants)
              ..where((table) => table.canonicalName.equals(canonical)))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    final id = _uuid.v4();
    await _database
        .into(_database.merchants)
        .insert(
          MerchantsCompanion.insert(
            id: id,
            canonicalName: canonical,
            displayName: merchantName.trim(),
            createdAt: DateTime.now(),
          ),
        );
    return id;
  }

  String _dedupeKey(ParsedSmsTransaction parsed) {
    if (parsed.reference == null) return parsed.fingerprint;
    final date = parsed.raw.receivedAt;
    final day = '${date.year}-${date.month}-${date.day}';
    return sha256
        .convert(
          utf8.encode(
            '${parsed.bank}|${parsed.reference}|${parsed.amountPaise}|'
            '${parsed.direction?.value}|${parsed.status}|$day|'
            '${parsed.accountHint}',
          ),
        )
        .toString();
  }
}
