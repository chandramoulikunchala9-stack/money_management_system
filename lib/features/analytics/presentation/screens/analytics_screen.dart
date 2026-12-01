import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/analytics/presentation/widgets/date_range_selector.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(analyticsSummaryProvider);
    final isMonth =
        ref.watch(dateRangeProvider).preset == DateRangePreset.month;
    final previous = isMonth
        ? ref.watch(previousMonthSummaryProvider).value
        : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: summary.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _AnalyticsError(
          onRetry: () => ref.invalidate(analyticsSummaryProvider),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const DateRangeSelector(),
            const SizedBox(height: 28),
            _SummaryHeader(summary: data),
            if (previous != null) ...[
              const SizedBox(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.compare_arrows),
                title: const Text('Spending compared with last month'),
                subtitle: Text(
                  'Last month ${MoneyFormatter.format(previous.expensePaise)}',
                ),
                trailing: Text(
                  MoneyFormatter.format(
                    data.expensePaise - previous.expensePaise,
                    showSign: true,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 36),
            Text('Cash flow', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Income and spending in the selected period',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(height: 220, child: _CashFlowChart(summary: data)),
            const SizedBox(height: 36),
            Text(
              'Spending by category',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (data.categories.isEmpty)
              const Text('No expense categories in this period.')
            else
              for (final category in data.categories)
                _CategoryRow(
                  category: category,
                  totalExpenses: data.expensePaise,
                ),
          ],
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.summary});

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Net cash flow',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Text(
          MoneyFormatter.format(summary.netPaise, showSign: true),
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: summary.netPaise >= 0 ? colors.primary : colors.error,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _LabelValue(
                label: 'Income',
                value: MoneyFormatter.format(summary.incomePaise),
                color: colors.secondary,
              ),
            ),
            Expanded(
              child: _LabelValue(
                label: 'Expenses',
                value: MoneyFormatter.format(summary.expensePaise),
                color: colors.error,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LabelValue extends StatelessWidget {
  const _LabelValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

class _CashFlowChart extends StatelessWidget {
  const _CashFlowChart({required this.summary});

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final points = summary.cashFlow;
    final largest = points.fold<int>(0, (value, point) {
      return math.max(value, math.max(point.incomePaise, point.expensePaise));
    });
    if (largest == 0) {
      return const Center(child: Text('No cash flow to chart yet.'));
    }
    final labelStep = math.max(1, (points.length / 5).ceil());
    return BarChart(
      BarChartData(
        maxY: largest / 100 * 1.15,
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: colors.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= points.length || index % labelStep != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    DateFormat.MMMd().format(points[index].date),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var index = 0; index < points.length; index++)
            BarChartGroupData(
              x: index,
              barsSpace: 2,
              barRods: [
                BarChartRodData(
                  toY: points[index].incomePaise / 100,
                  width: 5,
                  color: colors.secondary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                ),
                BarChartRodData(
                  toY: points[index].expensePaise / 100,
                  width: 5,
                  color: colors.error,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.totalExpenses});

  final CategorySpending category;
  final int totalExpenses;

  @override
  Widget build(BuildContext context) {
    final fraction = totalExpenses == 0
        ? 0.0
        : category.amountPaise / totalExpenses;
    final color = Color(category.colorValue);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(category.name)),
              Text(
                MoneyFormatter.format(category.amountPaise),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: color,
            backgroundColor: color.withValues(alpha: 0.12),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsError extends StatelessWidget {
  const _AnalyticsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Insights could not be calculated.'),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
