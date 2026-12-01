import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Accounts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/more/accounts/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add account'),
      ),
      body: accounts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            _AccountError(onRetry: () => ref.invalidate(accountsProvider)),
        data: (items) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(indent: 56),
          itemBuilder: (context, index) => _AccountTile(account: items[index]),
        ),
      ),
    );
  }
}

class _AccountTile extends ConsumerWidget {
  const _AccountTile({required this.account});

  final LedgerAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        child: Icon(_accountIcon(account.type)),
      ),
      title: Text(account.name),
      subtitle: Text(
        [
          if (account.institution != null) account.institution!,
          account.type.label,
          if (account.type == AccountType.creditCard &&
              account.creditLimitPaise != null)
            'Available credit ${MoneyFormatter.format(account.creditLimitPaise! + account.balancePaise)}',
          if (account.statementDay != null)
            'Statement day ${account.statementDay}',
          if (account.paymentDueDay != null) 'Due day ${account.paymentDueDay}',
        ].join(' · '),
      ),
      trailing: Text(
        MoneyFormatter.format(account.balancePaise),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      onTap: () => context.push('/more/accounts/${account.id}/edit'),
      onLongPress: account.id == 'cash-account'
          ? null
          : () async {
              final messenger = ScaffoldMessenger.of(context);
              await ref
                  .read(accountRepositoryProvider)
                  .setArchived(account.id, archived: true);
              messenger.showSnackBar(
                SnackBar(content: Text('${account.name} archived')),
              );
            },
    );
  }
}

IconData _accountIcon(AccountType type) => switch (type) {
  AccountType.bank => Icons.account_balance_outlined,
  AccountType.cash => Icons.payments_outlined,
  AccountType.wallet => Icons.account_balance_wallet_outlined,
  AccountType.creditCard => Icons.credit_card,
};

class _AccountError extends StatelessWidget {
  const _AccountError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sync_problem_outlined, size: 48),
            const SizedBox(height: 16),
            const Text('Accounts could not be loaded.'),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
