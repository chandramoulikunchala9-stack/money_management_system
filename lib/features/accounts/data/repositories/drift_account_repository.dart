import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/accounts/domain/repositories/account_repository.dart';
import 'package:uuid/uuid.dart';

class DriftAccountRepository implements AccountRepository {
  DriftAccountRepository(this._database, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase _database;
  final Uuid _uuid;

  @override
  Stream<List<LedgerAccount>> watchAll({bool includeArchived = false}) {
    final accountQuery = _database.select(_database.accounts).join([
      leftOuterJoin(
        _database.transactions,
        _database.transactions.accountId.equalsExp(_database.accounts.id) &
            _database.transactions.isExcluded.equals(false) &
            _database.transactions.status.equals('posted'),
      ),
    ])..orderBy([OrderingTerm.asc(_database.accounts.name)]);
    if (!includeArchived) {
      accountQuery.where(_database.accounts.isArchived.equals(false));
    }

    return accountQuery.watch().map((rows) {
      final accountRows = <String, Account>{};
      final balances = <String, int>{};
      for (final result in rows) {
        final account = result.readTable(_database.accounts);
        final transaction = result.readTableOrNull(_database.transactions);
        accountRows.putIfAbsent(account.id, () => account);
        balances.putIfAbsent(account.id, () => account.openingBalancePaise);
        if (transaction != null) {
          balances[account.id] =
              balances[account.id]! +
              (transaction.amountPaise * _directionSign(transaction.direction));
        }
      }
      return [
        for (final account in accountRows.values)
          _map(account, balances[account.id]!),
      ];
    });
  }

  @override
  Future<LedgerAccount?> getById(String id) async {
    final query = _database.select(_database.accounts)
      ..where((table) => table.id.equals(id));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return _map(row, await _balanceFor(row.id, row.openingBalancePaise));
  }

  @override
  Future<String> create(AccountDraft draft) async {
    _validate(draft);
    final now = DateTime.now();
    final id = _uuid.v4();
    await _database
        .into(_database.accounts)
        .insert(
          AccountsCompanion.insert(
            id: id,
            name: draft.name.trim(),
            type: Value(draft.type.value),
            institution: Value(_clean(draft.institution)),
            maskedNumber: Value(_clean(draft.maskedNumber)),
            openingBalancePaise: Value(draft.openingBalancePaise),
            creditLimitPaise: Value(draft.creditLimitPaise),
            statementDay: Value(draft.statementDay),
            paymentDueDay: Value(draft.paymentDueDay),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  @override
  Future<void> update(String id, AccountDraft draft) async {
    _validate(draft);
    await (_database.update(
      _database.accounts,
    )..where((table) => table.id.equals(id))).write(
      AccountsCompanion(
        name: Value(draft.name.trim()),
        type: Value(draft.type.value),
        institution: Value(_clean(draft.institution)),
        maskedNumber: Value(_clean(draft.maskedNumber)),
        openingBalancePaise: Value(draft.openingBalancePaise),
        creditLimitPaise: Value(draft.creditLimitPaise),
        statementDay: Value(draft.statementDay),
        paymentDueDay: Value(draft.paymentDueDay),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> setArchived(String id, {required bool archived}) async {
    await (_database.update(
      _database.accounts,
    )..where((table) => table.id.equals(id))).write(
      AccountsCompanion(
        isArchived: Value(archived),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> _balanceFor(String accountId, int openingBalance) async {
    final rows =
        await (_database.select(_database.transactions)..where(
              (table) =>
                  table.accountId.equals(accountId) &
                  table.isExcluded.equals(false) &
                  table.status.equals('posted'),
            ))
            .get();
    return rows.fold<int>(openingBalance, (balance, row) {
      return balance + (row.amountPaise * _directionSign(row.direction));
    });
  }

  int _directionSign(String direction) => switch (direction) {
    'income' || 'refund' || 'transfer_in' => 1,
    'expense' || 'transfer_out' => -1,
    _ => 0,
  };

  LedgerAccount _map(Account row, int balance) => LedgerAccount(
    id: row.id,
    name: row.name,
    type: AccountTypeValue.fromValue(row.type),
    institution: row.institution,
    maskedNumber: row.maskedNumber,
    currencyCode: row.currencyCode,
    openingBalancePaise: row.openingBalancePaise,
    balancePaise: balance,
    creditLimitPaise: row.creditLimitPaise,
    statementDay: row.statementDay,
    paymentDueDay: row.paymentDueDay,
    isArchived: row.isArchived,
  );

  void _validate(AccountDraft draft) {
    if (draft.name.trim().isEmpty) {
      throw const FormatException('Account name is required.');
    }
    if (draft.type == AccountType.creditCard &&
        (draft.creditLimitPaise ?? 0) <= 0) {
      throw const FormatException('Enter a credit limit greater than zero.');
    }
  }

  String? _clean(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
