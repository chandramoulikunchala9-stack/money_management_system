import 'dart:async';

import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/bank_sms_parser.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/merchant_categorizer.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/payment_identity.dart';
import 'package:uuid/uuid.dart';

import 'package:money_matters/features/imports/data/category_prompts.dart';

import 'package:money_matters/features/imports/data/account_links.dart';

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

  Future<SmsImportSummary> importHistory({
    DateTime? since,
    int limit = 1500,
  }) async {
    final active = _scan;
    if (active != null) {
      if (since != null) return active;
      await active;
    }
    return _scan ??= _readInbox(
      since,
      limit.clamp(1, 2000),
    ).whenComplete(() => _scan = null);
  }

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
    var summary = const SmsImportSummary();
    var batch = await _platform.scanInbox(since: since, limit: limit);
    while (batch.isNotEmpty) {
      summary = summary.combine(await processAll(batch));
      if (batch.length < limit) break;
      final cursor = batch.last;
      batch = await _platform.page(after: cursor, limit: limit);
      if (batch.isNotEmpty && batch.last.id == cursor.id) {
        throw StateError('Inbox cursor did not advance');
      }
    }
    await _database
        .into(_database.syncState)
        .insertOnConflictUpdate(
          SyncStateCompanion.insert(
            key: _checkpoint,
            checkpointAt: Value(scanStarted),
          ),
        );
    return summary;
  }

  /// Rescan only to audit earlier, unedited SMS transactions. No new rows,
  /// deletes or automatic reassignments are made during this operation.
  Future<SmsImportSummary> recheckHistory() async {
    final db = _database;
    final tx = db.transactions;
    final records = await (db.select(
      db.smsRecords,
    )..where((r) => r.parsedTransactionId.isNotNull())).get();
    final candidates = {
      for (final r in records)
        if (r.source == 'sms') r.fingerprint: r.parsedTransactionId!,
    };
    final verified = {
      for (final r in records)
        if (r.source != 'sms') r.parsedTransactionId,
    };
    final accounts = {
      for (final a in await db.select(db.accounts).get()) a.id: a,
    };
    final marked = <String, ({String reason, ParsedSmsTransaction parsed})>{};
    var scanned = 0;
    var batch = await _platform.scanInbox(limit: 1000);
    while (batch.isNotEmpty) {
      for (final raw in batch) {
        final p = _parser.parse(raw);
        final id = candidates[p.fingerprint];
        if (id == null || verified.contains(id) || marked.containsKey(id)) {
          continue;
        }
        scanned++;
        final t = await (db.select(
          tx,
        )..where((r) => r.id.equals(id))).getSingleOrNull();
        if (t == null ||
            t.source != 'sms' ||
            t.status != 'posted' ||
            t.isExcluded ||
            t.needsReview ||
            t.transferGroupId != null ||
            t.updatedAt != t.createdAt ||
            t.originalTransactionId != null) {
          continue;
        }
        final a = accounts[t.accountId];
        String? reason;
        if (!p.shouldCreateTransaction) {
          reason = 'Unconfirmed payment alert';
        } else if (p.amountPaise != t.amountPaise ||
            p.direction?.value != t.direction ||
            p.status != 'posted') {
          reason = 'Check amount and direction';
        } else if (a == null ||
            !PaymentIdentity.matches(a, p) ||
            RegExp(
              r'\bdebit card\b',
              caseSensitive: false,
            ).hasMatch(raw.body)) {
          reason = 'Choose account';
        } else {
          reason = p.reason;
        }
        if (reason != null) marked[id] = (reason: reason, parsed: p);
      }
      if (batch.length < 1000) break;
      final cursor = batch.last;
      batch = await _platform.page(after: cursor, limit: 1000);
      if (batch.isNotEmpty && batch.last.id == cursor.id) {
        throw StateError('Inbox cursor did not advance');
      }
    }
    var count = 0;
    await db.transaction(() async {
      for (final entry in marked.entries) {
        final refunds = await (db.select(
          tx,
        )..where((r) => r.originalTransactionId.equals(entry.key))).get();
        if (refunds.isNotEmpty) continue;
        final changed =
            await (db.update(tx)..where(
                  (r) =>
                      r.id.equals(entry.key) &
                      r.updatedAt.equalsExp(r.createdAt) &
                      r.status.equals('posted') &
                      r.isExcluded.equals(false) &
                      r.needsReview.equals(false) &
                      r.transferGroupId.isNull(),
                ))
                .write(
                  TransactionsCompanion(
                    needsReview: const Value(true),
                    reviewReason: Value(entry.value.reason),
                    updatedAt: Value(DateTime.now()),
                  ),
                );
        if (changed > 0 && entry.value.reason == 'Choose account') {
          await AccountLinks(db).offer(entry.key, entry.value.parsed);
        }
        count += changed;
      }
    });
    return SmsImportSummary(scanned: scanned, needsReview: count);
  }

  Future<SmsImportSummary> processAll(Iterable<RawSms> messages) async {
    var summary = const SmsImportSummary();
    for (final message in messages) {
      summary = summary.add(await processMessage(message));
    }
    return summary;
  }

  Future<SmsImportOutcome> processMessage(RawSms raw) async {
    final parsed = _parser.parse(raw);
    if (!parsed.shouldCreateTransaction) {
      return const SmsImportOutcome(ignored: true);
    }
    return importParsed(parsed);
  }

  // All sources use the same transaction boundary for matching and posting.
  Future<SmsImportOutcome> importParsed(
    ParsedSmsTransaction parsed, {
    String? accountId,
  }) => _database.transaction(() => _record(parsed, accountId));

  Future<SmsImportOutcome> _record(
    ParsedSmsTransaction p,
    String? selected,
  ) async {
    final db = _database;
    final raw = p.raw;
    final now = DateTime.now();
    final evidenceId = _uuid.v4();
    final ref = p.reference;
    final when = p.occurredAt ?? raw.receivedAt;
    final direction = p.direction!.value;
    final amount = p.amountPaise!;
    const duplicate = SmsImportOutcome(duplicate: true);
    if (await (db.select(db.smsRecords)
              ..where((r) => r.fingerprint.equals(p.fingerprint)))
            .getSingleOrNull() !=
        null) {
      return duplicate;
    }
    Future<void> evidence(String id, String status) async {
      await db
          .into(db.smsRecords)
          .insert(
            SmsRecordsCompanion.insert(
              id: evidenceId,
              fingerprint: p.fingerprint,
              source: Value(raw.source),
              sender: raw.source == 'gmail' || raw.source == 'email'
                  ? p.bank ?? 'Email'
                  : raw.sender,
              receivedAt: raw.receivedAt,
              processedAt: Value(now),
              parseStatus: Value(status),
              parsedTransactionId: Value(id),
            ),
          );
    }

    final accounts = await db.select(db.accounts).get();
    final links = AccountLinks(db);
    final linked = selected == null ? await links.match(p) : null;
    final card = PaymentIdentity.account(raw.body).card;
    final candidates = accounts.where((a) {
      if (selected != null) return a.id == selected;
      if (linked != null) return a.id == linked;
      if (card &&
          RegExp(r'\bdebit card\b', caseSensitive: false).hasMatch(raw.body)) {
        return false;
      }
      return PaymentIdentity.matches(a, p);
    }).toList();
    final active = candidates.where((a) => !a.isArchived).toList();
    if (selected != null && active.isEmpty) {
      throw const FormatException('Choose an active account.');
    }
    final unambiguous =
        active.length == 1 &&
        (selected != null ||
            (p.accountHint?.length == 4 && candidates.length == 1));
    String? account = unambiguous ? active.single.id : null;
    String? reason = p.reason;
    if (account == null &&
        candidates.isEmpty &&
        linked == null &&
        (!card || p.creditCard) &&
        p.accountHint?.length == 4 &&
        p.status == 'posted' &&
        p.reason != 'Choose account' &&
        p.bank != null &&
        raw.source == 'sms') {
      account = await _newAccount(p);
    }
    if (account == null) reason = 'Choose account';
    final isStatement = selected != null;
    if (!isStatement &&
        (p.confidence < 0.75 ||
            (raw.source == 'sms' && p.bank == null) ||
            p.merchant == null ||
            raw.source == 'email' ||
            raw.source == 'gmail' ||
            raw.sender == 'Outlook' ||
            raw.sender == 'Gmail')) {
      reason ??= 'Check details';
    }
    if (p.status != 'posted') reason = 'Payment ${p.status}';
    final tx = db.transactions;
    final around =
        await (db.select(tx)..where(
              (r) =>
                  (r.amountPaise.equals(amount) |
                      (ref == null
                          ? const Constant(false)
                          : r.externalReference.equals(ref))) &
                  r.occurredAt.isBetweenValues(
                    when.subtract(const Duration(days: 3)),
                    when.add(const Duration(days: 3)),
                  ),
            ))
            .get();
    bool compatible(Transaction t) =>
        account == t.accountId ||
        (t.needsReview &&
            (t.reviewReason == 'Choose account' ||
                (t.status == 'pending' &&
                    t.accountId == 'cash-account' &&
                    t.externalReference != null &&
                    t.externalReference == ref))) ||
        (account == null && p.accountHint == null);
    bool sameSide(Transaction t) =>
        t.direction == direction ||
        (direction == 'expense' && t.direction == 'transfer_out') ||
        (direction == 'income' && t.direction == 'transfer_in');
    bool sameDay(Transaction t) =>
        t.occurredAt.year == when.year &&
        t.occurredAt.month == when.month &&
        t.occurredAt.day == when.day;
    final nearby = around.where((t) => compatible(t) && sameSide(t)).toList();
    final relevant = nearby.where((t) => t.amountPaise == amount).toList();
    final conflict =
        ref != null &&
        p.status == 'posted' &&
        nearby.any(
          (t) =>
              t.externalReference == ref &&
              (t.amountPaise != amount ||
                  t.status == 'reversed' ||
                  t.status == 'failed'),
        );
    if (conflict && account != null) reason = 'Conflicting reference';
    final exact = relevant
        .where(
          (t) =>
              ref != null &&
              t.externalReference == ref &&
              (t.status == p.status ||
                  (t.status == 'pending' && p.status == 'posted') ||
                  (t.status == 'posted' && p.status == 'pending')),
        )
        .toList();
    final merchant = _canonical(p.merchant ?? '');
    final likely = relevant.where((t) {
      if (t.status != 'posted' || p.status != 'posted') return false;
      if (ref != null &&
          t.externalReference != null &&
          ref != t.externalReference) {
        return false;
      }
      final gap = t.occurredAt.difference(when).abs();
      final sameName =
          merchant.isNotEmpty && _canonical(t.description) == merchant;
      if (t.source == raw.source ||
          account == null ||
          t.accountId != account ||
          when.hour == 0 && when.minute == 0) {
        return false;
      }
      return sameName &&
          gap <= const Duration(minutes: 3) &&
          !isStatement &&
          !['pdf', 'statement', 'manual', 'csv'].contains(t.source);
    }).toList();
    final matches = exact.isNotEmpty ? exact : likely;
    if (matches.length == 1 && !conflict) {
      final previous = matches.single;
      final finalized = previous.status == 'pending' && p.status == 'posted';
      final clearer =
          previous.needsReview &&
          previous.status == 'posted' &&
          !previous.isExcluded &&
          reason == null &&
          (previous.reviewReason == 'Choose account' ||
              previous.reviewReason == 'Check details') &&
          p.status == 'posted';
      final identified =
          previous.needsReview &&
          previous.reviewReason == 'Choose account' &&
          account != null &&
          p.status == 'posted';
      if (finalized || clearer || identified) {
        await (db.update(tx)..where((r) => r.id.equals(previous.id))).write(
          TransactionsCompanion(
            status: const Value('posted'),
            isExcluded: const Value(false),
            accountId: Value(account ?? previous.accountId),
            needsReview: Value(reason != null),
            reviewReason: Value(reason),
            description: Value(p.merchant ?? previous.description),
            merchantId: p.merchant == null
                ? const Value.absent()
                : Value(await _findOrCreateMerchant(p.merchant)),
            categoryId: Value(await _categorizer.categorize(p)),
            occurredAt: Value(p.occurredAt ?? previous.occurredAt),
            externalReference: Value(ref ?? previous.externalReference),
            updatedAt: Value(now),
          ),
        );
      } else if (previous.externalReference == null && ref != null) {
        await (db.update(tx)..where((r) => r.id.equals(previous.id))).write(
          TransactionsCompanion(externalReference: Value(ref)),
        );
      }
      if (finalized || clearer || identified) {
        await CategoryPrompts(db).enqueue(previous.id, raw.receivedAt);
      }
      await evidence(previous.id, 'duplicate');
      return duplicate;
    }
    Transaction? original;
    if (ref != null &&
        account != null &&
        (p.status == 'reversed' || direction == 'refund')) {
      final originals =
          await (db.select(tx)..where(
                (r) =>
                    r.externalReference.equals(ref) &
                    r.accountId.equals(account!) &
                    r.amountPaise.equals(amount) &
                    r.direction.equals('expense') &
                    r.status.equals('posted') &
                    r.isExcluded.equals(false) &
                    r.occurredAt.isBetweenValues(
                      when.subtract(const Duration(days: 180)),
                      when.add(const Duration(days: 1)),
                    ),
              ))
              .get();
      if (originals.length == 1) {
        final refunded =
            await (db.select(tx)..where(
                  (r) =>
                      r.originalTransactionId.equals(originals.single.id) &
                      r.isExcluded.equals(false),
                ))
                .get();
        if (refunded.isEmpty) original = originals.single;
      }
    }
    if (original != null &&
        p.status == 'reversed' &&
        raw.source == 'sms' &&
        p.bank != null) {
      await (db.update(tx)..where((r) => r.id.equals(original!.id))).write(
        TransactionsCompanion(
          status: const Value('reversed'),
          isExcluded: const Value(true),
          needsReview: const Value(false),
          updatedAt: Value(now),
        ),
      );
      await evidence(original.id, 'reversed');
      return const SmsImportOutcome(imported: true);
    }
    final refund =
        direction == 'refund' &&
        original != null &&
        p.status == 'posted' &&
        !original.needsReview;
    final possibles = relevant
        .where(
          (t) =>
              t.status == 'posted' &&
              p.status == 'posted' &&
              !t.isExcluded &&
              (t.source != raw.source ||
                  matches.length > 1 ||
                  (!isStatement &&
                      t.occurredAt.difference(when).abs() <=
                          const Duration(seconds: 2))) &&
              (ref == null ||
                  t.externalReference == null ||
                  t.externalReference == ref) &&
              (sameDay(t) ||
                  t.occurredAt.difference(when).abs() <=
                      const Duration(minutes: 10)),
        )
        .toList();
    final possible = possibles.length == 1 ? possibles.single : null;
    if (possibles.isNotEmpty &&
        account != null &&
        !conflict &&
        p.reason == null) {
      reason = 'Possible duplicate';
    }
    final id = _uuid.v4();
    final category = refund
        ? original.categoryId
        : await _categorizer.categorize(p);
    final merchantId = await _findOrCreateMerchant(p.merchant);
    if (reason == 'Choose account') await links.offer(id, p);
    await evidence(id, reason == null ? 'parsed' : 'review');
    await db
        .into(tx)
        .insert(
          TransactionsCompanion.insert(
            id: id,
            accountId: account ?? 'cash-account',
            categoryId: Value(category),
            merchantId: Value(merchantId),
            smsRecordId: Value(evidenceId),
            amountPaise: amount,
            direction: direction,
            status: Value(p.status),
            source: Value(raw.source),
            description:
                p.merchant ??
                p.reason ??
                '${p.bank ?? (raw.source == 'gmail' ? 'Email' : raw.sender)} transaction',
            externalReference: Value(ref),
            dedupeKey: Value(p.fingerprint),
            reviewReason: Value(reason),
            possibleDuplicateId: Value(possible?.id),
            originalTransactionId: Value(refund ? original.id : null),
            needsReview: Value(reason != null),
            isExcluded: Value(p.status != 'posted'),
            occurredAt: when,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (!isStatement &&
        p.reason == null &&
        p.status == 'posted' &&
        direction == 'expense' &&
        raw.source != 'email') {
      await CategoryPrompts(db).enqueue(id, raw.receivedAt);
    }
    return SmsImportOutcome(imported: true, needsReview: reason != null);
  }

  String _canonical(String value) => PaymentIdentity.merchantKey(value);
  Future<void> merge(String id) => _database.transaction(() async {
    final db = _database;
    final row = await (db.select(
      db.transactions,
    )..where((r) => r.id.equals(id))).getSingle();
    final target = row.possibleDuplicateId;
    if (target == null || !row.needsReview || row.transferGroupId != null) {
      throw const FormatException('This match changed.');
    }
    final match = await (db.select(
      db.transactions,
    )..where((r) => r.id.equals(target))).getSingleOrNull();
    if (match == null ||
        match.amountPaise != row.amountPaise ||
        match.isExcluded ||
        match.status != 'posted' ||
        (match.direction != row.direction &&
            !(match.direction == 'transfer_out' &&
                row.direction == 'expense') &&
            !(match.direction == 'transfer_in' && row.direction == 'income')) ||
        (row.accountId != match.accountId &&
            row.reviewReason != 'Choose account' &&
            match.reviewReason != 'Choose account')) {
      throw const FormatException('Review this match again.');
    }
    if (match.needsReview &&
        match.reviewReason == 'Choose account' &&
        row.reviewReason != 'Choose account') {
      await (db.update(
        db.transactions,
      )..where((r) => r.id.equals(target))).write(
        TransactionsCompanion(
          accountId: Value(row.accountId),
          reviewReason: const Value('Check details'),
        ),
      );
    }
    if (match.externalReference == null && row.externalReference != null) {
      await (db.update(
        db.transactions,
      )..where((r) => r.id.equals(target))).write(
        TransactionsCompanion(externalReference: Value(row.externalReference)),
      );
    }
    await (db.update(
      db.smsRecords,
    )..where((r) => r.parsedTransactionId.equals(id))).write(
      SmsRecordsCompanion(
        parsedTransactionId: Value(target),
        parseStatus: const Value('duplicate'),
      ),
    );
    await (db.delete(db.transactions)..where((r) => r.id.equals(id))).go();
  });

  Stream<SmsImportOutcome> get liveImports =>
      _platform.liveMessages.asyncMap(processMessage);

  Future<void> approve(String transactionId) async {
    await (_database.update(_database.transactions)..where(
          (table) =>
              table.id.equals(transactionId) &
              table.status.equals('posted') &
              table.isExcluded.equals(false) &
              (table.reviewReason.isNull() |
                  table.reviewReason.equals('Choose account').not()),
        ))
        .write(
          TransactionsCompanion(
            needsReview: const Value(false),
            reviewReason: const Value(null),
            possibleDuplicateId: const Value(null),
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
        reviewReason: const Value(null),
        possibleDuplicateId: const Value(null),
        isExcluded: const Value(true),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<String> _newAccount(ParsedSmsTransaction parsed) async {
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
            type: Value(parsed.creditCard ? 'credit_card' : 'bank'),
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
    final canonical = PaymentIdentity.merchantKey(merchantName);
    if (canonical.isEmpty) return null;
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
}
