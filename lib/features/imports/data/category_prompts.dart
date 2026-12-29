import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/payment_identity.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

final categoryPromptsProvider = StreamProvider.autoDispose(
  (ref) => CategoryPrompts(ref.watch(databaseProvider)).pending().watch(),
);
final promptPreferenceProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.appSettings)
        ..where((s) => s.key.equals(CategoryPrompts.preference)))
      .watchSingleOrNull()
      .map((s) => s?.value != 'off');
});

class CategoryPrompts {
  CategoryPrompts(this.db);
  final AppDatabase db;
  static const preference = 'ask_category';
  static const _prefix = 'category:';
  static String _key(String id) => '$_prefix$id';

  Future<void> enable(bool value) => db.transaction(() async {
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: preference,
            value: value ? 'on' : 'off',
            updatedAt: DateTime.now(),
          ),
        );
    if (!value) {
      await (db.delete(
        db.syncState,
      )..where((s) => s.key.like('$_prefix%'))).go();
    }
  });

  // A durable prompt is separate from the transaction's posting/review status.
  // Use one key per payment, grouped by merchant in the UI.
  Future<void> enqueue(String id, DateTime received) async {
    final age = DateTime.now().difference(received);
    if (age > const Duration(hours: 1) || age < const Duration(minutes: -5)) {
      return;
    }
    final t = await (db.select(
      db.transactions,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (t == null ||
        t.merchantId == null ||
        t.direction != 'expense' ||
        t.isExcluded ||
        t.status != 'posted' ||
        t.transferGroupId != null ||
        t.possibleDuplicateId != null ||
        (t.needsReview &&
            t.reviewReason != 'Choose account' &&
            t.reviewReason != 'Check details')) {
      return;
    }
    final pref = await (db.select(
      db.appSettings,
    )..where((s) => s.key.equals(preference))).getSingleOrNull();
    if (pref?.value == 'off') return;
    final ai = await db.select(db.aiSettings).getSingle();
    final saved =
        await (db.select(db.merchantRules)..where(
              (r) =>
                  r.merchantId.equals(t.merchantId!) &
                  r.isActive.equals(true) &
                  r.matchType.isIn(['learned', 'chosen', 'exact']),
            ))
            .get();
    if (ai.onDeviceEnabled &&
        saved.any(
          (r) =>
              r.categoryId == t.categoryId &&
              PaymentIdentity.merchantKey(r.pattern) ==
                  PaymentIdentity.merchantKey(t.description),
        )) {
      return;
    }
    await db
        .into(db.syncState)
        .insertOnConflictUpdate(
          SyncStateCompanion.insert(
            key: _key(id),
            value: Value(t.merchantId),
            checkpointAt: Value(received),
          ),
        );
  }

  Selectable<Transaction> pending() => db
      .customSelect(
        '''
    SELECT t.* FROM transactions t JOIN sync_state s ON s.key='category:' || t.id AND s.value=t.merchant_id
    WHERE t.status='posted' AND t.direction='expense' AND t.is_excluded=0 AND t.transfer_group_id IS NULL
      AND t.possible_duplicate_id IS NULL
      AND (t.needs_review=0 OR t.review_reason IN ('Choose account','Check details'))
      AND NOT EXISTS (SELECT 1 FROM app_settings WHERE key='ask_category' AND value='off')
    ORDER BY s.checkpoint_at ASC, t.id
    ''',
        readsFrom: {db.transactions, db.syncState, db.appSettings},
      )
      .map((r) => db.transactions.map(r.data));

  Future<void> skip(String id) =>
      (db.delete(db.syncState)..where((r) => r.key.equals(_key(id)))).go();

  Future<void> choose(
    String id,
    String category, {
    bool remember = true,
  }) => db.transaction(() async {
    final rows = await pending().get();
    final current = rows.where((r) => r.id == id).firstOrNull;
    final selected =
        await (db.select(db.categories)
              ..where((r) => r.kind.equals('expense') & r.id.equals(category)))
            .getSingleOrNull();
    if (current == null || selected == null) {
      throw const FormatException('This payment changed. Check Activity.');
    }
    final settings = await db.select(db.aiSettings).getSingle();
    final save = remember && settings.onDeviceEnabled;
    final ids = [
      for (final t in rows)
        if (t.id == id || (save && t.merchantId == current.merchantId)) t.id,
    ];
    if (save) {
      await db
          .into(db.merchantRules)
          .insertOnConflictUpdate(
            MerchantRulesCompanion.insert(
              id: current.merchantId!,
              merchantId: Value(current.merchantId),
              pattern: current.description,
              categoryId: category,
              matchType: const Value('chosen'),
              priority: const Value(100),
              isActive: const Value(true),
            ),
          );
    }
    await (db.update(db.transactions)..where((t) => t.id.isIn(ids))).write(
      TransactionsCompanion(
        categoryId: Value(category),
        updatedAt: Value(DateTime.now()),
      ),
    );
    await (db.delete(
      db.syncState,
    )..where((r) => r.key.isIn(ids.map(_key)))).go();
  });
}
