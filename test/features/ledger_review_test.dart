import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';
import 'package:money_matters/features/analytics/data/repositories/drift_analytics_repository.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/assistant/data/finance_assistant.dart';
import 'package:money_matters/features/data_management/data/transaction_files.dart';
import 'package:money_matters/features/planning/data/planning_repository.dart';
import 'package:money_matters/features/planning/data/recurring_repository.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/data/transfer_service.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer scope;
  late SmsImportService sms;
  late DriftAnalyticsRepository analytics;
  late DriftAccountRepository accounts;
  late RecurringRepository recurring;
  final date = DateTime(2026, 12, 10, 11);
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    scope = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    sms = SmsImportService(db, SmsPlatformService());
    analytics = DriftAnalyticsRepository(db);
    accounts = DriftAccountRepository(db);
    recurring = RecurringRepository(db);
  });
  tearDown(() async {
    scope.dispose();
    await db.close();
  });

  TransactionDraft expense(int value) => TransactionDraft(
    accountId: 'cash-account',
    amountPaise: value,
    direction: TransactionDirection.expense,
    description: 'Lunch',
    occurredAt: date,
  );
  RawSms alert(String body, [DateTime? when]) => RawSms(
    id: body,
    sender: 'VK-HDFCBK',
    body: body,
    receivedAt: when ?? date,
  );
  Future<int> expenses() async =>
      (await analytics
              .watchSummary(
                start: DateTime(2026, 12),
                endExclusive: DateTime(2027),
              )
              .first)
          .expensePaise;
  Future<void> csv(String row) async {
    await TransactionFiles(db).importCsv(
      Uint8List.fromList(
        utf8.encode(
          'date,direction,amount_paise,description,status,excluded\n$row',
        ),
      ),
    );
  }

  test('Transaction details reflect saved edits', () async {
    final repo = scope.read(transactionRepositoryProvider);
    final id = await repo.create(expense(10000));
    expect(
      (await scope.read(transactionProvider(id).future))!.amountPaise,
      10000,
    );
    await repo.update(id, expense(25000));
    expect((await repo.getById(id))!.amountPaise, 25000);
    expect(
      (await scope.read(transactionProvider(id).future))!.amountPaise,
      25000,
    );
  });
  test('Reopening an edited account loads the updated name', () async {
    final repo = scope.read(accountRepositoryProvider);
    final id = await repo.create(
      const AccountDraft(name: 'Before', type: AccountType.bank),
    );
    expect((await scope.read(accountProvider(id).future))!.name, 'Before');
    await repo.update(
      id,
      const AccountDraft(name: 'After', type: AccountType.bank),
    );
    expect((await repo.getById(id))!.name, 'After');
    expect((await scope.read(accountProvider(id).future))!.name, 'After');
  });
  test('CSV status FAILED must never count as spending', () async {
    await csv('2026-12-10,expense,12500,Lunch,FAILED,0');
    expect(await expenses(), 0);
  });
  test('CSV excluded=true must never count as spending', () async {
    await csv('2026-12-10,expense,12500,Lunch,posted,true');
    expect(await expenses(), 0);
  });
  test('SMS card bill reminder does not count as payment', () async {
    await sms.processMessage(
      alert(
        'Reminder: Payment of Rs.5000 to HDFC Bank is due on 20 Dec for card XX4321.',
      ),
    );
    expect(await expenses(), 0);
  });
  test('SMS purchase and subsequent bill settlement only count once', () async {
    await accounts.create(
      const AccountDraft(
        name: 'HDFC card',
        type: AccountType.creditCard,
        institution: 'HDFC Bank',
        maskedNumber: '4321',
        creditLimitPaise: 2000000,
      ),
    );
    await sms.processMessage(
      alert('Rs.5000 spent on card XX4321 at SHOP. Ref 11111111.'),
    );
    expect(await expenses(), 500000);
    await sms.processMessage(
      alert(
        'Rs.5000 debited from a/c XX1234 to HDFC CREDIT CARD BILL PAYMENT. Ref 22222222.',
      ),
    );
    expect(await expenses(), 500000);
  });
  test('A confirmed reversal offsets the original transaction', () async {
    await sms.processMessage(
      alert('Rs.450 debited from a/c XX1234 to SWIGGY. Ref 123456789.'),
    );
    await sms.processMessage(
      alert(
        'Payment of Rs.450 from a/c XX1234 to SWIGGY reversed. Ref 123456789.',
      ),
    );
    final bank = (await accounts.watchAll().first).singleWhere(
      (a) => a.maskedNumber == '1234',
    );
    expect(bank.balancePaise, 0);
  });
  test('ATM cash withdrawal is not spending', () async {
    await sms.processMessage(
      alert('INR 1000 withdrawn from a/c XX1234 at ATM MUMBAI. Ref 123456789.'),
    );
    expect(await expenses(), 0);
  });
  test('SMS alert with both debit and credited beneficiary keeps correct direction', () async {
    await sms.processMessage(
      alert(
        'Rs.450 debited from HDFC account XX1234 and credited to SWIGGY. Ref 123456789.',
      ),
    );
    final tx = await db.select(db.transactions).getSingle();
    expect(
      tx.direction == 'expense' || tx.needsReview,
      isTrue,
      reason:
          'Direction was ${tx.direction}, needsReview was ${tx.needsReview}',
    );
  });
  test(
    'SMS import does not automatically post to an archived account',
    () async {
      final id = await accounts.create(
        const AccountDraft(
          name: 'Old account',
          type: AccountType.bank,
          maskedNumber: '1234',
          institution: 'HDFC Bank',
        ),
      );
      await accounts.setArchived(id, archived: true);
      await sms.processMessage(
        alert('Rs.450 debited from a/c XX1234 to SWIGGY. Ref 123456789.'),
      );
      expect((await accounts.getById(id))!.balancePaise, 0);
    },
  );
  test('Monthly due date advances after the fourth matching payment', () async {
    for (final month in [9, 10, 11]) {
      await sms.processMessage(
        alert(
          'INR 299 debited from a/c XX1234 to MUSIC. Ref 1234567$month.',
          DateTime(2026, month, 10),
        ),
      );
    }
    final suggestion = (await recurring.watchSuggestions(date).first).single;
    await recurring.decide(suggestion, track: true);
    expect(
      (await recurring.watchTracked().first).single.nextExpectedAt,
      DateTime(2026, 12, 10),
    );
    await sms.processMessage(
      alert('INR 299 debited from a/c XX1234 to MUSIC. Ref 123456712.'),
    );
    expect(
      (await recurring.watchTracked().first).single.nextExpectedAt,
      DateTime(2027, 1, 10),
    );
  });
  test('The built-in Summarize this month chip produces totals', () async {
    final assistant = FinanceAssistant(
      analytics,
      PlanningRepository(db),
      recurring,
      db,
    );
    final result = await assistant.answer(
      'Summarize this month',
      DateRangeSelection.forPreset(DateRangePreset.month),
    );
    expect(result.aggregates, contains('income_paise'), reason: result.text);
  });
  test('Delayed alert uses the transaction month on the message', () async {
    await sms.processMessage(
      alert(
        'Rs.450 debited from a/c XX1234 to SWIGGY on 30-11-2026. Ref 123456789.',
        DateTime(2026, 12, 1, 0, 1),
      ),
    );
    expect((await db.select(db.transactions).getSingle()).occurredAt.month, 11);
  });
  test('A repeated no-reference alert with a small timestamp difference is not posted twice', () async {
    const body = 'Rs.450 debited from a/c XX1234 to SWIGGY.';
    await sms.processMessage(alert(body));
    await sms.processMessage(
      alert(body, date.add(const Duration(milliseconds: 700))),
    );
    expect(await expenses(), 45000);
  });
  test(
    'Inbox scan reaches the bank alert behind 1000 non-financial messages',
    () async {
      final inbox = _Inbox([
        alert(
          'INR 299 debited from a/c XX1234 to MUSIC. Ref 123456712.',
          DateTime(2025, 1, 1),
        ),
        for (int i = 1; i <= 1000; i++)
          alert('General message $i', DateTime(2025, 1, 1, 0, i)),
      ]);
      final importer = SmsImportService(db, inbox);
      await importer.importHistory();
      await importer.catchUp();
      await importer.importHistory();
      expect(await db.select(db.transactions).get(), hasLength(1));
    },
  );
  test('Unmatching a transfer restores the original review status', () async {
    await sms.processMessage(
      alert('INR 299 debited from a/c XX1234. Ref 123456712.'),
    );
    final debit = await db.select(db.transactions).getSingle();
    expect(debit.needsReview, true);
    final id = await scope
        .read(transactionRepositoryProvider)
        .create(
          TransactionDraft(
            accountId: 'cash-account',
            amountPaise: 29900,
            direction: TransactionDirection.income,
            description: 'Bank to cash',
            occurredAt: date,
          ),
        );
    final transfers = TransferService(db);
    await transfers.link(debit.id, id);
    final row = await scope
        .read(transactionRepositoryProvider)
        .getById(debit.id);
    await transfers.undo(row!.transferGroupId!);
    expect(
      (await scope.read(transactionRepositoryProvider).getById(debit.id))!
          .needsReview,
      true,
    );
  });
  test('Unidentified account does not silently get assigned to the first account at a bank', () async {
    for (final digits in ['1234', '5678']) {
      await accounts.create(
        AccountDraft(
          name: 'HDFC $digits',
          type: AccountType.bank,
          maskedNumber: digits,
          institution: 'HDFC Bank',
        ),
      );
    }
    await sms.processMessage(alert('INR 299 debited to MUSIC. Ref 123456712.'));
    expect((await db.select(db.transactions).getSingle()).needsReview, true);
  });
  test('A balance before the transaction amount is not the debit', () async {
    await sms.processMessage(
      alert(
        'Available balance Rs.20000. Rs.450 debited from a/c XX1234 to SWIGGY. Ref 123456789.',
      ),
    );
    expect(await expenses(), 45000);
  });
  test('Income comparison uses income for both months', () async {
    final today = DateTime.now();
    final repo = scope.read(transactionRepositoryProvider);
    for (final i in [0, 1]) {
      await repo.create(
        TransactionDraft(
          accountId: 'cash-account',
          amountPaise: 10000 + i * 2000,
          direction: TransactionDirection.income,
          description: 'Pay',
          occurredAt: DateTime(today.year, today.month - i),
        ),
      );
    }
    final assistant = FinanceAssistant(
      analytics,
      PlanningRepository(db),
      recurring,
      db,
    );
    final result = await assistant.answer(
      'Compare income with last month',
      DateRangeSelection.forPreset(DateRangePreset.month),
    );
    expect(result.text, allOf(contains('100.00'), contains('120.00')));
  });
  test(
    'CSV does not collapse distinct payments with different notes',
    () async {
      final input = Uint8List.fromList(
        utf8.encode(
          'date,direction,amount_paise,description,note\n'
          '2026-12-10,expense,29900,Train,Morning ticket\n'
          '2026-12-10,expense,29900,Train,Evening ticket',
        ),
      );
      final files = TransactionFiles(db);
      final first = await files.importCsv(input);
      expect(first.imported, 2);
      expect((await files.importCsv(input)).imported, 0);
    },
  );
  test(
    'Impossible CSV date is rejected instead of moving to another month',
    () async {
      try {
        await csv('2026-02-31,expense,12500,Lunch,posted,0');
      } on FormatException {
        return;
      }
      final rows = await db.select(db.transactions).get();
      expect(rows.map((row) => row.occurredAt), isEmpty);
    },
  );
  test('A full refund of a matched purchase offsets spending', () async {
    await sms.processMessage(
      alert('Rs.450 debited from a/c XX1234 to SWIGGY. Ref 123456789.'),
    );
    await sms.processMessage(
      alert(
        'Refund of Rs.450 credited to a/c XX1234 from SWIGGY. Ref 123456789.',
      ),
    );
    final summary = await analytics
        .watchSummary(start: DateTime(2026, 12), endExclusive: DateTime(2027))
        .first;
    expect(
      (summary.expensePaise, summary.incomePaise, summary.netPaise),
      (0, 0, 0),
    );
  });
}

// Mirrors SmsReader.kt ordering and limit for the fixture with unique dates.
class _Inbox extends SmsPlatformService {
  _Inbox(this.ascending);
  final List<RawSms> ascending;
  @override
  Future<List<RawSms>> scanInbox({DateTime? since, int limit = 1000}) async {
    final rows = since == null
        ? ascending.reversed
        : ascending.where((m) => !m.receivedAt.isBefore(since));
    return rows.take(limit).toList();
  }
}
