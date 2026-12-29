import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/transactions/data/repositories/drift_transaction_repository.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/domain/repositories/transaction_repository.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>(
  (ref) => DriftTransactionRepository(ref.watch(databaseProvider)),
);

class TransactionFilterController extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => const TransactionFilter();

  void setSearch(String value) => state = state.copyWith(search: value);

  void setDirection(TransactionDirection? value) =>
      state = state.copyWith(direction: value, clearDirection: value == null);

  void reset() => state = const TransactionFilter();
}

final transactionFilterProvider =
    NotifierProvider<TransactionFilterController, TransactionFilter>(
      TransactionFilterController.new,
    );

final transactionsProvider = StreamProvider<List<LedgerTransaction>>((ref) {
  final filter = ref.watch(transactionFilterProvider);
  return ref.watch(transactionRepositoryProvider).watchAll(filter);
});

final transactionProvider = FutureProvider.autoDispose
    .family<LedgerTransaction?, String>((ref, id) async {
      final db = ref.watch(databaseProvider);
      final hold = ref.keepAlive();
      final updates = db.tableUpdates().listen((tables) {
        if (tables.any(
          (change) => const {
            'transactions',
            'accounts',
            'categories',
            'merchants',
          }.contains(change.table),
        )) {
          ref.invalidateSelf();
        }
      });
      ref.onDispose(updates.cancel);
      try {
        return await ref.watch(transactionRepositoryProvider).getById(id);
      } finally {
        hold.close();
      }
    });
