import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DatabaseKeyService {
  DatabaseKeyService({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _storageKey = 'money_matters_database_key_v1';
  final FlutterSecureStorage _storage;

  Future<String> loadOrCreateHexKey({bool databaseExists = false}) async {
    final existing = await _storage.read(key: _storageKey);
    if (existing != null && RegExp(r'^[a-f0-9]{64}$').hasMatch(existing)) {
      return existing;
    }
    if (databaseExists || existing != null) {
      throw StateError('The local database key is unavailable.');
    }

    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final key = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    await _storage.write(key: _storageKey, value: key);
    return key;
  }
}
