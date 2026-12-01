import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/transactions/data/repositories/drift_transaction_repository.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

void main() {
  late AppDatabase database;
  late DriftAccountRepository accounts;
  late DriftTransactionRepository transactions;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    accounts = DriftAccountRepository(database);
    transactions = DriftTransactionRepository(database);
  });

  tearDown(() => database.close());

  test(
    'account balance reacts to posted and included ledger entries',
    () async {
      final accountId = await accounts.create(
        const AccountDraft(
          name: 'Everyday account',
          type: AccountType.bank,
          openingBalancePaise: 100000,
        ),
      );
      final now = DateTime(2026, 12, 1, 10);

      await transactions.create(
        TransactionDraft(
          accountId: accountId,
          amountPaise: 2500,
          direction: TransactionDirection.expense,
          description: 'Breakfast',
          occurredAt: now,
        ),
      );
      await transactions.create(
        TransactionDraft(
          accountId: accountId,
          amountPaise: 1000,
          direction: TransactionDirection.expense,
          description: 'Excluded test',
          occurredAt: now,
          isExcluded: true,
        ),
      );
      await transactions.create(
        TransactionDraft(
          accountId: accountId,
          amountPaise: 50000,
          direction: TransactionDirection.income,
          description: 'Pending test',
          occurredAt: now,
          status: 'pending',
        ),
      );
      await transactions.create(
        TransactionDraft(
          accountId: accountId,
          amountPaise: 10000,
          direction: TransactionDirection.income,
          description: 'Refunded deposit',
          occurredAt: now,
        ),
      );

      final account = (await accounts.watchAll().first).firstWhere(
        (item) => item.id == accountId,
      );
      expect(account.balancePaise, 107500);
    },
  );

  test(
    'transaction repository creates, filters, updates, and deletes',
    () async {
      final accountId = await accounts.create(
        const AccountDraft(name: 'Wallet', type: AccountType.wallet),
      );
      final transactionId = await transactions.create(
        TransactionDraft(
          accountId: accountId,
          amountPaise: 4599,
          direction: TransactionDirection.expense,
          description: 'Metro card',
          categoryId: 'expense-transport',
          occurredAt: DateTime(2026, 12, 1),
        ),
      );

      final filtered = await transactions
          .watchAll(const TransactionFilter(search: 'Metro'))
          .first;
      expect(filtered, hasLength(1));
      expect(filtered.single.amountPaise, 4599);
      expect(filtered.single.categoryName, 'Transport');

      await transactions.update(
        transactionId,
        TransactionDraft(
          accountId: accountId,
          amountPaise: 5000,
          direction: TransactionDirection.expense,
          description: 'Metro recharge',
          categoryId: 'expense-transport',
          occurredAt: DateTime(2026, 12, 1),
        ),
      );
      expect((await transactions.getById(transactionId))!.amountPaise, 5000);

      await transactions.delete(transactionId);
      expect(await transactions.getById(transactionId), isNull);
    },
  );
}
