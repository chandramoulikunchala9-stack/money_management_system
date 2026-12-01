import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/data_management/data/portable_backup.dart';
import 'package:money_matters/features/data_management/data/transaction_files.dart';

void main() {
  test('backup restores the ledger across databases and wrong passwords preserve existing data', () async {
    final source = AppDatabase(NativeDatabase.memory());
    final destination = AppDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    addTearDown(destination.close);
    await TransactionFiles(source).importCsv(
      Uint8List.fromList(
        utf8.encode(
          'date,direction,amount_paise,description\n2026-12-01,expense,1050,Backup entry',
        ),
      ),
    );
    final backup = await PortableBackup(source)
        .export('test backup passphrase');
    expect(utf8.decode(backup), isNot(contains('Backup entry')));
    await PortableBackup(destination).restore(backup, 'test backup passphrase');
    expect(
      (await destination.select(destination.transactions).getSingle())
          .amountPaise,
      1050,
    );
    await expectLater(
      PortableBackup(destination).restore(backup, 'incorrect passphrase'),
      throwsFormatException,
    );
    expect(
      (await destination.select(destination.transactions).getSingle())
          .description,
      'Backup entry',
    );
  });

  test('CSV round trip escapes spreadsheet formulas, preserves paise and skips duplicate IDs', () async {
    final source = AppDatabase(NativeDatabase.memory());
    final destination = AppDatabase(NativeDatabase.memory());
    addTearDown(source.close);
    addTearDown(destination.close);
    final date = DateTime(2026, 12, 1);
    await source
        .into(source.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'expense-1',
            accountId: 'cash-account',
            direction: 'expense',
            description: '=Example',
            amountPaise: 1801,
            occurredAt: date,
            createdAt: date,
            updatedAt: date,
          ),
        );
    final bytes = await TransactionFiles(source).exportCsv();
    expect(utf8.decode(bytes), contains("'=Example"));
    final files = TransactionFiles(destination);
    expect(await files.importCsv(bytes), (imported: 1, skipped: 0));
    expect(await files.importCsv(bytes), (imported: 0, skipped: 1));
    final row = await destination.select(destination.transactions).getSingle();
    expect(row.amountPaise, 1801);
    expect(row.description, '=Example');
  });
}
