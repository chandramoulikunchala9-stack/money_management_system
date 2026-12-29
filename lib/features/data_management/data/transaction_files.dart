import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';
import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';

class TransactionFiles {
  TransactionFiles(this.db);
  final AppDatabase db;
  static const maxSize = 8 * 1024 * 1024;
  static const _headers = [
    'id',
    'date',
    'direction',
    'amount_paise',
    'description',
    'account',
    'category',
    'status',
    'excluded',
    'note',
  ];
  static final _csv = Csv(autoDetect: false, addBom: true);

  Future<Uint8List> exportCsv() async {
    final entries = db.transactions;
    final accounts = db.accounts;
    final categories = db.categories;
    final rows = await (db.select(entries).join([
      innerJoin(accounts, accounts.id.equalsExp(entries.accountId)),
      leftOuterJoin(categories, categories.id.equalsExp(entries.categoryId)),
    ])..orderBy([OrderingTerm.desc(entries.occurredAt)])).get();
    return Uint8List.fromList(
      utf8.encode(
        _csv.encode([
          _headers,
          for (final row in rows)
            [
              row.readTable(entries).id,
              row.readTable(entries).occurredAt.toIso8601String(),
              row.readTable(entries).direction,
              row.readTable(entries).amountPaise,
              _quote(row.readTable(entries).description),
              _quote(row.readTable(accounts).name),
              _quote(row.readTableOrNull(categories)?.name ?? ''),
              row.readTable(entries).status,
              row.readTable(entries).isExcluded ||
                      row.readTable(entries).needsReview
                  ? '1'
                  : '0',
              _quote(row.readTable(entries).note ?? ''),
            ],
        ]),
      ),
    );
  }

  Future<({int imported, int skipped})> importCsv(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > maxSize) {
      throw const FormatException('Select a CSV under 8 MB.');
    }
    final content = utf8.decode(bytes).replaceFirst(RegExp(r'^\uFEFF'), '');
    final rows = _csv.decode(content);
    if (rows.isEmpty) throw const FormatException('The CSV is empty.');
    final headers = rows.first
        .map((value) => value.toString().trim().toLowerCase())
        .toList();
    for (final field in ['date', 'direction', 'amount_paise', 'description']) {
      if (!headers.contains(field)) {
        throw FormatException('CSV is missing the $field column.');
      }
    }
    return db.transaction(() async {
      final accounts = await db.select(db.accounts).get();
      final categories = await db.select(db.categories).get();
      final fallback = accounts
          .where((row) => row.id == 'cash-account')
          .firstOrNull;
      var imported = 0;
      var skipped = 0;
      for (var index = 1; index < rows.length; index++) {
        final row = rows[index];
        String field(String name) {
          final column = headers.indexOf(name);
          return column < 0 || column >= row.length
              ? ''
              : row[column].toString();
        }

        final direction = field('direction').trim();
        if (direction == 'transfer_in' || direction == 'transfer_out') {
          skipped++;
          continue;
        }
        final amount = int.tryParse(field('amount_paise').trim());
        final rawDate = field('date').trim();
        final parts = RegExp(r'^(\d{4})-?(\d{2})-?(\d{2})(?:$|[T ])')
            .firstMatch(rawDate);
        final date = DateTime.tryParse(rawDate)?.toLocal();
        if (parts == null ||
            !validDay(
              int.parse(parts[1]!),
              int.parse(parts[2]!),
              int.parse(parts[3]!),
            )) {
          throw FormatException('Invalid calendar date in row ${index + 1}.');
        }
        final description = _unquote(field('description')).trim();
        if (amount == null ||
            amount <= 0 ||
            amount > 99999999999999 ||
            date == null ||
            date.year < 1900 ||
            date.year > 2200 ||
            description.isEmpty ||
            description.length > 240 ||
            !['expense', 'income', 'refund'].contains(direction)) {
          throw FormatException(
            'Invalid date, direction, amount or description in row ${index + 1}.',
          );
        }
        final name = _unquote(field('account')).trim().toLowerCase();
        final account =
            accounts
                .where((row) => row.name.toLowerCase() == name)
                .firstOrNull ??
            fallback ??
            accounts.where((row) => !row.isArchived).firstOrNull;
        if (account == null) {
          throw const FormatException('Create an account before importing.');
        }
        final categoryName = _unquote(field('category')).trim().toLowerCase();
        final category = categories
            .where(
              (row) =>
                  row.name.toLowerCase() == categoryName &&
                  row.kind == (direction == 'expense' ? 'expense' : 'income'),
            )
            .firstOrNull;
        final state = field('status').trim().toLowerCase();
        final exclude = field('excluded').trim().toLowerCase();
        if (!['', 'posted', 'pending', 'reversed', 'failed'].contains(state) ||
            !['', '1', '0', 'true', 'false', 'yes', 'no'].contains(exclude)) {
          throw FormatException(
            'Unknown status or exclusion in row ${index + 1}.',
          );
        }
        final status = state.isEmpty ? 'posted' : state;
        final note = _unquote(field('note'));
        final incomingId = field('id').trim();
        final digest = sha256.convert(
          utf8.encode(
            jsonEncode([
              date.toIso8601String(),
              direction,
              amount,
              description,
              account.id,
              if (note.isNotEmpty) note,
              if (category != null) category.id,
              if (status != "posted") status,
            ]),
          ),
        );
        final id =
            incomingId.isEmpty ||
                !RegExp(r'^[\w-]{1,100}$').hasMatch(incomingId)
            ? 'csv-$digest'
            : incomingId;
        final existing = await (db.select(
          db.transactions,
        )..where((row) => row.id.equals(id))).getSingleOrNull();
        if (existing != null) {
          skipped++;
          continue;
        }
        final excluded =
            ['1', 'true', 'yes'].contains(exclude) || status != 'posted';
        final day = DateTime(date.year, date.month, date.day);
        final tx = db.transactions;
        final matches = excluded
            ? <Transaction>[]
            : await (db.select(tx)..where(
                    (r) =>
                        r.accountId.equals(account.id) &
                        r.amountPaise.equals(amount) &
                        r.direction.equals(direction) &
                        r.source.equals('csv').not() &
                        r.status.equals('posted') &
                        r.isExcluded.equals(false) &
                        r.occurredAt.isBiggerOrEqualValue(day) &
                        r.occurredAt.isSmallerThanValue(
                          DateTime(date.year, date.month, date.day + 1),
                        ),
                  ))
                  .get();
        final unknown = name.isNotEmpty && account.name.toLowerCase() != name;
        final now = DateTime.now();
        await db
            .into(db.transactions)
            .insert(
              TransactionsCompanion.insert(
                id: id,
                accountId: account.id,
                categoryId: Value(category?.id),
                amountPaise: amount,
                direction: direction,
                description: description,
                status: Value(status),
                source: const Value('csv'),
                isExcluded: Value(excluded),
                needsReview: Value(
                  !excluded && (unknown || matches.isNotEmpty),
                ),
                reviewReason: Value(
                  unknown
                      ? 'Choose account'
                      : matches.isNotEmpty
                      ? 'Possible duplicate'
                      : null,
                ),
                possibleDuplicateId: Value(
                  matches.length == 1 ? matches.single.id : null,
                ),
                occurredAt: date,
                note: Value(note.isEmpty ? null : note),
                createdAt: now,
                updatedAt: now,
              ),
            );
        imported++;
      }
      return (imported: imported, skipped: skipped);
    });
  }

  static bool validDay(int y, int m, int d) {
    final value = DateTime(y, m, d);
    return value.year == y && value.month == m && value.day == d;
  }

  static final _formula = RegExp(r"^[=+@\-'\t\r\n]");
  static String _quote(String text) =>
      _formula.hasMatch(text.trimLeft()) ? "'$text" : text;
  static String _unquote(String text) =>
      text.startsWith("'") && _formula.hasMatch(text.substring(1).trimLeft())
      ? text.substring(1)
      : text;
}
