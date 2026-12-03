import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _NavigationItem(
            icon: Icons.account_balance_outlined,
            title: 'Accounts',
            subtitle: 'Bank, cash, wallet, and credit-card balances',
            onTap: () => context.push('/more/accounts'),
          ),
          const Divider(indent: 72),
          _NavigationItem(
            icon: Icons.label_outline,
            title: 'Categories',
            subtitle: 'Organize expenses and income',
            onTap: () => context.push('/more/categories'),
          ),
          _NavigationItem(
            icon: Icons.notifications_outlined,
            title: 'Payment notifications',
            subtitle: 'Optional payment detection and review',
            onTap: () => context.push('/more/payment-notifications'),
          ),
          _NavigationItem(
            icon: Icons.sms_outlined,
            title: 'SMS intelligence',
            subtitle: 'Import status, permissions, and review queue',
            onTap: () => context.push('/more/sms'),
          ),
          _NavigationItem(
            icon: Icons.auto_awesome_outlined,
            title: 'Assistant',
            subtitle: 'Ask questions about your ledger',
            onTap: () => context.push('/more/assistant'),
          ),
          _NavigationItem(
            icon: Icons.tune,
            title: 'Assistant settings',
            subtitle: 'On-device learning and optional cloud provider',
            onTap: () => context.push('/more/assistant-settings'),
          ),
          const Divider(indent: 72),
          _NavigationItem(
            icon: Icons.backup_outlined,
            title: 'Backup and reports',
            subtitle: 'Encrypted backup, CSV, and PDF',
            onTap: () => context.push('/more/data'),
          ),
          _NavigationItem(
            icon: Icons.security_outlined,
            title: 'Privacy and security',
            subtitle: 'App lock, biometrics, and data controls',
            onTap: () => context.push('/more/privacy'),
          ),
          _NavigationItem(
            icon: Icons.settings_outlined,
            title: 'Preferences',
            subtitle: 'Appearance and ledger currency',
            onTap: () => context.push('/more/preferences'),
          ),
        ],
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minVerticalPadding: 12,
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
