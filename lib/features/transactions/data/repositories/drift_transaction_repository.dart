import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/domain/repositories/transaction_repository.dart';
import 'package:uuid/uuid.dart';

class DriftTransactionRepository implements TransactionRepository {
  DriftTransactionRepository(this._database, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase _database;
  final Uuid _uuid;

  @override
  Stream<List<LedgerTransaction>> watchAll(TransactionFilter filter) {
    final query = _joinedQuery(filter: filter)
      ..orderBy([OrderingTerm.desc(_database.transactions.occurredAt)]);
    return query.watch().map((rows) => rows.map(_mapRow).toList());
  }

  @override
  Future<LedgerTransaction?> getById(String id) async {
    final query = _joinedQuery(id: id);
    final rows = await query.get();
    return rows.isEmpty ? null : _mapRow(rows.first);
  }

  @override
  Future<String> create(TransactionDraft draft) async {
    _validate(draft);
    final now = DateTime.now();
    final id = _uuid.v4();
    await _database
        .into(_database.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: id,
            accountId: draft.accountId,
            categoryId: Value(draft.categoryId),
            amountPaise: draft.amountPaise,
            direction: draft.direction.value,
            status: Value(draft.status),
            description: draft.description.trim(),
            note: Value(_clean(draft.note)),
            isExcluded: Value(draft.isExcluded),
            occurredAt: draft.occurredAt,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  @override
  Future<void> update(String id, TransactionDraft draft) =>
      _database.transaction(() async {
        _validate(draft);
        final before = await getById(id);
        if (before == null || before.transferGroupId != null) {
          throw const FormatException('This entry is unavailable for editing.');
        }
        await (_database.update(_database.transactions)..where(
              (table) => table.id.equals(id) & table.transferGroupId.isNull(),
            ))
            .write(
              TransactionsCompanion(
                accountId: Value(draft.accountId),
                categoryId: Value(draft.categoryId),
                amountPaise: Value(draft.amountPaise),
                direction: Value(draft.direction.value),
                status: Value(draft.status),
                description: Value(draft.description.trim()),
                note: Value(_clean(draft.note)),
                isExcluded: Value(draft.isExcluded),
                needsReview: const Value(false),
                possibleDuplicateId: const Value(null),
                reviewReason: const Value(null),
                occurredAt: Value(draft.occurredAt),
                updatedAt: Value(DateTime.now()),
              ),
            );
        await (_database.delete(
          _database.syncState,
        )..where((r) => r.key.equals('category:$id'))).go();
        if (before.merchantId != null &&
            before.merchantName != null &&
            draft.categoryId != null &&
            before.categoryId != draft.categoryId) {
          final settings = await _database
              .select(_database.aiSettings)
              .getSingle();
          if (settings.onDeviceEnabled) {
            await _database
                .into(_database.merchantRules)
                .insertOnConflictUpdate(
                  MerchantRulesCompanion.insert(
                    id: before.merchantId!,
                    pattern: before.merchantName!,
                    categoryId: draft.categoryId!,
                    merchantId: Value(before.merchantId),
                    matchType: Value(
                      draft.direction == TransactionDirection.expense
                          ? 'chosen'
                          : 'learned',
                    ),
                  ),
                );
          }
        }
      });

  @override
  Future<void> delete(String id) async {
    await (_database.delete(_database.transactions)..where(
          (table) => table.id.equals(id) & table.transferGroupId.isNull(),
        ))
        .go();
  }

  JoinedSelectStatement<HasResultSet, dynamic> _joinedQuery({
    String? id,
    TransactionFilter? filter,
  }) {
    final query = _database.select(_database.transactions).join([
      innerJoin(
        _database.accounts,
        _database.accounts.id.equalsExp(_database.transactions.accountId),
      ),
      leftOuterJoin(
        _database.categories,
        _database.categories.id.equalsExp(_database.transactions.categoryId),
      ),
      leftOuterJoin(
        _database.merchants,
        _database.merchants.id.equalsExp(_database.transactions.merchantId),
      ),
    ]);

    if (id != null) {
      query.where(_database.transactions.id.equals(id));
    }
    if (filter != null) {
      if (filter.search.trim().isNotEmpty) {
        final pattern = '%${filter.search.trim()}%';
        query.where(
          _database.transactions.description.like(pattern) |
              _database.transactions.note.like(pattern),
        );
      }
      if (filter.direction != null) {
        query.where(
          _database.transactions.direction.equals(filter.direction!.value),
        );
      }
      if (filter.accountId != null) {
        query.where(_database.transactions.accountId.equals(filter.accountId!));
      }
      if (filter.categoryId != null) {
        query.where(
          _database.transactions.categoryId.equals(filter.categoryId!),
        );
      }
      if (filter.start != null) {
        query.where(
          _database.transactions.occurredAt.isBiggerOrEqualValue(filter.start!),
        );
      }
      if (filter.end != null) {
        query.where(
          _database.transactions.occurredAt.isSmallerOrEqualValue(filter.end!),
        );
      }
      if (filter.needsReview != null) {
        query.where(
          _database.transactions.needsReview.equals(filter.needsReview!),
        );
      }
    }
    return query;
  }

  LedgerTransaction _mapRow(TypedResult row) {
    final transaction = row.readTable(_database.transactions);
    final account = row.readTable(_database.accounts);
    final category = row.readTableOrNull(_database.categories);
    final merchant = row.readTableOrNull(_database.merchants);
    return LedgerTransaction(
      id: transaction.id,
      accountId: transaction.accountId,
      accountName:
          transaction.needsReview &&
              transaction.reviewReason == 'Choose account'
          ? 'Unassigned'
          : account.name,
      categoryId: transaction.categoryId,
      categoryName: category?.name,
      categoryColorValue: category?.colorValue,
      merchantId: transaction.merchantId,
      merchantName: merchant?.displayName,
      reviewReason: transaction.reviewReason,
      possibleDuplicateId: transaction.possibleDuplicateId,
      transferAccountId: transaction.transferAccountId,
      transferGroupId: transaction.transferGroupId,
      amountPaise: transaction.amountPaise,
      direction: TransactionDirectionValue.fromValue(transaction.direction),
      status: transaction.status,
      source: transaction.source,
      description: transaction.description,
      note: transaction.note,
      externalReference: transaction.externalReference,
      isExcluded: transaction.isExcluded,
      needsReview: transaction.needsReview,
      occurredAt: transaction.occurredAt,
    );
  }

  void _validate(TransactionDraft draft) {
    if (draft.amountPaise <= 0) {
      throw const FormatException('Enter an amount greater than zero.');
    }
    if (draft.description.trim().length > 240) {
      throw const FormatException('Use up to 240 characters.');
    }
    if (draft.description.trim().isEmpty) {
      throw const FormatException('Description is required.');
    }
  }

  String? _clean(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
