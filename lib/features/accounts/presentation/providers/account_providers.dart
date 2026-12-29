import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/accounts/domain/repositories/account_repository.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => DriftAccountRepository(ref.watch(databaseProvider)),
);

final accountsProvider = StreamProvider<List<LedgerAccount>>(
  (ref) => ref.watch(accountRepositoryProvider).watchAll(),
);

final accountProvider = FutureProvider.autoDispose
    .family<LedgerAccount?, String>((ref, id) async {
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
        return await ref.watch(accountRepositoryProvider).getById(id);
      } finally {
        hold.close();
      }
    });
