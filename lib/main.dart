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
  final database = await openAppDatabase();
  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(database)],
      child: const SmsLifecycle(child: MoneyMattersBootstrap()),
    ),
  );
}
