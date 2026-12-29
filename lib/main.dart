import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/app/bootstrap.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/presentation/sms_lifecycle.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

import 'package:flutter/services.dart' show PlatformException;
import 'package:money_matters/features/imports/data/category_prompts.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';

/// The OS launches this once for a payment signal without a foreground
/// Flutter engine. Use the same parser and encrypted ledger as the UI.
@pragma('vm:entry-point')
Future<void> paymentWorker() async {
  WidgetsFlutterBinding.ensureInitialized();
  var ok = false, pending = false;
  AppDatabase? db;
  try {
    db = await openAppDatabase();
    final platform = SmsPlatformService();
    final service = SmsImportService(db, platform);
    await SourceSync(db, service).drain();
    final checkpoint = await (db.select(
      db.syncState,
    )..where((r) => r.key.equals('sms-inbox'))).getSingleOrNull();
    if (checkpoint != null) {
      try {
        final recent = await platform.scanInbox(
          since: DateTime.now().subtract(const Duration(minutes: 10)),
          limit: 500,
        );
        await service.processAll(recent);
      } on PlatformException catch (error) {
        if (error.code != 'permission_denied') rethrow;
      }
    }
    pending = (await CategoryPrompts(db).pending().get()).isNotEmpty;
    ok = true;
  } catch (_) {
    // Leave the catch-up cursor intact for the next job or foreground resume.
  } finally {
    await db?.close();
    await importChannel.invokeMethod<void>('complete', {
      'success': ok,
      'pending': pending,
    });
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrap();
  try {
    final database = await openAppDatabase();
    runApp(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: const SmsLifecycle(child: MoneyMattersBootstrap()),
      ),
    );
  } on Object {
    runApp(
      const MaterialApp(
        title: 'Money Matters',
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'The encrypted ledger could not be opened. Restart Money Matters to retry.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
