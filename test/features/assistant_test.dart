import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/analytics/data/repositories/drift_analytics_repository.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/assistant/data/finance_assistant.dart';
import 'package:money_matters/features/planning/data/planning_repository.dart';
import 'package:money_matters/features/planning/data/recurring_repository.dart';

void main() {
  test('assistant reports exact totals without including ledger rows in cloud data', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final date = DateTime(2026, 12, 1);
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'private-id',
            accountId: 'cash-account',
            amountPaise: 12345,
            description: 'Private entry',
            direction: 'expense',
            occurredAt: date,
            createdAt: date,
            updatedAt: date,
          ),
        );
    final assistant = FinanceAssistant(
      DriftAnalyticsRepository(db),
      PlanningRepository(db),
      RecurringRepository(db),
      db,
    );
    final answer = await assistant.answer(
      'Spending summary',
      DateRangeSelection.custom(date, date),
    );
    expect(answer.aggregates['expense_paise'], 12345);
    expect(answer.aggregates.toString(), isNot(contains('Private entry')));
    expect(answer.text, contains('123.45'));
    expect(
      (await assistant.answer(
        'Can you see my SMS messages?',
        DateRangeSelection.custom(date, date),
      )).aggregates,
      isEmpty,
    );
  });
}
