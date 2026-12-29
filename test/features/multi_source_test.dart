import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/imports/data/gmail_import.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';
import 'package:money_matters/features/imports/data/statement_reader.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/transactions/data/transfer_service.dart';

final day = DateTime(2026, 12, 7, 12, 15);
const payment = 'INR 350 debited from a/c XX1234 to METRO. UPI Ref 123456789.';
RawSms alert(String source, {String body = payment}) => RawSms(
  source: source,
  id: 'example',
  sender: switch (source) {
    'notification' => 'Google Pay',
    'gmail' => 'HDFC Bank <test@example.org>',
    _ => 'VM-HDFC',
  },
  body: body,
  receivedAt: day,
);

class _Inbox extends SmsPlatformService {
  int pages = 0;
  @override
  Future<List<RawSms>> page({
    DateTime? since,
    required int limit,
    RawSms? after,
  }) async {
    pages++;
    final start = after == null ? 0 : int.parse(after.id) + 1;
    return [
      for (var i = start; i < start + limit && i < 7; i++)
        RawSms(
          id: '$i',
          sender: 'HDFC',
          body: i == 6 ? payment : 'General message',
          receivedAt: day,
        ),
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SmsImportService service;
  Future<List<Transaction>> entries() => db.select(db.transactions).get();
  Future<Transaction> one() => db.select(db.transactions).getSingle();
  Future<int> balance(String id) async =>
      (await DriftAccountRepository(db).getById(id))!.balancePaise;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    service = SmsImportService(db, SmsPlatformService());
  });
  tearDown(() async {
    await db.close();
  });
  for (final order in [
    ['sms', 'notification', 'gmail'],
    ['notification', 'gmail', 'sms'],
    ['gmail', 'sms', 'notification'],
  ]) {
    test('Payment from $order and a bank export posts just once', () async {
      for (final source in order) {
        await service.processMessage(
          alert(
            source,
            body: source == 'notification'
                ? '₹350 paid to METRO. Ref 123456789.'
                : payment,
          ),
        );
      }
      final first = await one();
      expect(first.accountId, isNot('cash-account'));
      expect(first.needsReview, isFalse);
      final row = StatementReader.csv(
        'Date,Description,Debit,Credit,Reference\n07/12/2026,Metro transit,350,,123456789',
      ).entries.single;
      for (var i = 0; i < 2; i++) {
        final result = await service.importParsed(
          row.parsed(first.accountId, 'statement', 0),
          accountId: first.accountId,
        );
        expect(result.duplicate, isTrue);
      }
      expect((await one()).id, first.id);
      expect(await balance(first.accountId), -35000);
      final evidence = await db.select(db.smsRecords).get();
      expect(
        evidence.map((r) => r.source),
        unorderedEquals([...order, 'statement']),
      );
      expect(
        evidence.every(
          (r) => r.parsedTransactionId == first.id && !r.sender.contains('@'),
        ),
        isTrue,
      );
    });
  }
  test('Charges with different references or accounts stay separate', () async {
    await service.processMessage(alert('sms'));
    await service.processMessage(
      alert('sms', body: payment.replaceFirst('123456789', '999999999')),
    );
    await service.processMessage(
      alert('sms', body: payment.replaceFirst('XX1234', 'XX5678')),
    );
    expect((await entries()).where((r) => !r.needsReview), hasLength(3));
    expect(
      (await db.select(db.accounts).get()).map((a) => a.maskedNumber),
      containsAll(['1234', '5678']),
    );
  });
  test('A reference with a different amount requires review', () async {
    await service.processMessage(alert('sms'));
    final id = (await one()).accountId;
    final data = StatementEntry(day, 'Metro', -30000, '123456789');
    final result = await service.importParsed(
      data.parsed(id, 'statement', 0),
      accountId: id,
    );
    expect(result.needsReview, isTrue);
    expect(await balance(id), -35000);
  });
  test(
    'Possible statement match remains out of totals and can be linked',
    () async {
      await service.processMessage(alert('sms'));
      final t = await one();
      final row = StatementEntry(DateTime(2026, 12, 7), 'Metro', -35000, null);
      await service.importParsed(
        row.parsed(t.accountId, 'pdf', 0),
        accountId: t.accountId,
      );
      final review = (await entries()).singleWhere((r) => r.needsReview);
      expect(review.possibleDuplicateId, t.id);
      await service.merge(review.id);
      expect((await one()).id, t.id);
      expect(
        (await db.select(db.smsRecords).get()).map(
          (r) => r.parsedTransactionId,
        ),
        everyElement(t.id),
      );
    },
  );
  test(
    'Unassigned email cannot be approved against the cash placeholder',
    () async {
      await service.processMessage(
        alert('gmail', body: 'INR 400 received from ANU.'),
      );
      final row = await one();
      expect(row.direction, 'income');
      expect(row.reviewReason, 'Choose account');
      await service.approve(row.id);
      expect((await one()).needsReview, isTrue);
      expect(await balance('cash-account'), 0);
    },
  );
  test('A delayed repost after a reversal never revives a charge', () async {
    await service.processMessage(alert('sms'));
    await service.processMessage(
      alert(
        'sms',
        body: 'Reversal of INR 350 debited from a/c XX1234. Ref 123456789.',
      ),
    );
    await service.processMessage(
      alert('notification', body: '₹350 paid to METRO. Ref 123456789.'),
    );
    expect(
      (await entries()).where((t) => !t.isExcluded && !t.needsReview),
      isEmpty,
    );
  });
  test('ATM withdrawal and undo preserve the original review', () async {
    await service.processMessage(
      alert(
        'sms',
        body: 'INR 3000 withdrawn from account XX1234 at ATM. Ref 987654321.',
      ),
    );
    final t = await one();
    final transfers = TransferService(db);
    await transfers.settle(t.id, 'cash-account');
    final both = await entries();
    expect(
      both.map((t) => t.direction),
      unorderedEquals(['transfer_in', 'transfer_out']),
    );
    expect(await balance('cash-account'), 300000);
    await transfers.undo(both.first.transferGroupId!);
    expect((await one()).needsReview, isTrue);
    expect((await one()).direction, 'expense');
  });
  test('Paging through shared timestamps reaches the last SMS', () async {
    final inbox = _Inbox();
    final result = await SmsImportService(db, inbox).importHistory(limit: 3);
    expect(inbox.pages, 3);
    expect(result.scanned, 7);
    expect(result.imported, 1);
  });
  test('Android queue acknowledges after the database commit', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(importChannel, null));
    var acked = false;
    messenger.setMockMethodCallHandler(importChannel, (call) async {
      if (call.method == 'read') {
        return [
          {
            'sender': 'PhonePe',
            'body': 'Sam paid you ₹77. Ref 967890.',
            'id': 'a',
            'receivedAtMillis': day.millisecondsSinceEpoch,
          },
        ];
      }
      expect(call.method, 'ack');
      expect((await one()).direction, 'income');
      expect(call.arguments, ['a']);
      acked = true;
      return null;
    });
    await SourceSync(db, service).drain();
    expect(acked, isTrue);
    expect((await one()).source, 'notification');
  });

  test('Bank CSV handles grouped numbers, ambiguous rows, impossible days and balances', () {
    final file = StatementReader.csv(
      '\uFEFFDate,Narration,Withdrawal Amt.,Deposit Amt.,Closing Balance\n'
      '06/12/26,Salary,,"1,200.75","1,200.75"\n07/12/26,Metro,200.25,,1000.50\n08/12/26,Food,50,,905.50\n'
      '31/02/26,Cafe,10,,895.50\n09/12/26,Unknown,5,7,897.50',
    );
    expect(file.entries.map((e) => e.signedPaise), [120075, -20025, -5000]);
    expect(file.skipped, [5, 6]);
    expect(file.mismatches, {2});
    final desc = StatementReader.csv(
      'Date,Details,Amount,Dr/Cr,Balance\n2026-12-02,Shop,100,DR,900\n2026-12-01,Salary,1000,CR,1000',
    );
    expect(desc.entries.map((e) => e.signedPaise), [-10000, 100000]);
    expect(desc.mismatches, isEmpty);
  });
  test('Unposted bank statement rows cannot affect the ledger', () {
    final file = StatementReader.csv(
      'Date,Details,Amount,Type,Status\n2026-12-02,Cafe,250,DR,Failed\n2026-12-03,Fuel,900,DR,Pending\n2026-12-04,Books,300,DR,Success',
    );
    expect(file.entries.single.signedPaise, -30000);
    expect(file.skipped, [2, 3]);
  });
  test(
    'A pending purchase confirmed by the bank becomes one posted entry',
    () async {
      await service.processMessage(
        alert(
          'sms',
          body: 'Transaction of INR 350 on a/c XX1234 at METRO is pending. Ref 123456789.',
        ),
      );
      final first = await one();
      expect(first.isExcluded, isTrue);
      await service.processMessage(alert('sms'));
      final done = await one();
      expect(done.status, 'posted');
      expect(done.id, first.id);
      expect(done.description, 'METRO');
      expect(await balance(done.accountId), -35000);
    },
  );
  test('PDF ignores unclear rows and balance-only lines', () {
    final file = StatementReader.pdf(
      'Bank statement\n01-12-26 Salary 2,000.00 CR 2,000.00\n02-12-26 Metro DR 250.00 1750.00\n'
      '03-12-26 Cafe 100.00 - 1650.00\n04-12-26 Opening 1650.00\n05-12-26 Shop 100.00 1550.00 CR',
    );
    expect(file.entries.map((e) => e.signedPaise), [200000, -25000, -10000]);
    expect(file.skipped, [5, 6]);
    expect(file.mismatches, isEmpty);
  });
  test('Gmail uses paginated filtered requests and ignores OTP and attachment content', () async {
    String encode(String s) => base64Url.encode(utf8.encode(s));
    final client = MockClient((request) async {
      expect(request.url.host, 'gmail.googleapis.com');
      expect(request.headers['Authorization'], 'Bearer sample');
      final q = request.url.queryParameters;
      if (q.containsKey('q')) {
        expect(q['q'], contains('after:'));
        final second = q['pageToken'] == 'second';
        return http.Response(
          jsonEncode({
            'messages': [
              {'id': second ? 'otp' : 'bank'},
            ],
            if (!second) 'nextPageToken': 'second',
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'id': 'fake-message',
          'internalDate': day.millisecondsSinceEpoch.toString(),
          'payload': {
            'headers': [
              {
                'name': 'Subject',
                'value': request.url.path.endsWith('otp')
                    ? 'OTP 4321'
                    : 'Payment',
              },
              {'name': 'From', 'value': 'Bank <bank@example.org>'},
            ],
            'parts': [
              {
                'mimeType': 'text/plain',
                'filename': 'ignore.txt',
                'body': {'data': encode('INR 10000 credited')},
              },
              {
                'mimeType': 'text/html',
                'body': {
                  'data': encode('<p>INR 450</p><p>credited from FRIEND.</p>'),
                },
              },
            ],
          },
        }),
        200,
      );
    });
    addTearDown(client.close);
    final messages = await GmailImport(client).alerts('sample', day).toList();
    expect(messages, hasLength(1));
    await service.processMessage(messages.single);
    expect((await one()).amountPaise, 45000);
    expect((await one()).direction, 'income');
    expect((await one()).needsReview, isTrue);
  });
  test('A v1 ledger migrates with its earlier SMS and account data', () async {
    final temp = await Directory.systemTemp.createTemp('mm-migrate-');
    addTearDown(() => temp.delete(recursive: true));
    final path = File('${temp.path}/old.sqlite');
    await db.close();
    db = AppDatabase(NativeDatabase(path));
    final before = db;
    await SmsImportService(
      before,
      SmsPlatformService(),
    ).processMessage(alert('sms'));
    for (final name in [
      'review_reason',
      'possible_duplicate_id',
      'review_before_transfer',
    ]) {
      await before.customStatement(
        'ALTER TABLE transactions DROP COLUMN $name',
      );
    }
    await before.customStatement('ALTER TABLE sms_records DROP COLUMN source');
    await before.customStatement('PRAGMA user_version = 1');
    await before.close();
    db = AppDatabase(NativeDatabase(path));
    final after = db;
    expect(
      (await after.select(after.transactions).getSingle()).amountPaise,
      35000,
    );
    expect((await after.select(after.smsRecords).getSingle()).source, 'sms');
    expect(await after.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });
}
