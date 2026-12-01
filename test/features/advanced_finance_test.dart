import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/analytics/data/repositories/drift_analytics_repository.dart';
import 'package:money_matters/features/planning/data/planning_repository.dart';
import 'package:money_matters/features/planning/data/recurring_repository.dart';
import 'package:money_matters/features/transactions/data/transfer_service.dart';

void main() {
  late AppDatabase db;
  final date = DateTime(2026, 12, 10);
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('card purchases and settlements change debt without double-counting spending', () async {
    final accounts = DriftAccountRepository(db);
    final card = await accounts.create(
      const AccountDraft(
        name: 'Card',
        type: AccountType.creditCard,
        creditLimitPaise: 100000,
      ),
    );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'purchase',
            accountId: card,
            direction: 'expense',
            description: 'Purchase',
            amountPaise: 5000,
            occurredAt: date,
            createdAt: date,
            updatedAt: date,
          ),
        );
    expect((await accounts.getById(card))!.balancePaise, -5000);
    await TransferService(db).create('cash-account', card, 5000, date);
    expect((await accounts.getById(card))!.balancePaise, 0);
    final summary = await DriftAnalyticsRepository(db)
        .watchSummary(start: DateTime(2026, 12), endExclusive: DateTime(2027))
        .first;
    expect(summary.expensePaise, 5000);
    expect(summary.incomePaise, 0);
  });

  test(
    'monthly budgets and savings goals persist and return progress',
    () async {
      final plans = PlanningRepository(db);
      await plans.saveBudget('expense-food', 10000, date);
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              id: 'meal',
              accountId: 'cash-account',
              direction: 'expense',
              description: 'Meal',
              amountPaise: 1250,
              categoryId: const Value('expense-food'),
              occurredAt: date,
              createdAt: date,
              updatedAt: date,
            ),
          );
      expect((await plans.watchBudgets(date).first).single.spent, 1250);
      await plans.saveGoal(name: 'Travel', target: 5000, saved: 5000);
      expect((await plans.watchGoals().first).single.isCompleted, isTrue);
    },
  );

  test(
    'three consistent charges suggest a recurring payment and can be tracked',
    () async {
      await db
          .into(db.merchants)
          .insert(
            MerchantsCompanion.insert(
              id: 'music',
              canonicalName: 'music',
              displayName: 'Music',
              createdAt: date,
            ),
          );
      for (final month in [9, 10, 11]) {
        await db
            .into(db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: 'music-$month',
                accountId: 'cash-account',
                direction: 'expense',
                description: 'Music',
                amountPaise: 29900,
                merchantId: const Value('music'),
                occurredAt: DateTime(2026, month, 10),
                createdAt: date,
                updatedAt: date,
              ),
            );
      }
      final recurring = RecurringRepository(db);
      final suggestion = (await recurring.watchSuggestions(date).first).single;
      expect(suggestion.frequency, 'Monthly');
      await recurring.decide(suggestion, track: true);
      expect((await recurring.watchSuggestions(date).first), isEmpty);
      expect((await recurring.watchTracked().first).single.name, 'Music');
    },
  );
}
