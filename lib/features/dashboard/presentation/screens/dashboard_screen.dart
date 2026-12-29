import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/analytics/presentation/widgets/date_range_selector.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final range = ref.watch(dateRangeProvider);
    final summary = ref.watch(analyticsSummaryProvider);
    final count = ref.watch(smsReviewQueueProvider).value?.length ?? 0;
    final period =
        '${DateFormat.MMMd().format(range.start)} – ${DateFormat.yMMMd().format(range.endInclusive)}';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: Row(
          children: [
            Icon(
              Icons.account_balance_wallet_rounded,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 9),
            const Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Money Matters'),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Review imports',
            onPressed: () => context.push('/more/sms/review'),
            icon: Badge.count(
              count: count,
              isLabelVisible: count > 0,
              child: const Icon(Icons.inbox_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Privacy and security',
            onPressed: () => context.push('/more/privacy'),
            icon: const Icon(Icons.shield_outlined),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: summary.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: OutlinedButton(
            onPressed: () => ref.invalidate(analyticsSummaryProvider),
            child: const Text('Retry loading cash flow'),
          ),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(analyticsSummaryProvider);
            await ref.read(analyticsSummaryProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
            children: [
              const DateRangeSelector(),
              const SizedBox(height: 14),
              FlowSummary(data, period: period),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _Shortcut(
                      Icons.add_rounded,
                      'Add',
                      () => context.push('/transactions/add'),
                    ),
                  ),
                  Expanded(
                    child: _Shortcut(
                      Icons.account_balance_outlined,
                      'Accounts',
                      () => context.push('/more/accounts'),
                    ),
                  ),
                  Expanded(
                    child: _Shortcut(
                      Icons.sync_rounded,
                      'Import',
                      () => context.push('/more/sms'),
                    ),
                  ),
                  Expanded(
                    child: _Shortcut(
                      Icons.auto_awesome_outlined,
                      'Assistant',
                      () => context.push('/more/assistant'),
                    ),
                  ),
                ],
              ),
              if (count > 0) ...[
                const SizedBox(height: 16),
                Panel(
                  child: MenuRow(
                    Icons.fact_check_outlined,
                    '$count to review',
                    'These entries are outside totals.',
                    () => context.push('/more/sms/review'),
                  ),
                ),
              ],
              BlockTitle(
                'Recent transactions',
                action: 'View all',
                onTap: () => context.go('/transactions'),
              ),
              if (data.recentTransactions.isEmpty)
                Panel(
                  inset: 20,
                  child: Column(
                    children: [
                      const Glyph(Icons.receipt_long_outlined),
                      const SizedBox(height: 14),
                      Text(
                        'Your ledger is ready',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'No entries for this period. Add a transaction or import your bank alerts.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => context.push('/more/sms'),
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Choose sources'),
                      ),
                    ],
                  ),
                )
              else
                Panel(
                  child: Column(
                    children: [
                      for (final (index, item)
                          in data.recentTransactions.indexed) ...[
                        if (index > 0) const Divider(indent: 68),
                        LedgerRow(item),
                      ],
                    ],
                  ),
                ),
              if (data.categories.isNotEmpty) ...[
                BlockTitle(
                  'Spending breakdown',
                  action: 'Insights',
                  onTap: () => context.go('/insights'),
                ),
                Panel(
                  inset: 18,
                  child: Column(
                    children: [
                      for (final category in data.categories.take(4))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text(category.name)),
                                  Text(
                                    MoneyFormatter.format(category.amountPaise),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                color: Color(category.colorValue),
                                value: data.expensePaise <= 0
                                    ? 0
                                    : (category.amountPaise / data.expensePaise)
                                          .clamp(0, 1),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.icon, this.label, this.call);
  final IconData icon;
  final String label;
  final VoidCallback call;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: call,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Glyph(icon),
          const SizedBox(height: 7),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    ),
  );
}

class FlowSummary extends StatelessWidget {
  const FlowSummary(this.data, {this.period, super.key});
  final AnalyticsSummary data;
  final String? period;
  @override
  Widget build(BuildContext context) {
    const income = Color(0xFF76ECC3), spend = Color(0xFFFFAF9E);
    final total = data.incomePaise.abs() + data.expensePaise.abs();
    final part = total == 0
        ? 0
        : (data.incomePaise.abs() * 1000 / total).round();
    Widget value(String title, IconData icon, Color color, int amount) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFE2F8F1),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                MoneyFormatter.format(amount),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
    return SummaryPanel(
      label: 'Net cash flow',
      amount: MoneyFormatter.format(data.netPaise, showSign: true),
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (period != null) ...[
            Text(
              period!,
              style: const TextStyle(fontSize: 13, color: Color(0xFFCDF0E2)),
            ),
            const SizedBox(height: 16),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 12,
              child: total == 0
                  ? const ColoredBox(
                      color: Colors.white24,
                      child: SizedBox.expand(),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (part > 0)
                          Expanded(
                            flex: part,
                            child: const ColoredBox(color: income),
                          ),
                        if (part > 0 && part < 1000) const SizedBox(width: 3),
                        if (part < 1000)
                          Expanded(
                            flex: 1000 - part,
                            child: const ColoredBox(color: spend),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: value(
                  'Income',
                  Icons.south_west_rounded,
                  income,
                  data.incomePaise,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white24,
                margin: const EdgeInsets.symmetric(horizontal: 15),
              ),
              Expanded(
                child: value(
                  'Expenses',
                  Icons.north_east_rounded,
                  spend,
                  data.expensePaise,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
