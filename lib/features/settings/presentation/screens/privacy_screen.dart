import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/core/security/app_lock.dart';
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
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Require device unlock'),
            subtitle: const Text(
              'Use Android biometrics, PIN, pattern, or password to open your ledger.',
            ),
            value: lock.value?.enabled ?? false,
            onChanged: _busy || !lock.hasValue ? null : _changeLock,
          ),
          const Divider(height: 24),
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
          const SizedBox(height: 20),
          Text(
            'How your data is handled',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          const Text(
            'The ledger is encrypted on this device. If you grant SMS access, bank alerts are parsed on-device and only extracted details and processing metadata are kept.',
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
