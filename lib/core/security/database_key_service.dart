import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DatabaseKeyService {
  DatabaseKeyService({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _storageKey = 'money_matters_database_key_v1';
  final FlutterSecureStorage _storage;

  Future<String> loadOrCreateHexKey() async {
    final existing = await _storage.read(key: _storageKey);
    if (existing != null && existing.length == 64) return existing;

    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final key = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    await _storage.write(
      key: _storageKey,
      value: key,
      aOptions: const AndroidOptions(resetOnError: true),
    );
    return key;
  }

  Future<String?> exportRecoveryKey() async {
    final key = await _storage.read(key: _storageKey);
    if (key == null) return null;
    return base64Url.encode(utf8.encode(key));
  }
}
