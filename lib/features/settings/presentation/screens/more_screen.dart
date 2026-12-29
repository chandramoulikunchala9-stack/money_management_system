import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String title, String subtitle, String path) =>
        MenuRow(icon, title, subtitle, () => context.push('/more/$path'));
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        children: [
          Panel(
            child: Column(
              children: [
                item(
                  Icons.sync_rounded,
                  'Import & sync',
                  'SMS, email, app alerts and statements',
                  'sms',
                ),
                const Divider(indent: 72),
                item(
                  Icons.fact_check_outlined,
                  'Review imports',
                  'Resolve uncertain entries and matches',
                  'sms/review',
                ),
              ],
            ),
          ),
          const BlockTitle('Your money'),
          Panel(
            child: Column(
              children: [
                item(
                  Icons.account_balance_wallet_outlined,
                  'Accounts',
                  'Balances, cards and archived accounts',
                  'accounts',
                ),
                item(
                  Icons.category_outlined,
                  'Categories',
                  'Organize income and spending',
                  'categories',
                ),
                item(
                  Icons.auto_awesome_outlined,
                  'Assistant',
                  'Ask about your ledger',
                  'assistant',
                ),
              ],
            ),
          ),
          const BlockTitle('Data and preferences'),
          Panel(
            child: Column(
              children: [
                item(
                  Icons.folder_outlined,
                  'Backup and reports',
                  'Encrypted backups, CSV and PDF',
                  'data',
                ),
                item(
                  Icons.lock_outline_rounded,
                  'Privacy and security',
                  'Device lock and data access',
                  'privacy',
                ),
                item(
                  Icons.tune_rounded,
                  'Assistant settings',
                  'Learning and cloud access',
                  'assistant-settings',
                ),
                item(
                  Icons.contrast_rounded,
                  'Preferences',
                  'Light and dark themes',
                  'preferences',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
