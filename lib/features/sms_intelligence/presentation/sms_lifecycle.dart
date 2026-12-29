import 'dart:async';
import 'dart:io';

import 'package:money_matters/features/imports/data/source_sync.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:money_matters/shared/providers/database_provider.dart';

class SmsLifecycle extends ConsumerStatefulWidget {
  const SmsLifecycle({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SmsLifecycle> createState() => _SmsLifecycleState();
}

class _SmsLifecycleState extends ConsumerState<SmsLifecycle> {
  AppLifecycleListener? _lifecycle;
  StreamSubscription<SmsImportOutcome>? _live;

  @override
  void initState() {
    super.initState();
    if (!Platform.isAndroid) return;
    final sync = ref.read(sourceSyncProvider);
    void resume() {
      ref.invalidate(smsPermissionProvider);
      ref.invalidate(notificationSettingsProvider);
      unawaited(
        sync.drain().catchError((Object _) {
          /* Retry the encrypted queue on resume. */
        }),
      );
      unawaited(
        sync.syncGmail(interactive: false).catchError((Object _) => null),
      );
    }

    importChannel.setMethodCallHandler((call) async {
      if (call.method == 'workerComplete' && mounted) {
        final db = ref.read(databaseProvider);
        db.markTablesUpdated(db.allTables.toSet());
      }
      if (call.method == 'available') {
        await sync.drain().catchError((Object _) {});
      }
    });
    resume();
    _lifecycle = AppLifecycleListener(onResume: resume);
    ref.listenManual(smsPermissionProvider, (_, next) {
      final status = next.asData?.value;
      if (status == null) return;
      if (!status.isGranted) {
        unawaited(_live?.cancel());
        _live = null;
        return;
      }
      final service = ref.read(smsImportServiceProvider);
      _live ??= service.liveImports.listen(
        (_) {},
        onError: (Object _) {
          // The next inbox catch-up retries messages that failed to import.
        },
      );
      unawaited(
        service.catchUp().then<void>(
          (_) {},
          onError: (Object _) {
            // The manual scan reports errors and gives the user a retry action.
          },
        ),
      );
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    if (Platform.isAndroid) importChannel.setMethodCallHandler(null);
    _lifecycle?.dispose();
    unawaited(_live?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
