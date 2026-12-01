import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';

void main() {
  late AppDatabase database;
  late SmsImportService importer;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    importer = SmsImportService(database, SmsPlatformService());
  });

  tearDown(() => database.close());

  test(
    'imports, categorizes, minimizes stored data, and deduplicates',
    () async {
      final first = RawSms(
        id: '1',
        sender: 'HDFCBK',
        body:
            'Rs.450.00 debited from a/c XX1234 to SWIGGY. '
            'Ref 123456789.',
        receivedAt: DateTime(2026, 12, 1, 12),
      );
      final repeatedAlert = RawSms(
        id: '2',
        sender: 'HDFCBK',
        body:
            'Rs.450.00 debited from a/c XX1234 to SWIGGY. '
            'Ref 123456789.',
        receivedAt: DateTime(2026, 12, 1, 12, 1),
      );

      final imported = await importer.processMessage(first);
      final duplicate = await importer.processMessage(repeatedAlert);
      final transactions = await database.select(database.transactions).get();
      final smsRecords = await database.select(database.smsRecords).get();
      final accounts = await database.select(database.accounts).get();

      expect(imported.imported, isTrue);
      expect(duplicate.duplicate, isTrue);
      expect(transactions, hasLength(1));
      expect(transactions.single.amountPaise, 45000);
      expect(transactions.single.categoryId, 'expense-food');
      expect(smsRecords, hasLength(2));
      expect(smsRecords.every((record) => record.messageBody == null), isTrue);
      expect(
        accounts.any(
          (account) =>
              account.institution == 'HDFC Bank' &&
              account.maskedNumber == '1234',
        ),
        isTrue,
      );
    },
  );

  test('failed payments are stored excluded for review', () async {
    final outcome = await importer.processMessage(
      RawSms(
        id: 'failed',
        sender: 'AXISBK',
        body:
            'Payment of INR 240.00 to UBER from card XX4321 failed. '
            'Ref AXIS123456.',
        receivedAt: DateTime(2026, 12, 1),
      ),
    );
    final transaction = await database
        .select(database.transactions)
        .getSingle();

    expect(outcome.needsReview, isTrue);
    expect(transaction.status, 'failed');
    expect(transaction.isExcluded, isTrue);
    expect(transaction.needsReview, isTrue);
  });
}
