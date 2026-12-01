import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(transactionFilterProvider);
    final transactions = ref.watch(transactionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            tooltip: 'Record or match account transfer',
            onPressed: () => context.push('/transactions/transfer'),
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/transactions/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Search transactions',
              leading: const Icon(Icons.search),
              trailing: [
                if (filter.search.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      ref
                          .read(transactionFilterProvider.notifier)
                          .setSearch('');
                    },
                    icon: const Icon(Icons.close),
                  ),
              ],
              onChanged: ref.read(transactionFilterProvider.notifier).setSearch,
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: filter.direction == null,
                  onSelected: (_) => ref
                      .read(transactionFilterProvider.notifier)
                      .setDirection(null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Expenses'),
                  selected: filter.direction == TransactionDirection.expense,
                  onSelected: (_) => ref
                      .read(transactionFilterProvider.notifier)
                      .setDirection(TransactionDirection.expense),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Income'),
                  selected: filter.direction == TransactionDirection.income,
                  onSelected: (_) => ref
                      .read(transactionFilterProvider.notifier)
                      .setDirection(TransactionDirection.income),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: transactions.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => _TransactionError(
                onRetry: () => ref.invalidate(transactionsProvider),
              ),
              data: (items) => items.isEmpty
                  ? _EmptyTransactions(
                      hasFilter:
                          filter.search.isNotEmpty || filter.direction != null,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(indent: 72),
                      itemBuilder: (context, index) =>
                          _TransactionTile(transaction: items[index]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final LedgerTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final credit = transaction.direction.isCredit;
    final amountColor = transaction.isExcluded
        ? colors.onSurfaceVariant
        : credit
        ? colors.secondary
        : colors.error;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: amountColor.withValues(alpha: 0.12),
        foregroundColor: amountColor,
        child: Icon(credit ? Icons.south_west : Icons.north_east),
      ),
      title: Text(
        transaction.description,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${transaction.categoryName ?? 'Uncategorized'} · '
        '${DateFormat.MMMd().format(transaction.occurredAt)}',
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            MoneyFormatter.format(
              transaction.signedAmountPaise,
              showSign: true,
            ),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: amountColor,
              decoration: transaction.isExcluded
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
          Text(
            transaction.accountName,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
      onTap: () => context.push('/transactions/${transaction.id}'),
    );
  }
}

class _EmptyTransactions extends StatelessWidget {
  const _EmptyTransactions({required this.hasFilter});

  final bool hasFilter;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.receipt_long_outlined, size: 52),
            const SizedBox(height: 16),
            Text(
              hasFilter ? 'No matching transactions' : 'No transactions yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              hasFilter
                  ? 'Try a different search or filter.'
                  : 'Add your first entry to start the ledger.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionError extends StatelessWidget {
  const _TransactionError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Transactions could not be loaded.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
