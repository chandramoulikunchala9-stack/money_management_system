import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_import_service.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';
import 'package:permission_handler/permission_handler.dart';

final smsPlatformProvider = Provider<SmsPlatformService>(
  (ref) => SmsPlatformService(),
);

final smsImportServiceProvider = Provider<SmsImportService>(
  (ref) => SmsImportService(
    ref.watch(databaseProvider),
    ref.watch(smsPlatformProvider),
  ),
);

final smsPermissionProvider = FutureProvider<PermissionStatus>(
  (ref) => Permission.sms.status,
);

final smsReviewQueueProvider = StreamProvider<List<LedgerTransaction>>((ref) {
  return ref
      .watch(transactionRepositoryProvider)
      .watchAll(const TransactionFilter(needsReview: true));
});
