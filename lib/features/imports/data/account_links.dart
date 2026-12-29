import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

final accountHintProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, id) => AccountLinks(ref.watch(databaseProvider)).hint(id),
);

class AccountLinks {
  const AccountLinks(this.db);
  final AppDatabase db;
  static String? identity(ParsedSmsTransaction p) {
    if (p.bank == null ||
        p.accountHint?.length != 4 ||
        p.raw.source != 'sms' ||
        p.status != 'posted') {
      return null;
    }
    final type =
        RegExp(r'\bdebit card\b', caseSensitive: false).hasMatch(p.raw.body)
        ? 'debit card'
        : p.creditCard
        ? 'credit card'
        : RegExp(
            r'\bcard\s+(?:ending\s*)?[Xx*•\d]',
            caseSensitive: false,
          ).hasMatch(p.raw.body)
        ? 'card'
        : 'account';
    return '${p.bank} $type •${p.accountHint}';
  }

  Future<String?> _read(String key) async => (await (db.select(
    db.syncState,
  )..where((r) => r.key.equals(key))).getSingleOrNull())?.value;
  Future<String?> hint(String id) => _read('hint:$id');
  Future<String?> match(ParsedSmsTransaction p) async {
    final key = identity(p);
    return key == null ? null : _read('account-link:$key');
  }

  Future<void> offer(String id, ParsedSmsTransaction p) async {
    final key = identity(p);
    if (key != null) {
      await db
          .into(db.syncState)
          .insertOnConflictUpdate(
            SyncStateCompanion.insert(key: 'hint:$id', value: Value(key)),
          );
    }
  }

  Future<void> remember(String id, String accountId) async {
    final key = await hint(id);
    if (key == null) return;
    final account =
        await (db.select(db.accounts)..where(
              (r) => r.id.equals(accountId) & r.isArchived.equals(false),
            ))
            .getSingleOrNull();
    if (account == null || account.type == 'cash' || account.type == 'wallet') {
      throw const FormatException(
        'Choose a bank or card to remember this account.',
      );
    }
    if ((key.contains('debit card') && account.type != 'bank') ||
        (key.contains('credit card') && account.type != 'credit_card')) {
      throw const FormatException('Check the account type for this card.');
    }
    await db
        .into(db.syncState)
        .insertOnConflictUpdate(
          SyncStateCompanion.insert(
            key: 'account-link:$key',
            value: Value(accountId),
            checkpointAt: Value(DateTime.now()),
          ),
        );
  }
}
