import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  test('seeds deterministic offline categories and AI defaults', () async {
    final categories = await database.select(database.categories).get();
    final ai = await database.select(database.aiSettings).getSingle();

    expect(categories, hasLength(14));
    expect(categories.any((item) => item.id == 'expense-food'), isTrue);
    expect(categories.any((item) => item.id == 'income-salary'), isTrue);
    expect(ai.cloudEnabled, isFalse);
    expect(ai.onDeviceEnabled, isTrue);
  });

  test('stores exact integer paise values', () async {
    final now = DateTime(2026, 12, 1, 9, 30);
    await database
        .into(database.accounts)
        .insert(
          AccountsCompanion.insert(
            id: 'cash',
            name: 'Cash',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'txn-1',
            accountId: 'cash',
            amountPaise: 125050,
            direction: 'expense',
            description: 'Exact amount test',
            occurredAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );

    final transaction = await database
        .select(database.transactions)
        .getSingle();
    expect(transaction.amountPaise, 125050);
  });

  test('sqlite native asset encrypts the database with its key', () {
    final temporaryDirectory = Directory.systemTemp.createTempSync(
      'money-matters-encryption-',
    );
    final file = File('${temporaryDirectory.path}/encrypted.sqlite');
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
      if (temporaryDirectory.existsSync()) temporaryDirectory.deleteSync();
    });
    const key =
        '000102030405060708090a0b0c0d0e0f'
        '101112131415161718191a1b1c1d1e1f';

    final encrypted = sqlite.sqlite3.open(file.path)
      ..execute("PRAGMA key = \"x'$key'\"")
      ..execute('CREATE TABLE proof (value TEXT NOT NULL)')
      ..execute("INSERT INTO proof VALUES ('private')");
    encrypted.close();

    final withoutKey = sqlite.sqlite3.open(file.path);
    expect(
      () => withoutKey.select('SELECT value FROM proof'),
      throwsA(isA<sqlite.SqliteException>()),
    );
    withoutKey.close();

    final withKey = sqlite.sqlite3.open(file.path)
      ..execute("PRAGMA key = \"x'$key'\"");
    expect(
      withKey.select('SELECT value FROM proof').single['value'],
      'private',
    );
    withKey.close();
  });
}
