import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/analytics/data/repositories/drift_analytics_repository.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/transactions/data/repositories/drift_transaction_repository.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

void main() {
  late AppDatabase database;
  late DriftTransactionRepository transactions;
  late DriftAnalyticsRepository analytics;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    transactions = DriftTransactionRepository(database);
    analytics = DriftAnalyticsRepository(database);
  });

  tearDown(() => database.close());

  test('aggregates only posted included cash flow', () async {
    final date = DateTime(2026, 12, 1, 9);
    Future<void> add({
      required int amount,
      required TransactionDirection direction,
      String status = 'posted',
      bool excluded = false,
      String? categoryId,
    }) async {
      await transactions.create(
        TransactionDraft(
          accountId: 'cash-account',
          amountPaise: amount,
          direction: direction,
          description: direction.label,
          status: status,
          isExcluded: excluded,
          categoryId: categoryId,
          occurredAt: date,
        ),
      );
    }

    await add(amount: 50000, direction: TransactionDirection.income);
    await add(
      amount: 10000,
      direction: TransactionDirection.expense,
      categoryId: 'expense-food',
    );
    await add(
      amount: 7000,
      direction: TransactionDirection.expense,
      excluded: true,
    );
    await add(
      amount: 9000,
      direction: TransactionDirection.expense,
      status: 'pending',
    );
    await add(amount: 20000, direction: TransactionDirection.transferOut);

    final summary = await analytics
        .watchSummary(start: DateTime(2026, 12), endExclusive: DateTime(2027))
        .first;

    expect(summary.incomePaise, 50000);
    expect(summary.expensePaise, 10000);
    expect(summary.netPaise, 40000);
    expect(summary.categories.single.name, 'Food & dining');
    expect(summary.categories.single.amountPaise, 10000);
  });

  test('date presets use closed display dates and exclusive query end', () {
    final week = DateRangeSelection.forPreset(
      DateRangePreset.week,
      now: DateTime(2026, 12, 3),
    );
    expect(week.start, DateTime(2026, 11, 30));
    expect(week.endExclusive, DateTime(2026, 12, 7));

    final custom = DateRangeSelection.custom(
      DateTime(2026, 11, 2),
      DateTime(2026, 11, 8),
    );
    expect(custom.endExclusive, DateTime(2026, 11, 9));
  });
}
