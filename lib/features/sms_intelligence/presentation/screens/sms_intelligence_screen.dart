import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:permission_handler/permission_handler.dart';

class SmsIntelligenceScreen extends ConsumerStatefulWidget {
  const SmsIntelligenceScreen({super.key});

  @override
  ConsumerState<SmsIntelligenceScreen> createState() =>
      _SmsIntelligenceScreenState();
}

class _SmsIntelligenceScreenState extends ConsumerState<SmsIntelligenceScreen> {
  SmsImportSummary? _lastImport;
  var _scanning = false;

  Future<void> _scan() async {
    final permission = await Permission.sms.request();
    if (!mounted) return;
    ref.invalidate(smsPermissionProvider);
    if (!permission.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'SMS permission is needed to find bank transactions.',
            ),
            action: permission.isPermanentlyDenied
                ? SnackBarAction(label: 'Settings', onPressed: openAppSettings)
                : null,
          ),
        );
      }
      return;
    }
    setState(() => _scanning = true);
    try {
      final summary = await ref.read(smsImportServiceProvider).importHistory();
      if (mounted) setState(() => _lastImport = summary);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('SMS scan failed. Check permission and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final permission = ref.watch(smsPermissionProvider);
    final reviewQueue = ref.watch(smsReviewQueueProvider);
    final reviewCount = reviewQueue.value?.length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('SMS intelligence')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Icon(
            Icons.sms_outlined,
            size: 44,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 18),
          Text(
            'Turn bank alerts into a private ledger',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 10),
          Text(
            'Messages are parsed on this device. OTPs and unrelated messages '
            'are ignored, and message bodies are not retained.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 28),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              permission.value?.isGranted == true
                  ? Icons.check_circle_outline
                  : Icons.lock_outline,
            ),
            title: const Text('SMS permission'),
            subtitle: Text(
              permission.when(
                loading: () => 'Checking…',
                error: (error, stack) => 'Could not check permission',
                data: (status) => status.isGranted
                    ? 'Allowed — new bank alerts can be processed'
                    : 'Not allowed',
              ),
            ),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.fact_check_outlined),
            title: const Text('Review queue'),
            subtitle: Text(
              reviewCount == 0
                  ? 'No imported transactions need attention'
                  : '$reviewCount transaction${reviewCount == 1 ? '' : 's'} need review',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/more/sms/review'),
          ),
          if (_lastImport != null) ...[
            const SizedBox(height: 20),
            _ImportResult(summary: _lastImport!),
          ],
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.manage_search),
            label: Text(_scanning ? 'Scanning messages…' : 'Scan SMS inbox'),
          ),
          const SizedBox(height: 12),
          Text(
            'Money Matters reads SMS only after you grant permission. You can '
            'revoke access at any time in Android Settings.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ImportResult extends StatelessWidget {
  const _ImportResult({required this.summary});

  final SmsImportSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Scan complete', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            '${summary.imported} imported · ${summary.needsReview} need review · '
            '${summary.duplicates} duplicates · ${summary.ignored} ignored',
          ),
        ],
      ),
    );
  }
}
