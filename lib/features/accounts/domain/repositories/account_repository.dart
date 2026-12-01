import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';

abstract interface class AccountRepository {
  Stream<List<LedgerAccount>> watchAll({bool includeArchived = false});
  Future<LedgerAccount?> getById(String id);
  Future<String> create(AccountDraft draft);
  Future<void> update(String id, AccountDraft draft);
  Future<void> setArchived(String id, {required bool archived});
}
