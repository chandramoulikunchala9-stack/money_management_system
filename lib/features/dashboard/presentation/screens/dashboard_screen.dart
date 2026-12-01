import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/core/utils/money_formatter.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Money Matters'),
        actions: [
          IconButton(
            tooltip: 'Privacy status',
            onPressed: () {},
            icon: const Icon(Icons.shield_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            sliver: SliverList.list(
              children: [
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Week')),
                    ButtonSegment(value: 1, label: Text('Month')),
                    ButtonSegment(value: 2, label: Text('Year')),
                  ],
                  selected: const {1},
                  onSelectionChanged: (_) {},
                  showSelectedIcon: false,
                ),
                const SizedBox(height: 28),
                Text(
                  'Net cash flow',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  MoneyFormatter.format(0),
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 24),
                _CashFlowRiver(colors: colors),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _AmountSummary(
                        label: 'Income',
                        amount: 0,
                        color: colors.secondary,
                        icon: Icons.south_west,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AmountSummary(
                        label: 'Expenses',
                        amount: 0,
                        color: colors.error,
                        icon: Icons.north_east,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 36),
                Text('Recent transactions', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                _EmptyTransactions(onAdd: () => context.go('/transactions')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CashFlowRiver extends StatelessWidget {
  const _CashFlowRiver({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'No cash flow recorded for this month',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 12,
          child: ColoredBox(
            color: colors.surfaceContainerHighest,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0,
                child: ColoredBox(color: colors.primary),
              ),
            ),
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
              Text(label, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            MoneyFormatter.format(amount),
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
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
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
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
