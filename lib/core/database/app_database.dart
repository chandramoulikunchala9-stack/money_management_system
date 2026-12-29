import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:money_matters/core/constants/app_constants.dart';
import 'package:money_matters/core/database/tables/schema.dart';
import 'package:money_matters/core/security/database_key_service.dart';
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Merchants,
    MerchantRules,
    SmsRecords,
    Transactions,
    Budgets,
    RecurringTransactions,
    SavingsGoals,
    Tags,
    TransactionTags,
    AiSettings,
    AppSettings,
    SyncState,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => AppConstants.databaseSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _createIndexes();
      await _seedDefaults();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await transaction(() async {
          await m.addColumn(smsRecords, smsRecords.source);
          await m.addColumn(transactions, transactions.reviewReason);
          await m.addColumn(transactions, transactions.possibleDuplicateId);
          await m.addColumn(transactions, transactions.reviewBeforeTransfer);
          await _createIndexes();
        });
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS evidence_transaction_idx ON sms_records (parsed_transaction_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS match_amount_idx ON transactions (amount_paise, occurred_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS match_ref_idx ON transactions (external_reference)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS transactions_occurred_at_idx '
      'ON transactions (occurred_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS transactions_account_idx '
      'ON transactions (account_id, occurred_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS transactions_category_idx '
      'ON transactions (category_id, occurred_at DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS sms_received_at_idx '
      'ON sms_records (received_at DESC)',
    );
  }

  Future<void> _seedDefaults() async {
    await batch((batch) {
      batch.insertAll(categories, _defaultCategories);
      final now = DateTime.now();
      batch.insert(
        accounts,
        AccountsCompanion.insert(
          id: 'cash-account',
          name: 'Cash',
          type: const Value('cash'),
          createdAt: now,
          updatedAt: now,
        ),
      );
      batch.insert(
        aiSettings,
        const AiSettingsCompanion(
          id: Value(1),
          provider: Value('none'),
          cloudEnabled: Value(false),
          onDeviceEnabled: Value(true),
        ),
      );
    });
  }

  static List<CategoriesCompanion> get _defaultCategories => const [
    CategoriesCompanion(
      id: Value('expense-food'),
      name: Value('Food & dining'),
      kind: Value('expense'),
      iconName: Value('restaurant'),
      colorValue: Value(0xFFEF4444),
      isSystem: Value(true),
      sortOrder: Value(10),
    ),
    CategoriesCompanion(
      id: Value('expense-groceries'),
      name: Value('Groceries'),
      kind: Value('expense'),
      iconName: Value('shopping_basket'),
      colorValue: Value(0xFFF97316),
      isSystem: Value(true),
      sortOrder: Value(20),
    ),
    CategoriesCompanion(
      id: Value('expense-transport'),
      name: Value('Transport'),
      kind: Value('expense'),
      iconName: Value('directions_car'),
      colorValue: Value(0xFF0EA5E9),
      isSystem: Value(true),
      sortOrder: Value(30),
    ),
    CategoriesCompanion(
      id: Value('expense-shopping'),
      name: Value('Shopping'),
      kind: Value('expense'),
      iconName: Value('shopping_bag'),
      colorValue: Value(0xFF8B5CF6),
      isSystem: Value(true),
      sortOrder: Value(40),
    ),
    CategoriesCompanion(
      id: Value('expense-bills'),
      name: Value('Bills & utilities'),
      kind: Value('expense'),
      iconName: Value('receipt'),
      colorValue: Value(0xFFEAB308),
      isSystem: Value(true),
      sortOrder: Value(50),
    ),
    CategoriesCompanion(
      id: Value('expense-health'),
      name: Value('Health'),
      kind: Value('expense'),
      iconName: Value('medical_services'),
      colorValue: Value(0xFFEC4899),
      isSystem: Value(true),
      sortOrder: Value(60),
    ),
    CategoriesCompanion(
      id: Value('expense-housing'),
      name: Value('Housing'),
      kind: Value('expense'),
      iconName: Value('home'),
      colorValue: Value(0xFF6366F1),
      isSystem: Value(true),
      sortOrder: Value(70),
    ),
    CategoriesCompanion(
      id: Value('expense-other'),
      name: Value('Other expense'),
      kind: Value('expense'),
      iconName: Value('more_horiz'),
      colorValue: Value(0xFF64748B),
      isSystem: Value(true),
      sortOrder: Value(90),
    ),
    CategoriesCompanion(
      id: Value('income-salary'),
      name: Value('Salary'),
      kind: Value('income'),
      iconName: Value('payments'),
      colorValue: Value(0xFF10B981),
      isSystem: Value(true),
      sortOrder: Value(110),
    ),
    CategoriesCompanion(
      id: Value('income-business'),
      name: Value('Business'),
      kind: Value('income'),
      iconName: Value('business_center'),
      colorValue: Value(0xFF059669),
      isSystem: Value(true),
      sortOrder: Value(120),
    ),
    CategoriesCompanion(
      id: Value('income-interest'),
      name: Value('Interest'),
      kind: Value('income'),
      iconName: Value('percent'),
      colorValue: Value(0xFF14B8A6),
      isSystem: Value(true),
      sortOrder: Value(130),
    ),
    CategoriesCompanion(
      id: Value('income-refund'),
      name: Value('Refund'),
      kind: Value('income'),
      iconName: Value('undo'),
      colorValue: Value(0xFF2DD4BF),
      isSystem: Value(true),
      sortOrder: Value(140),
    ),
    CategoriesCompanion(
      id: Value('income-other'),
      name: Value('Other income'),
      kind: Value('income'),
      iconName: Value('add_circle'),
      colorValue: Value(0xFF22C55E),
      isSystem: Value(true),
      sortOrder: Value(150),
    ),
    CategoriesCompanion(
      id: Value('transfer'),
      name: Value('Transfer'),
      kind: Value('transfer'),
      iconName: Value('swap_horiz'),
      colorValue: Value(0xFF64748B),
      isSystem: Value(true),
      sortOrder: Value(200),
    ),
  ];
}

Future<AppDatabase> openAppDatabase({DatabaseKeyService? keyService}) async {
  final supportDirectory = await getApplicationSupportDirectory();
  final file = File(
    '${supportDirectory.path}/${AppConstants.databaseFileName}',
  );
  final encryptionKey = await (keyService ?? DatabaseKeyService())
      .loadOrCreateHexKey(databaseExists: await file.exists());

  final database = AppDatabase(
    NativeDatabase.createInBackground(
      file,
      setup: (database) {
        database.execute("PRAGMA key = \"x'$encryptionKey'\"");
        database.execute('PRAGMA busy_timeout = 5000');
        database.execute('PRAGMA journal_mode = WAL');
        database.execute('PRAGMA foreign_keys = ON');
      },
    ),
  );
  try {
    await database.customSelect('SELECT name FROM sqlite_master LIMIT 1').get();
    return database;
  } on Object {
    await database.close();
    rethrow;
  }
}
