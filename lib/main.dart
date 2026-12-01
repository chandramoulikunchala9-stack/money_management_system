import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/app/bootstrap.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/presentation/sms_lifecycle.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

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
