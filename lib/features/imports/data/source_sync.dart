import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/imports/data/gmail_import.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

const importChannel = MethodChannel('com.moneymatters/imports');

final sourceSyncProvider = Provider(
  (ref) => SourceSync(
    ref.watch(databaseProvider),
    ref.watch(smsImportServiceProvider),
  ),
);
final notificationSettingsProvider = FutureProvider.autoDispose((ref) async {
  final data = Platform.isAndroid
      ? await importChannel.invokeMapMethod<String, dynamic>('access')
      : null;
  return (
    granted: data?['access'] == true,
    missed: data?['missed'] == true,
    apps: Map<String, String>.from(data?['apps'] ?? {}),
    enabled: Set<String>.from(data?['enabled'] ?? []),
  );
});
final syncInfoProvider = StreamProvider.autoDispose((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .select(db.syncState)
      .watch()
      .map((rows) => {for (final row in rows) row.key: row});
});
final sourceHistoryProvider = StreamProvider.autoDispose
    .family<List<SmsRecord>, String>((ref, id) {
      final db = ref.watch(databaseProvider);
      return (db.select(
        db.smsRecords,
      )..where((r) => r.parsedTransactionId.equals(id))).watch();
    });

String sourceLabel(String source) => switch (source) {
  'sms' => 'SMS',
  'gmail' => 'Gmail',
  'notification' => 'App alert',
  'email' => 'Email',
  'statement' => 'Bank CSV',
  'pdf' => 'Bank PDF',
  'transfer' || 'counterpart' => 'Transfer',
  'csv' => 'CSV',
  _ => 'Manual',
};

class SourceSync {
  SourceSync(this.db, this.service);
  final AppDatabase db;
  final SmsImportService service;
  bool _draining = false, _requested = false, _syncing = false;
  int _generation = 0;
  Future<void> drain() async {
    _requested = true;
    if (_draining) return;
    _draining = true;
    try {
      while (_requested) {
        _requested = false;
        final items =
            await importChannel.invokeListMethod<Object?>('read') ?? [];
        final done = <String>[];
        for (final item in items) {
          final raw = RawSms.fromMap(item as Map<Object?, Object?>);
          await service.processMessage(
            RawSms(
              id: raw.id,
              body: raw.body,
              sender: raw.sender,
              receivedAt: raw.receivedAt,
              source: 'notification',
            ),
          );
          done.add(raw.id);
        }
        if (done.isNotEmpty) {
          await importChannel.invokeMethod<void>('ack', done);
          await _mark('notification', 'ok', DateTime.now());
        }
      }
    } finally {
      _draining = false;
    }
  }

  Future<void> _mark(String key, String value, DateTime? when) => db
      .into(db.syncState)
      .insertOnConflictUpdate(
        SyncStateCompanion.insert(
          key: key,
          value: Value(value),
          checkpointAt: Value(when),
        ),
      );

  Future<void> disconnect() async {
    _generation++;
    await (db.delete(db.syncState)..where((r) => r.key.equals('gmail'))).go();
  }

  Future<SmsImportSummary?> syncGmail({required bool interactive}) async {
    if (_syncing) return null;
    _syncing = true;
    final generation = _generation;
    final client = http.Client();
    final now = DateTime.now();
    DateTime? prior;
    try {
      final previous = await (db.select(
        db.syncState,
      )..where((r) => r.key.equals('gmail'))).getSingleOrNull();
      prior = previous?.checkpointAt;
      if (!interactive &&
          (prior == null || now.difference(prior).inMinutes < 15)) {
        return null;
      }
      final token = await importChannel.invokeMethod<String>(
        'gmail',
        interactive,
      );
      if (generation != _generation) return null;
      if (token == null) {
        if (!interactive) await _mark('gmail', 'Reconnect Gmail', prior);
        return null;
      }
      final since = interactive
          ? now.subtract(const Duration(days: 30))
          : prior!.subtract(const Duration(minutes: 5));
      var summary = const SmsImportSummary();
      await for (final raw in GmailImport(
        client,
      ).alerts(token, since, active: () => generation == _generation)) {
        if (generation != _generation) return null;
        summary = summary.add(await service.processMessage(raw));
      }
      if (generation != _generation) return null;
      await _mark('gmail', 'ok', now);
      return summary;
    } catch (_) {
      if (prior != null && generation == _generation) {
        await _mark('gmail', 'Sync incomplete', prior);
      }
      rethrow;
    } finally {
      client.close();
      _syncing = false;
    }
  }
}
