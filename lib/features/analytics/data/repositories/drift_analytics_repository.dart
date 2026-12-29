import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/domain/repositories/analytics_repository.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class DriftAnalyticsRepository implements AnalyticsRepository {
  DriftAnalyticsRepository(this._database);

  final AppDatabase _database;

  @override
  Stream<AnalyticsSummary> watchSummary({
    required DateTime start,
    required DateTime endExclusive,
  }) {
    final query =
        _database.select(_database.transactions).join([
            innerJoin(
              _database.accounts,
              _database.accounts.id.equalsExp(_database.transactions.accountId),
            ),
            leftOuterJoin(
              _database.categories,
              _database.categories.id.equalsExp(
                _database.transactions.categoryId,
              ),
            ),
            leftOuterJoin(
              _database.merchants,
              _database.merchants.id.equalsExp(
                _database.transactions.merchantId,
              ),
            ),
          ])
          ..where(
            _database.transactions.status.equals('posted') &
                _database.transactions.isExcluded.equals(false) &
                _database.transactions.needsReview.equals(false) &
                _database.transactions.occurredAt.isBiggerOrEqualValue(start) &
                _database.transactions.occurredAt.isSmallerThanValue(
                  endExclusive,
                ),
          )
          ..orderBy([OrderingTerm.desc(_database.transactions.occurredAt)]);

    return query.watch().map((rows) => _aggregate(rows, start, endExclusive));
  }

  AnalyticsSummary _aggregate(
    List<TypedResult> rows,
    DateTime start,
    DateTime endExclusive,
  ) {
    var income = 0;
    var expenses = 0;
    final categoryTotals = <String, CategorySpending>{};
    final dailyIncome = <DateTime, int>{};
    final dailyExpenses = <DateTime, int>{};
    final recent = <LedgerTransaction>[];

    for (final row in rows) {
      final transaction = row.readTable(_database.transactions);
      final account = row.readTable(_database.accounts);
      final category = row.readTableOrNull(_database.categories);
      final merchant = row.readTableOrNull(_database.merchants);
      final date = DateTime(
        transaction.occurredAt.year,
        transaction.occurredAt.month,
        transaction.occurredAt.day,
      );
      final direction = TransactionDirectionValue.fromValue(
        transaction.direction,
      );

      final adjustment =
          direction == TransactionDirection.refund &&
          transaction.originalTransactionId != null;
      if (direction == TransactionDirection.expense || adjustment) {
        final spent = adjustment
            ? -transaction.amountPaise
            : transaction.amountPaise;
        expenses += spent;
        dailyExpenses[date] = (dailyExpenses[date] ?? 0) + spent;
        final id = category?.id ?? 'uncategorized';
        final existing = categoryTotals[id];
        categoryTotals[id] = CategorySpending(
          categoryId: id,
          name: category?.name ?? 'Uncategorized',
          colorValue: category?.colorValue ?? 0xFF64748B,
          amountPaise: (existing?.amountPaise ?? 0) + spent,
        );
      } else if (direction == TransactionDirection.income ||
          direction == TransactionDirection.refund) {
        income += transaction.amountPaise;
        dailyIncome[date] = (dailyIncome[date] ?? 0) + transaction.amountPaise;
      }

      if (recent.length < 5) {
        recent.add(
          LedgerTransaction(
            id: transaction.id,
            accountId: transaction.accountId,
            accountName: account.name,
            categoryId: transaction.categoryId,
            categoryName: category?.name,
            categoryColorValue: category?.colorValue,
            merchantId: transaction.merchantId,
            merchantName: merchant?.displayName,
            amountPaise: transaction.amountPaise,
            direction: direction,
            status: transaction.status,
            source: transaction.source,
            description: transaction.description,
            note: transaction.note,
            externalReference: transaction.externalReference,
            isExcluded: transaction.isExcluded,
            needsReview: transaction.needsReview,
            occurredAt: transaction.occurredAt,
          ),
        );
      }
    }

    final points = <CashFlowPoint>[];
    final totalDays = endExclusive.difference(start).inDays;
    final step = totalDays > 62 ? 7 : 1;
    for (var offset = 0; offset < totalDays; offset += step) {
      final bucketStart = start.add(Duration(days: offset));
      var bucketIncome = 0;
      var bucketExpenses = 0;
      for (var day = 0; day < step && offset + day < totalDays; day++) {
        final date = bucketStart.add(Duration(days: day));
        bucketIncome += dailyIncome[date] ?? 0;
        bucketExpenses += dailyExpenses[date] ?? 0;
      }
      points.add(
        CashFlowPoint(
          date: bucketStart,
          incomePaise: bucketIncome,
          expensePaise: bucketExpenses,
        ),
      );
    }

    final categories =
        categoryTotals.values.where((row) => row.amountPaise != 0).toList()
          ..sort((a, b) => b.amountPaise.compareTo(a.amountPaise));
    return AnalyticsSummary(
      incomePaise: income,
      expensePaise: expenses,
      categories: categories,
      cashFlow: points,
      recentTransactions: recent,
    );
  }
}
