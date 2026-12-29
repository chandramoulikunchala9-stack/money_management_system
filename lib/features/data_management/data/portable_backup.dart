import 'dart:convert';
import 'dart:isolate';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';

class PortableBackup {
  PortableBackup(this.db);
  final AppDatabase db;
  static const maxSize = 20 * 1024 * 1024;
  static const _tag = 'Money Matters backup v1';
  static const _tables = [
    'accounts',
    'categories',
    'merchants',
    'merchant_rules',
    'sms_records',
    'transactions',
    'budgets',
    'recurring_transactions',
    'savings_goals',
    'tags',
    'transaction_tags',
  ];

  Future<Uint8List> export(String password) async {
    if (password.length < 12) {
      throw const FormatException('Use at least 12 characters.');
    }
    final snapshot = await db.transaction(
      () async => {
        'schema': db.schemaVersion,
        'tables': {
          for (final table in _tables)
            table:
                (await db
                        .customSelect(
                          table == 'sms_records'
                              ? 'SELECT id, source, fingerprint, sender, NULL AS message_body, received_at, '
                                    'processed_at, parse_status, parsed_transaction_id, failure_reason FROM sms_records'
                              : 'SELECT * FROM "$table"',
                        )
                        .get())
                    .map((row) => row.data)
                    .toList(),
        },
      },
    );
    final data = jsonEncode(snapshot);
    final bytes = await _encryptOffThread(data, password);
    if (bytes.length > maxSize) {
      throw const FormatException('Backup exceeds the file size limit.');
    }
    return bytes;
  }

  Future<void> restore(Uint8List bytes, String password) async {
    if (bytes.isEmpty || bytes.length > maxSize) {
      throw const FormatException('Select a valid Money Matters backup.');
    }
    final decoded = await _decryptOffThread(bytes, password);
    if (decoded is! Map ||
        ![1, db.schemaVersion].contains(decoded['schema']) ||
        decoded['tables'] is! Map) {
      throw const FormatException(
        'This backup format is incompatible with this app.',
      );
    }
    final snapshot = decoded['tables'] as Map;
    await db.transaction(() async {
      final columns = <String, Set<String>>{};
      for (final table in _tables) {
        columns[table] =
            (await db.customSelect('PRAGMA table_info("$table")').get())
                .map((column) => column.read<String>('name'))
                .toSet();
      }
      await db.customStatement('PRAGMA defer_foreign_keys = ON');
      await db.batch((batch) {
        for (final table in _tables.reversed) {
          batch.customStatement('DELETE FROM "$table"');
        }
        for (final table in _tables) {
          final rows = snapshot[table];
          if (rows is! List) {
            throw const FormatException('Backup is missing required records.');
          }
          for (final row in rows) {
            if (decoded['schema'] == 1 && row is Map) {
              if (table == 'sms_records') row['source'] = 'sms';
              if (table == 'transactions') {
                row.addAll({
                  'review_reason': null,
                  'possible_duplicate_id': null,
                  'review_before_transfer': 0,
                });
              }
            }
            if (row is! Map ||
                row.length != columns[table]!.length ||
                row.keys.any((key) => !columns[table]!.contains(key))) {
              throw const FormatException(
                'Backup records do not match this app version.',
              );
            }
            final fields = row.keys.map((column) => '"$column"').join(', ');
            final markers = List.filled(row.length, '?').join(', ');
            batch.customStatement(
              'INSERT INTO "$table" ($fields) VALUES ($markers)',
              row.values.toList(),
            );
          }
        }
      });
      // Re-establish catch-up explicitly on the destination device.
      await (db.delete(db.syncState)..where(
            (row) =>
                row.key.isIn(['sms-inbox', 'gmail', 'notification']) |
                row.key.like('category:%') |
                row.key.like('hint:%') |
                row.key.like('account-link:%'),
          ))
          .go();
      if ((await db.customSelect('PRAGMA foreign_key_check').get())
          .isNotEmpty) {
        throw const FormatException('Backup contains inconsistent records.');
      }
      db.markTablesUpdated(db.allTables.toSet());
    });
  }

  static final _cipher = AesGcm.with256bits();

  static Future<Uint8List> _encryptOffThread(String data, String password) =>
      Isolate.run(() => _encrypt(data, password));

  static Future<Object?> _decryptOffThread(Uint8List data, String password) =>
      Isolate.run(() => _decrypt(data, password));

  static Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKeyFromPassword(password: password, nonce: salt);

  static Future<Uint8List> _encrypt(String data, String password) async {
    final salt = SecretKeyData.random(length: 16).bytes;
    final box = await _cipher.encrypt(
      utf8.encode(data),
      secretKey: await _key(password, salt),
      aad: utf8.encode(_tag),
    );
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': _tag,
          'salt': base64Encode(salt),
          'data': base64Encode(box.concatenation()),
        }),
      ),
    );
  }

  static Future<Object?> _decrypt(Uint8List bytes, String password) async {
    try {
      final envelope = jsonDecode(utf8.decode(bytes)) as Map;
      if (envelope['format'] != _tag) throw const FormatException();
      final salt = base64Decode(envelope['salt'] as String);
      if (salt.length != 16) throw const FormatException();
      final box = SecretBox.fromConcatenation(
        base64Decode(envelope['data'] as String),
        nonceLength: _cipher.nonceLength,
        macLength: _cipher.macAlgorithm.macLength,
      );
      return jsonDecode(
        utf8.decode(
          await _cipher.decrypt(
            box,
            secretKey: await _key(password, salt),
            aad: utf8.encode(_tag),
          ),
        ),
      );
    } on Object {
      throw const FormatException(
        'Could not open backup. Check the file and passphrase.',
      );
    }
  }
}
