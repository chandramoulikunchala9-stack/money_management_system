import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw StateError('databaseProvider must be overridden during bootstrap');
});
