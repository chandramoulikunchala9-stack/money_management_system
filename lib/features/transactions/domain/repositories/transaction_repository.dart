import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

abstract interface class TransactionRepository {
  Stream<List<LedgerTransaction>> watchAll(TransactionFilter filter);
  Future<LedgerTransaction?> getById(String id);
  Future<String> create(TransactionDraft draft);
  Future<void> update(String id, TransactionDraft draft);
  Future<void> delete(String id);
}
