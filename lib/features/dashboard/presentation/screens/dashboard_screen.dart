import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/analytics/presentation/widgets/date_range_selector.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(analyticsSummaryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Money Matters'),
        actions: [
          IconButton(
            tooltip: 'Your data stays on this device',
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Private by default. Your ledger stays on this device.',
                ),
              ),
            ),
            icon: const Icon(Icons.shield_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: summary.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _DashboardError(
          onRetry: () => ref.invalidate(analyticsSummaryProvider),
        ),
        data: (data) => _DashboardContent(summary: data),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.summary});

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: () async =>
          Future<void>.delayed(const Duration(milliseconds: 250)),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const DateRangeSelector(),
          const SizedBox(height: 28),
          Text(
            'Net cash flow',
            style: theme.textTheme.titleMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            MoneyFormatter.format(summary.netPaise, showSign: true),
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: summary.netPaise >= 0 ? colors.primary : colors.error,
            ),
          ),
          const SizedBox(height: 24),
          _CashFlowRiver(summary: summary),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _AmountSummary(
                  label: 'Income',
                  amount: summary.incomePaise,
                  color: colors.secondary,
                  icon: Icons.south_west,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AmountSummary(
                  label: 'Expenses',
                  amount: summary.expensePaise,
                  color: colors.error,
                  icon: Icons.north_east,
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Spending breakdown',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: () => context.go('/insights'),
                child: const Text('See insights'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (summary.categories.isEmpty)
            Text(
              'Your category breakdown will appear after the first expense.',
              style: TextStyle(color: colors.onSurfaceVariant),
            )
          else
            for (final category in summary.categories.take(4))
              _CategoryLine(
                category: category,
                totalExpenses: summary.expensePaise,
              ),
          const SizedBox(height: 28),
          Text('Recent transactions', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          if (summary.recentTransactions.isEmpty)
            _EmptyTransactions(onAdd: () => context.push('/transactions/add'))
          else
            Material(
              color: colors.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: Column(
                children: [
                  for (
                    var index = 0;
                    index < summary.recentTransactions.length;
                    index++
                  ) ...[
                    _RecentTransactionRow(
                      transaction: summary.recentTransactions[index],
                    ),
                    if (index < summary.recentTransactions.length - 1)
                      const Divider(indent: 64),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CashFlowRiver extends StatelessWidget {
  const _CashFlowRiver({required this.summary});

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final total = summary.incomePaise + summary.expensePaise;
    final incomeFlex = total == 0
        ? 0
        : (summary.incomePaise * 100 / total).round().clamp(0, 100);
    return Semantics(
      label:
          'Income ${MoneyFormatter.format(summary.incomePaise)}, expenses '
          '${MoneyFormatter.format(summary.expensePaise)}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 12,
          child: total == 0
              ? ColoredBox(color: colors.surfaceContainerHighest)
              : Row(
            children: [
              if (incomeFlex > 0) Expanded(
                flex: incomeFlex,
                child: ColoredBox(color: colors.secondary),
              ),
              if (incomeFlex < 100) Expanded(
                flex: 100 - incomeFlex,
                child: ColoredBox(color: colors.error),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmountSummary extends StatelessWidget {
  const _AmountSummary({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  final String label;
  final int amount;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              MoneyFormatter.format(amount),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryLine extends StatelessWidget {
  const _CategoryLine({required this.category, required this.totalExpenses});

  final CategorySpending category;
  final int totalExpenses;

  @override
  Widget build(BuildContext context) {
    final color = Color(category.colorValue);
    final fraction = totalExpenses == 0
        ? 0.0
        : category.amountPaise / totalExpenses;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.name),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: fraction,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(5),
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Text(
            MoneyFormatter.format(category.amountPaise),
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}

class _RecentTransactionRow extends StatelessWidget {
  const _RecentTransactionRow({required this.transaction});

  final LedgerTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final credit = transaction.direction.isCredit;
    final amountColor = credit ? colors.secondary : colors.error;
    return ListTile(
      leading: Icon(
        credit ? Icons.south_west : Icons.north_east,
        color: amountColor,
      ),
      title: Text(transaction.description),
      subtitle: Text(
        '${transaction.categoryName ?? 'Uncategorized'} · '
        '${DateFormat.MMMd().format(transaction.occurredAt)}',
      ),
      trailing: Text(
        MoneyFormatter.format(transaction.signedAmountPaise, showSign: true),
        style: TextStyle(color: amountColor, fontWeight: FontWeight.w600),
      ),
      onTap: () => context.push('/transactions/${transaction.id}'),
    );
  }
}

class _EmptyTransactions extends StatelessWidget {
  const _EmptyTransactions({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined, color: colors.primary, size: 36),
          const SizedBox(height: 14),
          Text(
            'Your ledger is ready',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Add a transaction now. SMS import can be enabled later from More.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add transaction'),
          ),
        ],
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Your dashboard could not be calculated.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
