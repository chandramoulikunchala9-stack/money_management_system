import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/shared/providers/database_provider.dart';
import 'package:uuid/uuid.dart';

class TransferService {
  TransferService(this.db);
  final AppDatabase db;

  Future<void> create(
    String from,
    String to,
    int amount,
    DateTime occurredAt,
  ) async {
    if (from == to || amount <= 0) {
      throw const FormatException(
        'Choose distinct accounts and a positive amount.',
      );
    }
    final group = const Uuid().v4();
    final now = DateTime.now();
    await db.batch((batch) {
      batch.insertAll(db.transactions, [
        for (final outgoing in [true, false])
          TransactionsCompanion.insert(
            id: const Uuid().v4(),
            accountId: outgoing ? from : to,
            transferAccountId: Value(outgoing ? to : from),
            transferGroupId: Value(group),
            categoryId: const Value('transfer'),
            amountPaise: amount,
            direction: outgoing ? 'transfer_out' : 'transfer_in',
            source: const Value('transfer'),
            description: 'Account transfer',
            occurredAt: occurredAt,
            createdAt: now,
            updatedAt: now,
          ),
      ]);
    });
  }

  Future<void> settle(String id, String other) => db.transaction(() async {
    final entry = await (db.select(
      db.transactions,
    )..where((r) => r.id.equals(id))).getSingle();
    final accounts =
        await (db.select(db.accounts)..where(
              (r) =>
                  r.id.isIn([other, entry.accountId]) &
                  r.isArchived.equals(false),
            ))
            .get();
    if (accounts.length != 2 ||
        !entry.needsReview ||
        entry.transferGroupId != null ||
        entry.isExcluded ||
        entry.status != 'posted' ||
        !['expense', 'income'].contains(entry.direction)) {
      throw const FormatException('Check both accounts and payment status.');
    }
    final debit = entry.direction == 'expense';
    final peers =
        await (db.select(db.transactions)..where(
              (r) =>
                  r.accountId.equals(other) &
                  r.amountPaise.equals(entry.amountPaise) &
                  r.direction.equals(debit ? 'income' : 'expense') &
                  r.isExcluded.equals(false) &
                  r.status.equals('posted') &
                  r.occurredAt.isBetweenValues(
                    entry.occurredAt.subtract(const Duration(hours: 72)),
                    entry.occurredAt.add(const Duration(hours: 72)),
                  ),
            ))
            .get();
    if (peers.isNotEmpty) {
      throw const FormatException(
        'A matching amount exists. Use Match entries to choose it.',
      );
    }
    final partner = const Uuid().v4();
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: partner,
            accountId: other,
            amountPaise: entry.amountPaise,
            direction: debit ? 'income' : 'expense',
            description: entry.reviewReason ?? 'Transfer',
            source: const Value('counterpart'),
            occurredAt: entry.occurredAt,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
    await link(debit ? id : partner, debit ? partner : id);
  });

  Future<void> link(String debitId, String creditId) => db.transaction(
    () async {
      final entries = await (db.select(
        db.transactions,
      )..where((row) => row.id.isIn([debitId, creditId]))).get();
      final debit = entries.where((entry) => entry.id == debitId).firstOrNull;
      final credit = entries.where((entry) => entry.id == creditId).firstOrNull;
      if (debit == null ||
          credit == null ||
          debit.direction != 'expense' ||
          credit.direction != 'income' ||
          debit.accountId == credit.accountId ||
          debit.amountPaise != credit.amountPaise ||
          debit.occurredAt.difference(credit.occurredAt).abs() >
              const Duration(hours: 72) ||
          entries.any(
            (entry) =>
                entry.status != 'posted' ||
                entry.reviewReason == 'Choose account' ||
                entry.isExcluded ||
                entry.transferGroupId != null,
          )) {
        throw const FormatException(
          'Choose matching posted debit and credit entries from different accounts within three days.',
        );
      }
      final group = const Uuid().v4();
      for (final entry in entries) {
        final outgoing = entry.id == debitId;
        await (db.update(
          db.transactions,
        )..where((row) => row.id.equals(entry.id))).write(
          TransactionsCompanion(
            direction: Value(outgoing ? 'transfer_out' : 'transfer_in'),
            transferGroupId: Value(group),
            transferAccountId: Value(
              outgoing ? credit.accountId : debit.accountId,
            ),
            needsReview: const Value(false),
            reviewBeforeTransfer: Value(entry.needsReview),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
    },
  );

  Future<void> undo(String group) => db.transaction(() async {
    final entries = await (db.select(
      db.transactions,
    )..where((row) => row.transferGroupId.equals(group))).get();
    if (entries.isEmpty) return;
    if (entries.every((entry) => entry.source == 'transfer')) {
      await (db.delete(
        db.transactions,
      )..where((row) => row.transferGroupId.equals(group))).go();
      return;
    }
    for (final entry in entries) {
      if (entry.source == 'counterpart') {
        await (db.delete(
          db.transactions,
        )..where((r) => r.id.equals(entry.id))).go();
        continue;
      }
      await (db.update(
        db.transactions,
      )..where((row) => row.id.equals(entry.id))).write(
        TransactionsCompanion(
          direction: Value(
            entry.direction == 'transfer_out' ? 'expense' : 'income',
          ),
          needsReview: Value(entry.reviewBeforeTransfer),
          reviewBeforeTransfer: const Value(false),
          transferGroupId: const Value(null),
          transferAccountId: const Value(null),
          updatedAt: Value(DateTime.now()),
        ),
      );
    }
  });
}

final transferServiceProvider = Provider<TransferService>(
  (ref) => TransferService(ref.watch(databaseProvider)),
);
