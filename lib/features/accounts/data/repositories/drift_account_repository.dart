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
    final clause = includeArchived ? '' : 'WHERE a.is_archived = 0';
    return _balanceQuery(clause)
        .watch()
        .map((rows) => rows.map(_mapBalance).toList());
  }

  @override
  Future<LedgerAccount?> getById(String id) async {
    final row = await _balanceQuery('WHERE a.id = ?', [
      Variable.withString(id),
    ]).getSingleOrNull();
    return row == null ? null : _mapBalance(row);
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

  Selectable<QueryRow> _balanceQuery(
    String where, [
    List<Variable> variables = const [],
  ]) => _database.customSelect(
    '''
        SELECT a.*, a.opening_balance_paise + COALESCE(SUM(
          CASE
            WHEN t.direction IN ('income', 'refund', 'transfer_in') THEN t.amount_paise
            WHEN t.direction IN ('expense', 'transfer_out') THEN -t.amount_paise
            ELSE 0
          END
        ), 0) AS balance_paise
        FROM accounts a
        LEFT JOIN transactions t ON t.account_id = a.id
          AND t.status = 'posted' AND t.is_excluded = 0 AND t.needs_review = 0
        $where
        GROUP BY a.id
        ORDER BY a.name
        ''',
    variables: variables,
    readsFrom: {_database.accounts, _database.transactions},
  );

  LedgerAccount _mapBalance(QueryRow row) =>
      _map(_database.accounts.map(row.data), row.read<int>('balance_paise'));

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
    for (final day in [draft.statementDay, draft.paymentDueDay]) {
      if (day != null && (day < 1 || day > 31)) {
        throw const FormatException('Enter a billing day between 1 and 31.');
      }
    }
  }

  String? _clean(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
