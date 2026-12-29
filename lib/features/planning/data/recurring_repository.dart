import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

typedef RecurringSuggestion = ({
  String id,
  Transaction last,
  String frequency,
  DateTime next,
});

class RecurringRepository {
  RecurringRepository(this.db);
  final AppDatabase db;

  Stream<List<RecurringTransaction>> watchTracked() {
    final plans = db.recurringTransactions;
    final tx = db.transactions;
    final latest = tx.occurredAt.max();
    final query =
        db.select(plans).join([
            leftOuterJoin(
              tx,
              tx.accountId.equalsExp(plans.accountId) &
                  tx.merchantId.equalsExp(plans.merchantId) &
                  tx.amountPaise.equalsExp(plans.expectedAmountPaise) &
                  tx.direction.equals('expense') &
                  tx.status.equals('posted') &
                  tx.needsReview.equals(false) &
                  tx.isExcluded.equals(false),
              useColumns: false,
            ),
          ])
          ..where(plans.isActive.equals(true))
          ..addColumns([latest])
          ..groupBy([plans.id]);
    return query.watch().map(
      (rows) =>
          rows.map((row) {
            final plan = row.readTable(plans);
            final last = row.read(latest);
            if (last == null) return plan;
            return plan.copyWith(
              lastSeenAt: Value(last),
              nextExpectedAt: Value(_next(last, plan.frequency == 'Weekly')),
            );
          }).toList()..sort(
            (a, b) => (a.nextExpectedAt?.millisecondsSinceEpoch ?? 0).compareTo(
              b.nextExpectedAt?.millisecondsSinceEpoch ?? 0,
            ),
          ),
    );
  }

  DateTime _next(DateTime date, bool weekly) => weekly
      ? DateTime(date.year, date.month, date.day + 7)
      : DateTime(
          date.year,
          date.month + 1,
          math.min(date.day, DateTime(date.year, date.month + 2, 0).day),
        );

  Stream<List<RecurringSuggestion>> watchSuggestions(DateTime now) {
    final entries = db.transactions;
    final tracked = db.recurringTransactions;
    final query =
        db.select(entries).join([
            leftOuterJoin(
              tracked,
              tracked.id.equalsExp(
                entries.accountId + const Constant(':') + entries.merchantId,
              ),
              useColumns: false,
            ),
          ])
          ..where(
            entries.merchantId.isNotNull() &
                entries.direction.equals('expense') &
                entries.status.equals('posted') &
                entries.needsReview.equals(false) &
                entries.isExcluded.equals(false) &
                entries.occurredAt.isBiggerOrEqualValue(
                  now.subtract(const Duration(days: 120)),
                ) &
                tracked.id.isNull(),
          )
          ..orderBy([OrderingTerm.desc(entries.occurredAt)]);
    return query.watch().map((rows) {
      final groups = <String, List<Transaction>>{};
      for (final row in rows) {
        final entry = row.readTable(entries);
        (groups['${entry.accountId}:${entry.merchantId}'] ??= []).add(entry);
      }
      final result = <RecurringSuggestion>[];
      for (final group in groups.entries) {
        if (group.value.length < 3) continue;
        final [latest, previous, earlier] = group.value.take(3).toList();
        if (latest.amountPaise != previous.amountPaise ||
            latest.amountPaise != earlier.amountPaise) {
          continue;
        }
        final gaps = [
          latest.occurredAt.difference(previous.occurredAt).inHours / 24,
          previous.occurredAt.difference(earlier.occurredAt).inHours / 24,
        ];
        final weekly = gaps.every((gap) => gap >= 6 && gap <= 8);
        final monthly = gaps.every((gap) => gap >= 25 && gap <= 35);
        if (!weekly && !monthly) continue;
        final date = latest.occurredAt;
        final next = _next(date, weekly);
        result.add((
          id: group.key,
          last: latest,
          frequency: weekly ? 'Weekly' : 'Monthly',
          next: next,
        ));
      }
      return result;
    });
  }

  Future<void> decide(
    RecurringSuggestion suggestion, {
    required bool track,
  }) async {
    final entry = suggestion.last;
    await db
        .into(db.recurringTransactions)
        .insertOnConflictUpdate(
          RecurringTransactionsCompanion.insert(
            id: suggestion.id,
            accountId: entry.accountId,
            categoryId: Value(entry.categoryId),
            merchantId: Value(entry.merchantId),
            name: entry.description,
            expectedAmountPaise: entry.amountPaise,
            direction: entry.direction,
            frequency: suggestion.frequency,
            lastSeenAt: Value(entry.occurredAt),
            nextExpectedAt: Value(suggestion.next),
            confidence: const Value(0.8),
            isActive: Value(track),
          ),
        );
  }

  Future<void> stopTracking(String id) async {
    await (db.update(db.recurringTransactions)
          ..where((row) => row.id.equals(id)))
        .write(const RecurringTransactionsCompanion(isActive: Value(false)));
  }
}

final recurringRepositoryProvider = Provider<RecurringRepository>(
  (ref) => RecurringRepository(ref.watch(databaseProvider)),
);
final trackedPaymentsProvider =
    StreamProvider.autoDispose<List<RecurringTransaction>>(
      (ref) => ref.watch(recurringRepositoryProvider).watchTracked(),
    );
final recurringSuggestionsProvider =
    StreamProvider.autoDispose<List<RecurringSuggestion>>(
      (ref) => ref
          .watch(recurringRepositoryProvider)
          .watchSuggestions(DateTime.now()),
    );
