import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/core/security/app_lock.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:permission_handler/permission_handler.dart';

class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  bool _busy = false;

  Future<void> _changeLock(bool enabled) async {
    setState(() => _busy = true);
    try {
      await ref.read(appLockProvider.notifier).setEnabled(enabled);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Set up an Android screen lock and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy and security')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            inset: 12,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Require device unlock'),
              subtitle: const Text(
                'Use Android biometrics, PIN, pattern, or password to open your ledger.',
              ),
              value: lock.value?.enabled ?? false,
              onChanged: _busy || !lock.hasValue ? null : _changeLock,
            ),
          ),
          const BlockTitle('Access controls'),
          Panel(
            inset: 12,
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Import permissions'),
                  subtitle: const Text(
                    'Choose notification sources or disconnect Gmail.',
                  ),
                  onTap: () => context.push('/more/sms'),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.sms_outlined),
                  title: const Text('Manage SMS permission'),
                  subtitle: const Text('Change access in Android settings.'),
                  onTap: openAppSettings,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.key_outlined),
                  title: const Text('Manage cloud access'),
                  subtitle: const Text(
                    'Disable cloud explanations or remove saved API keys.',
                  ),
                  onTap: () => context.push('/more/assistant-settings'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'How your data is handled',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          const Text(
            'The ledger is encrypted on this device. SMS, email, app alerts and statements are parsed here. Only extracted details and matching metadata enter the ledger. Selected alerts can wait in an encrypted queue for up to seven days.',
          ),
          const SizedBox(height: 12),
          const Text(
            'Gmail sync uses Google’s read-only mailbox permission. It searches for payment alerts. You can stop syncing under Import & sync and revoke access in your Google Account.',
          ),
          const SizedBox(height: 12),
          const Text(
            'Cloud explanations require setup and your approval for each request. The provider receives your question and selected financial totals. The app sends no SMS bodies, account records, or ledger rows.',
          ),
          const SizedBox(height: 12),
          const Text(
            'You choose where to save backups and exports. CSV and PDF exports are readable files. Uninstalling removes the app’s local database.',
          ),
        ],
      ),
    );
  }
}
