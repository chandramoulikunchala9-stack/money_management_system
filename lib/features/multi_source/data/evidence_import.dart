import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:money_matters/core/database/app_database.dart';
import '../domain/payment_evidence.dart';

class EvidenceImport {
  EvidenceImport(this.db);
  final AppDatabase db;

  /// Returns false when a possible duplicate requires manual reconciliation.
  Future<bool> save(PaymentEvidence item, String accountId) => db.transaction(() async {
    if (accountId.isEmpty || item.amountPaise <= 0) {
      throw const FormatException('Choose an account and positive amount.');
    }
    final direction = item.direction == PaymentDirection.debit ? 'expense' : 'income';
    final table = db.transactions;
    final rows = await (db.select(table)..where((t) =>
      t.accountId.equals(accountId) & t.amountPaise.equals(item.amountPaise))).get();
    for (final row in rows) {
      final credit = ['income', 'refund', 'transfer_in'].contains(row.direction);
      if (credit != (item.direction == PaymentDirection.credit)) continue;
      final reference = item.reference?.trim().toUpperCase();
      if (reference != null && reference.isNotEmpty &&
          reference == row.externalReference?.trim().toUpperCase()) return false;
      // Statement dates may have no time component; err on the side of review.
      if (row.occurredAt.difference(item.observedAt).abs() <= const Duration(days: 1)) return false;
    }
    final key = sha256.convert(utf8.encode(jsonEncode([
      accountId, direction, item.amountPaise, item.reference,
      item.observedAt.millisecondsSinceEpoch,
    ]))).toString();
    final now = DateTime.now();
    await db.into(table).insert(TransactionsCompanion.insert(
      id: const Uuid().v4(), accountId: accountId,
      amountPaise: item.amountPaise, direction: direction,
      source: Value(item.source), externalReference: Value(item.reference),
      dedupeKey: Value(key), description: 'Imported payment',
      occurredAt: item.observedAt, createdAt: now, updatedAt: now,
    ));
    return true;
  });
}
