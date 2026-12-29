import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:permission_handler/permission_handler.dart';

import 'dart:io';

import 'package:money_matters/features/imports/data/category_prompts.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class SmsIntelligenceScreen extends ConsumerStatefulWidget {
  const SmsIntelligenceScreen({super.key});
  @override
  ConsumerState<SmsIntelligenceScreen> createState() => _SourcesState();
}

class _SourcesState extends ConsumerState<SmsIntelligenceScreen> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String? busy, feedback;
  Future<void> _notifications() async {
    if (!await _consent(
      'Show category reminders?',
      'Android can show a notification for a new payee when Money Matters is closed. Tap it to choose a category after unlocking. No amount or payee appears on the notification.',
      'Continue',
    )) {
      return;
    }
    final status = await Permission.notification.request();
    if (!mounted) return;
    if (status.isPermanentlyDenied) await openAppSettings();
    if (mounted) {
      setState(
        () => feedback = status.isGranted ? 'Category notifications enabled.' : 'Notifications are off. You can still choose categories in the app.',
      );
    }
  }

  bool error = false;

  Future<bool> _consent(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _run(
    String label,
    Future<SmsImportSummary?> Function() run,
  ) async {
    if (busy != null) return;
    setState(() {
      busy = label;
      feedback = null;
      error = false;
    });
    try {
      final data = await run();
      if (mounted && data != null) {
        setState(
          () => feedback =
              '${data.scanned} checked · ${data.imported} new · ${data.duplicates} matched · ${data.needsReview} to review · ${data.ignored} ignored',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = true;
          feedback = e is FormatException
              ? e.message
              : e is PlatformException && e.code == 'gmail'
              ? 'Gmail authorization failed. Check Google Play services and the Android OAuth configuration. You can paste an alert instead.'
              : 'Could not finish. Check access and connectivity, then retry. Saved entries will be matched.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = null);
        if (feedback != null && _scroll.hasClients) {
          await _scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 230),
            curve: Curves.easeOut,
          );
        }
      }
    }
  }

  Future<SmsImportSummary?> _sms() async {
    if (!await _consent(
      'Scan SMS inbox?',
      'Money Matters reads your inbox to find bank alerts and watches for new SMS. Processing stays on this device. Only extracted fields and matching metadata are saved. Turn access off in Android settings.',
      'Continue',
    )) {
      return null;
    }
    final status = await Permission.sms.request();
    if (!mounted) return null;
    ref.invalidate(smsPermissionProvider);
    if (!status.isGranted) {
      if (status.isPermanentlyDenied) await openAppSettings();
      throw const FormatException(
        'SMS access is off. You can still use files or email.',
      );
    }
    return ref.read(smsImportServiceProvider).importHistory();
  }

  Future<SmsImportSummary?> _audit() async {
    if (!await _consent(
      'Recheck earlier SMS?',
      'Read matching SMS again and move questionable automatic entries outside totals for review. No payments are deleted. Previously edited entries and payments confirmed by other sources are skipped.',
      'Recheck',
    )) {
      return null;
    }
    if (!mounted) return null;
    return ref.read(smsImportServiceProvider).recheckHistory();
  }

  Future<SmsImportSummary?> _gmail() async {
    if (!await _consent(
      'Connect Gmail?',
      'Google grants read-only access to your mailbox. Money Matters searches for payment alerts from the last 30 days and checks for new alerts on later opens. Email text is processed on this device. New email-only entries wait for review. You can stop sync here.',
      'Continue to Google',
    )) {
      return null;
    }
    if (!mounted) return null;
    return ref.read(sourceSyncProvider).syncGmail(interactive: true);
  }

  Future<SmsImportSummary?> _paste() async {
    var text = '';
    final body = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste one alert'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Paste the payment text from any email. Remove personal details and verification codes.',
            ),
            const SizedBox(height: 14),
            TextField(
              minLines: 4,
              maxLines: 8,
              maxLength: 8000,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                hintText: '₹450 debited from account XX1234 to…',
              ),
              onChanged: (v) => text = v,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, text.trim()),
            child: const Text('Check alert'),
          ),
        ],
      ),
    );
    if (body == null || body.isEmpty || !mounted) return null;
    final result = await ref
        .read(smsImportServiceProvider)
        .processMessage(
          RawSms(
            id: 'paste',
            sender: 'Email',
            body: body,
            receivedAt: DateTime.now(),
            source: 'email',
          ),
        );
    if (result.ignored) {
      throw const FormatException(
        'No supported transaction found. Check the amount and debit or credit wording.',
      );
    }
    return const SmsImportSummary().add(result);
  }

  Future<SmsImportSummary?> _apps() async {
    final settings = await ref.read(notificationSettingsProvider.future);
    if (!mounted) return null;
    final chosen = {...settings.enabled};
    final save = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => FractionallySizedBox(
          heightFactor: 0.88,
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose payment apps',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Android grants access to all notifications. Money Matters filters by your selection first. Matching text waits in an encrypted queue until processed. Deselecting an app clears its pending alerts.',
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    children: [
                      for (final app in settings.apps.entries)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(app.value),
                          value: chosen.contains(app.key),
                          onChanged: (v) => refresh(() {
                            if (v == true) {
                              chosen.add(app.key);
                            } else {
                              chosen.remove(app.key);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(
                    settings.granted || chosen.isEmpty
                        ? 'Save selection'
                        : 'Continue to Android settings',
                  ),
                ),
                if (settings.granted)
                  TextButton(
                    onPressed: () =>
                        importChannel.invokeMethod<void>('settings'),
                    child: const Text('Manage notification access'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (save != true || !mounted) return null;
    await importChannel.invokeMethod<void>('select', chosen.toList());
    if (mounted) ref.invalidate(notificationSettingsProvider);
    if (chosen.isNotEmpty && !settings.granted) {
      await importChannel.invokeMethod<void>('settings');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sms = ref.watch(smsPermissionProvider).value?.isGranted == true;
    final counts = ref.watch(smsReviewQueueProvider);
    final total = counts.value?.length ?? 0;
    final state = ref.watch(notificationSettingsProvider).value;
    final info = ref.watch(syncInfoProvider).value;
    final gmail = info?['gmail'];
    final theme = Theme.of(context);
    final active = state?.granted == true && state!.enabled.isNotEmpty;
    String stamp(String key) {
      final date = info?[key]?.checkpointAt;
      return date == null
          ? ''
          : ' · ${DateFormat.MMMd().add_jm().format(date)}';
    }

    VoidCallback? run(String name, Future<SmsImportSummary?> Function() fn) =>
        busy == null ? () => _run(name, fn) : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import & sync'),
        actions: [
          IconButton(
            tooltip: 'Privacy and security',
            onPressed: () => context.push('/more/privacy'),
            icon: const Icon(Icons.shield_outlined),
          ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
        children: [
          Panel(
            child: MenuRow(
              Icons.fact_check_outlined,
              counts.hasError
                  ? 'Review unavailable'
                  : total == 0
                  ? 'Review imports'
                  : '$total to review',
              total == 0
                  ? 'Check uncertain payments and matches.'
                  : 'Awaiting a decision before counting.',
              () => context.push('/more/sms/review'),
            ),
          ),
          if (busy != null) ...[
            const SizedBox(height: 16),
            Text(busy!),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          if (feedback != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                feedback!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: error
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                ),
              ),
            ),
          const BlockTitle('Automatic imports'),
          Panel(
            child: Column(
              children: [
                MenuRow(
                  Icons.sms_outlined,
                  'Bank SMS',
                  sms
                      ? 'Scan inbox${stamp("sms-inbox")}'
                      : 'Allow access and scan your inbox',
                  run('Checking SMS…', _sms),
                ),
                if (sms) ...[
                  const Divider(indent: 72),
                  MenuRow(
                    Icons.manage_search_rounded,
                    'Recheck earlier SMS',
                    'Flag possible reminders and account errors',
                    run('Rechecking earlier SMS…', _audit),
                  ),
                ],
                const Divider(indent: 72),
                MenuRow(
                  Icons.notifications_none_rounded,
                  'App notifications',
                  active
                      ? '${state.enabled.length} selected${stamp("notification")}'
                      : 'Choose banking, UPI and mail apps',
                  run('Updating access…', _apps),
                ),
                if (state?.missed == true)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Some queued alerts were missed. Check a bank statement.',
                    ),
                  ),
                const Divider(indent: 72),
                MenuRow(
                  Icons.mail_outline_rounded,
                  'Gmail',
                  gmail == null
                      ? 'Connect read-only email alerts'
                      : gmail.value == 'ok'
                      ? 'Sync again${stamp("gmail")}'
                      : '${gmail.value} · Retry',
                  run('Checking Gmail…', _gmail),
                ),
                if (gmail != null)
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () async {
                          if (await _consent(
                                'Stop Gmail sync?',
                                'Previously imported entries stay in the ledger. To revoke Google access too, open your Google connections.',
                                'Stop sync',
                              ) &&
                              mounted) {
                            await ref.read(sourceSyncProvider).disconnect();
                          }
                        },
                        child: const Text('Stop sync'),
                      ),
                      TextButton(
                        onPressed: () =>
                            importChannel.invokeMethod<void>('googleSettings'),
                        child: const Text('Google access'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const BlockTitle('Payment categories'),
          Panel(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Ask for new payees'),
                  subtitle: const Text(
                    'Choose once for each merchant or UPI ID.',
                  ),
                  value: ref.watch(promptPreferenceProvider).value ?? true,
                  onChanged: (v) async {
                    await CategoryPrompts(ref.read(databaseProvider)).enable(v);
                    if (v && mounted && Platform.isAndroid) {
                      await _notifications();
                    }
                  },
                ),
                if (Platform.isAndroid &&
                    (ref.watch(promptPreferenceProvider).value ?? true)) ...[
                  const Divider(),
                  MenuRow(
                    Icons.notifications_active_outlined,
                    'Background reminders',
                    'Allow Android to notify you when the app is closed.',
                    _notifications,
                  ),
                ],
              ],
            ),
          ),
          const BlockTitle('Import once'),
          Panel(
            child: Column(
              children: [
                MenuRow(
                  Icons.account_balance_outlined,
                  'Bank statement',
                  'Preview and match PDF or CSV rows',
                  busy == null ? () => context.push('/more/statement') : null,
                ),
                const Divider(indent: 72),
                MenuRow(
                  Icons.content_paste_rounded,
                  'Paste email alert',
                  'Use text from any email provider',
                  run('Checking alert…', _paste),
                ),
                const Divider(indent: 72),
                MenuRow(
                  Icons.folder_open_rounded,
                  'Backup and reports',
                  'Restore a backup or import a ledger CSV',
                  busy == null ? () => context.push('/more/data') : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'You control each source. The ledger stores extracted transaction details and matching metadata. Review uncertain entries before including them in reports.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
