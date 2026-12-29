import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';

import 'package:money_matters/features/shell/presentation/finance_widgets.dart';

final _allAccounts = StreamProvider.autoDispose(
  (ref) => ref.watch(accountRepositoryProvider).watchAll(includeArchived: true),
);

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(_allAccounts);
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
            _AccountError(onRetry: () => ref.invalidate(_allAccounts)),
        data: (items) {
          final active = items.where((a) => !a.isArchived).toList();
          final archived = items.where((a) => a.isArchived).toList();
          Widget list(List<LedgerAccount> rows) => Panel(
            child: Column(
              children: [
                for (final (i, a) in rows.indexed) ...[
                  if (i > 0) const Divider(indent: 68),
                  _AccountTile(account: a),
                ],
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
            children: [
              SummaryPanel(
                label: 'Net balance',
                amount: MoneyFormatter.format(
                  active.fold<int>(0, (total, a) => total + a.balancePaise),
                ),
                bottom: Text(
                  '${active.length} active ${active.length == 1 ? "account" : "accounts"} · Confirmed entries',
                ),
              ),
              BlockTitle(
                'Your accounts',
                action: 'Transfer',
                onTap: () => context.push('/transactions/transfer'),
              ),
              list(active),
              if (archived.isNotEmpty) ...[
                const BlockTitle('Archived'),
                list(archived),
              ],
              const SizedBox(height: 16),
              Text(
                'Balances use opening amounts and confirmed entries. Pending imports and archived accounts stay out of the net balance.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccountTile extends ConsumerWidget {
  const _AccountTile({required this.account});

  final LedgerAccount account;

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final archive = !account.isArchived;
    if (archive) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Archive ${account.name}?'),
          content: const Text(
            'This hides the account from new entries and the net balance. Its history stays in the ledger. You can restore it here.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Archive'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    try {
      await ref
          .read(accountRepositoryProvider)
          .setArchived(account.id, archived: archive);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update this account. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final detail = [
      if (account.institution != null &&
          !account.name.contains(account.institution!))
        account.institution!,
      if (account.name != account.type.label) account.type.label,
      if (account.maskedNumber != null &&
          !account.name.endsWith(account.maskedNumber!))
        '•• ${account.maskedNumber}',
      if (account.type == AccountType.creditCard &&
          account.creditLimitPaise != null)
        'Available credit ${MoneyFormatter.format(account.creditLimitPaise! + account.balancePaise)}',
      if (account.statementDay != null) 'Statement day ${account.statementDay}',
      if (account.paymentDueDay != null) 'Due day ${account.paymentDueDay}',
    ].join(' · ');
    void edit() => context.push('/more/accounts/${account.id}/edit');
    return InkWell(
      onTap: edit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 4, 16),
        child: Row(
          children: [
            Glyph(_accountIcon(account.type)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(account.name, style: theme.textTheme.titleSmall),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      MoneyFormatter.format(account.balancePaise),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: account.balancePaise < 0 ? c.error : c.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Account options',
              onSelected: (action) {
                if (action == 'edit') {
                  edit();
                } else {
                  _toggle(context, ref);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit account')),
                if (account.id != 'cash-account' || account.isArchived)
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(account.isArchived ? 'Restore' : 'Archive'),
                  ),
              ],
            ),
          ],
        ),
      ),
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
