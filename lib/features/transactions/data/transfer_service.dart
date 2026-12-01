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
          debit.occurredAt.difference(credit.occurredAt).inHours.abs() > 72 ||
          entries.any(
            (entry) =>
                entry.status != 'posted' ||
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
      await (db.update(
        db.transactions,
      )..where((row) => row.id.equals(entry.id))).write(
        TransactionsCompanion(
          direction: Value(
            entry.direction == 'transfer_out' ? 'expense' : 'income',
          ),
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
