import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/transactions/data/transfer_service.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';

class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({required this.transactionId, super.key});

  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transaction = ref.watch(transactionProvider(transactionId));
    return transaction.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => const Scaffold(
        body: Center(child: Text('This transaction could not be loaded.')),
      ),
      data: (item) => item == null
          ? const Scaffold(body: Center(child: Text('Transaction not found.')))
          : _TransactionDetail(transaction: item),
    );
  }
}

class _TransactionDetail extends ConsumerWidget {
  const _TransactionDetail({required this.transaction});

  final LedgerTransaction transaction;

  Future<void> _undoTransfer(BuildContext context, WidgetRef ref) async {
    final manual = transaction.source == 'transfer';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          manual ? 'Remove both transfer entries?' : 'Unmatch these entries?',
        ),
        content: Text(
          manual
              ? 'Both account balances will be updated.'
              : 'The debit and credit will return to expenses and income.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(manual ? 'Remove' : 'Unmatch'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(transferServiceProvider)
          .undo(transaction.transferGroupId!);
      if (context.mounted) context.pop();
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update the transfer. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: const Text(
          'This removes the entry from your ledger. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(transactionRepositoryProvider).delete(transaction.id);
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final credit = transaction.direction.isCredit;
    final amountColor = credit ? colors.secondary : colors.error;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction details'),
        actions: [
          if (transaction.transferGroupId == null)
            IconButton(
              tooltip: 'Edit transaction',
              onPressed: () =>
                  context.push('/transactions/${transaction.id}/edit'),
              icon: const Icon(Icons.edit_outlined),
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') _delete(context, ref);
              if (value == 'undo') _undoTransfer(context, ref);
            },
            itemBuilder: (context) => [
              if (transaction.transferGroupId == null)
                const PopupMenuItem(value: 'delete', child: Text('Delete'))
              else
                PopupMenuItem(
                  value: 'undo',
                  child: Text(
                    transaction.source == 'transfer'
                        ? 'Remove transfer'
                        : 'Unmatch transfer',
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Icon(
            credit ? Icons.south_west : Icons.north_east,
            size: 36,
            color: amountColor,
          ),
          const SizedBox(height: 16),
          Text(
            MoneyFormatter.format(
              transaction.signedAmountPaise,
              showSign: true,
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(color: amountColor, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            transaction.description,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (transaction.isExcluded) ...[
            const SizedBox(height: 12),
            const Align(
              child: Chip(
                avatar: Icon(Icons.visibility_off_outlined, size: 18),
                label: Text('Excluded from reports'),
              ),
            ),
          ],
          const SizedBox(height: 32),
          _DetailRow(label: 'Type', value: transaction.direction.label),
          _DetailRow(label: 'Account', value: transaction.accountName),
          _DetailRow(
            label: 'Category',
            value: transaction.categoryName ?? 'Uncategorized',
          ),
          _DetailRow(
            label: 'Date',
            value: DateFormat.yMMMMd().add_jm().format(transaction.occurredAt),
          ),
          _DetailRow(label: 'Source', value: transaction.source.toUpperCase()),
          if (transaction.note != null)
            _DetailRow(label: 'Note', value: transaction.note!),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
