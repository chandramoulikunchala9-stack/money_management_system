import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:money_matters/features/imports/data/account_links.dart';
import 'package:money_matters/features/sms_intelligence/domain/services/bank_sms_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/imports/data/category_prompts.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';

class _Inbox extends SmsPlatformService {
  _Inbox(this.items);
  final List<RawSms> items;
  @override
  Future<List<RawSms>> scanInbox({DateTime? since, int limit = 1000}) async =>
      items;
}

void main() {
  late AppDatabase db;
  late SmsImportService service;
  late CategoryPrompts prompts;
  late DriftAccountRepository accounts;
  RawSms msg(
    String body, {
    String sender = 'VM-HDFCBK-S',
    String source = 'sms',
    DateTime? time,
  }) => RawSms(
    id: body.hashCode.toString(),
    body: body,
    sender: sender,
    receivedAt: time ?? DateTime.now(),
    source: source,
  );
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    service = SmsImportService(db, SmsPlatformService());
    prompts = CategoryPrompts(db);
    accounts = DriftAccountRepository(db);
  });
  tearDown(() => db.close());
  const ignored = [
    'Your a/c XX1234 will be auto-debited for EMI of Rs.3000 to LENDER. Ref 999999.',
    'UPI mandate created. Please maintain sufficient funds. INR 400 to be debited from account XX1234.',
    'Your account XX1234 is scheduled to be debited ₹600 to MUSIC on 23/12/26.',
    'Your loan account XX9999 will be automatically debited by Rs.1234 for EMI.',
    'Your loan eligibility is INR 2,50,000. Payment of Rs.10000 to FAST LOAN. A/c XX1234. Ref 888888.',
    'UPI AutoPay mandate of INR 1200 for MOVIES has been successfully registered on a/c XX1234. Ref 123456.',
    'Pre-debit alert! Your account XX1234 will get debited by Rs.500 to FAST LOAN tomorrow. Ref 123456.',
    'Your auto debit mandate for ₹350 is active. Payment to MOVIES. Ref 867959.',
    'Your loan EMI of Rs.999 is due on 28/12/26. Pay now from a/c XX1234.',
    'Payment request received from JAYA for INR 600 on account XX1234. Ref 111111.',
    'You have received a request to pay ₹399 to SHOP. Ref 111111.',
    'Received application for personal loan of Rs.90000. Your a/c XX1234. Ref 123456.',
    'INR 300 cashback offer. Make a payment to CAFE on a/c XX1234.',
    'You will be credited INR 1000 from a loan on account XX1234. Ref 123456.',
    'Loan of ₹20000 sanctioned, payment schedule attached. Ref 123456.',
    'INR 8000 to be debited from your account XX1234 to LENDER via autopay.',
    'AutoPay of ₹999 to TV was cancelled. A/c XX1234. Ref 111111.',
    'Payment of ₹900 to RENT on a/c XX1234. Ref 111111.',
    'A/c XX1234 has available balance INR 8000. Last payment to STORE. Ref 111111.',
  ];
  test('Loan marketing, mandates, future payments and requests never enter any ledger source', () async {
    for (final source in ['sms', 'gmail', 'notification', 'email']) {
      for (final text in ignored) {
        expect(
          (await service.processMessage(msg(text, source: source))).ignored,
          isTrue,
          reason: '$source $text',
        );
      }
    }
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(await db.select(db.smsRecords).get(), isEmpty);
    expect(await db.select(db.accounts).get(), hasLength(1));
  });
  test('A debit card is linked to its bank only by explicit choice', () async {
    final bank = await accounts.create(
      const AccountDraft(
        name: 'Salary',
        institution: 'HDFC Bank',
        maskedNumber: '9612',
        type: AccountType.bank,
      ),
    );
    final first = msg('Rs.250 spent on debit card XX1234 at ABC. Ref 888881.');
    await service.processMessage(first);
    final t = await db.select(db.transactions).getSingle();
    expect(t.reviewReason, 'Choose account');
    expect(await db.select(db.accounts).get(), hasLength(2));
    final links = AccountLinks(db);
    expect(await links.hint(t.id), contains('debit card •1234'));
    await links.remember(t.id, bank);
    await service.processMessage(
      msg('Rs.300 spent on debit card XX1234 at DEF. Ref 888882.'),
    );
    final next = (await db.select(db.transactions).get()).singleWhere(
      (r) => r.id != t.id,
    );
    expect(next.accountId, bank);
    expect(next.needsReview, isFalse);
    await accounts.setArchived(bank, archived: true);
    await service.processMessage(
      msg('Rs.400 spent on debit card XX1234 at TEST. Ref 888883.'),
    );
    expect(
      (await db.select(db.transactions).get())
          .singleWhere((r) => r.amountPaise == 40000)
          .needsReview,
      isTrue,
    );
  });
  test('Rechecking old SMS isolates incorrect imports and preserves manual decisions', () async {
    final raw = msg(
      'Payment of INR 900 to BANK for an autopay mandate. Ref 797979.',
    );
    final when = DateTime(2026, 12, 1);
    final fp = BankSmsParser().parse(raw).fingerprint;
    await db
        .into(db.smsRecords)
        .insert(
          SmsRecordsCompanion.insert(
            id: 'test',
            fingerprint: fp,
            sender: raw.sender,
            receivedAt: raw.receivedAt,
            parsedTransactionId: const Value('txn'),
          ),
        );
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: 'txn',
            amountPaise: 90000,
            accountId: 'cash-account',
            direction: 'expense',
            source: const Value('sms'),
            description: 'Bank',
            occurredAt: when,
            createdAt: when,
            updatedAt: when,
          ),
        );
    final scanner = SmsImportService(db, _Inbox([raw]));
    expect((await scanner.recheckHistory()).needsReview, 1);
    expect(
      (await db.select(db.transactions).getSingle()).reviewReason,
      'Unconfirmed payment alert',
    );
    expect((await accounts.getById('cash-account'))!.balancePaise, 0);
    await scanner.approve('txn');
    expect((await scanner.recheckHistory()).needsReview, 0);
    expect((await accounts.getById('cash-account'))!.balancePaise, -90000);
  });
  test('Actual EMI debit and credited loan funds are recognized, only a debit prompts', () async {
    await service.processMessage(
      msg(
        'INR 1200 debited from a/c XX1234 to LENDER via AutoPay for loan EMI. Ref 323232.',
      ),
    );
    await service.processMessage(
      msg('INR 30000 credited to a/c XX1234 from LOAN COMPANY. Ref 121212.'),
    );
    final bank = (await accounts.watchAll().first).singleWhere(
      (a) => a.id != 'cash-account',
    );
    expect(bank.balancePaise, 2880000);
    expect((await prompts.pending().get()).single.description, 'LENDER');
  });
  test(
    'Bank nicknames and card types disambiguate the same last four digits',
    () async {
      final id = await accounts.create(
        const AccountDraft(
          name: 'Salary',
          institution: 'HDFC',
          maskedNumber: '1234',
          type: AccountType.bank,
        ),
      );
      await accounts.create(
        const AccountDraft(
          name: 'Card',
          institution: 'HDFC Bank',
          maskedNumber: '1234',
          type: AccountType.creditCard,
          creditLimitPaise: 4000000,
        ),
      );
      await accounts.create(
        const AccountDraft(
          name: 'Second',
          institution: 'SBI',
          maskedNumber: '1234',
          type: AccountType.bank,
        ),
      );
      await service.processMessage(
        msg(
          'Your A/C No. XX1234 debited INR 300 to TEA PLACE. UPI Ref 111222.',
        ),
      );
      expect((await db.select(db.transactions).getSingle()).accountId, id);
      expect(await db.select(db.accounts).get(), hasLength(4));
    },
  );
  test(
    'Beneficiary digits and bank-only hints do not post to a guessed account',
    () async {
      await accounts.create(
        const AccountDraft(
          name: 'Main',
          institution: 'HDFC',
          maskedNumber: '5678',
          type: AccountType.bank,
        ),
      );
      for (final body in [
        'Rs.999 debited to account XX5678. Ref 111111.',
        'INR 1000 debited to SHOP. Ref 555555.',
      ]) {
        await service.processMessage(msg(body));
      }
      final rows = await db.select(db.transactions).get();
      expect(rows, hasLength(2));
      expect(
        rows.every((t) => t.needsReview && t.reviewReason == 'Choose account'),
        isTrue,
      );
      expect(
        (await accounts.watchAll().first).every((a) => a.balancePaise == 0),
        isTrue,
      );
    },
  );
  test('A VPA is remembered exactly, with no second prompt and no accidental sharing', () async {
    RawSms debit(String handle, String ref) =>
        msg('INR 100 debited from a/c XX1234 to VPA $handle. Ref $ref.');
    await service.processMessage(debit('cafe.one@okaxis', '888881'));
    await service.processMessage(debit('cafe.one@okaxis', '888881'));
    final row = (await prompts.pending().get()).single;
    expect(row.description, 'cafe.one@okaxis');
    await prompts.choose(row.id, 'expense-transport');
    await service.processMessage(debit('CAFE.ONE@OKAXIS', '888882'));
    expect(await prompts.pending().get(), isEmpty);
    expect(
      (await db.select(db.transactions).get()).every(
        (r) => r.categoryId == 'expense-transport',
      ),
      isTrue,
    );
    await service.processMessage(debit('cafeone@okaxis', '888883'));
    final next = (await prompts.pending().get()).single;
    expect(next.categoryId, isNot('expense-transport'));
    await prompts.choose(next.id, 'expense-shopping', remember: false);
    await service.processMessage(debit('cafeone@okaxis', '888884'));
    expect(await prompts.pending().get(), hasLength(1));
  });
  test('A suggestion can be confirmed and reused while a missing account stays in review', () async {
    await service.processMessage(
      msg(
        'Paid ₹350 to Metro. Ref 111111.',
        sender: 'PhonePe',
        source: 'notification',
      ),
    );
    final transaction = (await prompts.pending().get()).single;
    expect(transaction.reviewReason, 'Choose account');
    await prompts.choose(transaction.id, 'expense-transport');
    expect((await db.select(db.transactions).getSingle()).needsReview, isTrue);
    expect(await prompts.pending().get(), isEmpty);
    expect((await db.select(db.merchantRules).getSingle()).matchType, 'chosen');
  });
  test(
    'Historical, failed and reversed payments never produce a live prompt',
    () async {
      await service.processMessage(
        msg(
          'INR 20 debited from A/c XX1234 to SHOP. Ref 100001.',
          time: DateTime.now().subtract(const Duration(days: 5)),
        ),
      );
      await service.processMessage(
        msg('Payment of INR 80 from a/c XX1234 to SHOP failed. Ref 100002.'),
      );
      await service.processMessage(
        msg('INR 30 debited from a/c XX1234 to SHOP. Ref 100003.'),
      );
      await service.processMessage(
        msg('Payment of INR 30 from a/c XX1234 to SHOP reversed. Ref 100003.'),
      );
      expect(await prompts.pending().get(), isEmpty);
    },
  );
  test('Category prompt can be disabled and choosing a category never approves a duplicate', () async {
    await prompts.enable(false);
    await service.processMessage(
      msg('INR 80 debited from a/c XX1234 to SHOP. Ref 12345A.'),
    );
    expect(await prompts.pending().get(), isEmpty);
    await prompts.enable(true);
    await service.processMessage(
      msg('INR 86 debited from a/c XX1234 to SHOP. Ref 12345B.'),
    );
    expect(await prompts.pending().get(), hasLength(1));
    await prompts.enable(false);
    expect(await prompts.pending().get(), isEmpty);
  });
}
