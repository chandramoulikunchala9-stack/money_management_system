import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/categories/presentation/providers/category_providers.dart';
import 'package:money_matters/features/planning/data/planning_repository.dart';
import 'package:money_matters/features/planning/data/recurring_repository.dart';

import 'package:money_matters/features/shell/presentation/finance_widgets.dart';

class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  final _month = DateUtils.dateOnly(DateTime.now());

  Future<void> _run(Future<void> Function() operation) async {
    try {
      await operation();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the change. Try again.')),
      );
    }
  }

  Future<void> _editBudget([BudgetProgress? current]) async {
    final categories = ref.read(categoriesProvider).asData?.value;
    if (categories == null) return;
    final expenses = categories.where((item) => item.kind == 'expense');
    var category = current?.budget.categoryId;
    var amount = current == null
        ? ''
        : (current.budget.limitPaise / 100).toStringAsFixed(2);
    final result = await _edit(
      current == null ? 'Set monthly budget' : 'Edit monthly budget',
      [
        if (current == null)
          DropdownButtonFormField<String>(
            decoration: const InputDecoration(labelText: 'Category'),
            isExpanded: true,
            items: [
              for (final entry in expenses)
                DropdownMenuItem(value: entry.id, child: Text(entry.name)),
            ],
            onChanged: (value) => category = value,
            validator: (value) => value == null ? 'Choose a category.' : null,
          ),
        _amount('Monthly limit', amount, (value) => amount = value),
      ],
    );
    if (result && mounted) {
      await _run(
        () => ref
            .read(planningRepositoryProvider)
            .saveBudget(
              category!,
              MoneyFormatter.parseToPaise(amount)!,
              _month,
            ),
      );
    }
  }

  Future<void> _editGoal([SavingsGoal? current]) async {
    var name = current?.name ?? '';
    var target = current == null
        ? ''
        : (current.targetPaise / 100).toStringAsFixed(2);
    var saved = current == null
        ? '0'
        : (current.savedPaise / 100).toStringAsFixed(2);
    var targetDate = current?.targetDate;
    final result = await _edit(
      current == null ? 'Create savings goal' : 'Edit savings goal',
      [
        TextFormField(
          initialValue: name,
          decoration: const InputDecoration(labelText: 'Goal name'),
          maxLength: 80,
          onChanged: (value) => name = value,
          validator: (value) =>
              value == null || value.trim().isEmpty ? 'Name your goal.' : null,
        ),
        _amount('Target', target, (value) => target = value),
        _amount(
          'Already saved',
          saved,
          (value) => saved = value,
          allowZero: true,
        ),
        StatefulBuilder(
          builder: (context, setDateState) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                targetDate == null
                    ? 'Set target date'
                    : DateFormat.yMMMd().format(targetDate!),
              ),
              leading: const Icon(Icons.event_outlined),
              trailing: targetDate == null
                  ? null
                  : IconButton(
                      tooltip: 'Clear target date',
                      icon: const Icon(Icons.close),
                      onPressed: () => setDateState(() => targetDate = null),
                    ),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: targetDate ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (context.mounted && date != null) {
                  setDateState(() => targetDate = date);
                }
              },
            );
          },
        ),
      ],
    );
    if (result && mounted) {
      await _run(
        () => ref
            .read(planningRepositoryProvider)
            .saveGoal(
              existing: current,
              name: name,
              target: MoneyFormatter.parseToPaise(target)!,
              saved: MoneyFormatter.parseToPaise(saved)!,
              targetDate: targetDate,
            ),
      );
    }
  }

  TextFormField _amount(
    String label,
    String initial,
    ValueChanged<String> set, {
    bool allowZero = false,
  }) => TextFormField(
    initialValue: initial,
    decoration: InputDecoration(labelText: label, prefixText: '₹ '),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: set,
    validator: (input) {
      final value = MoneyFormatter.parseToPaise(input ?? '');
      return value == null || value < (allowZero ? 0 : 1)
          ? 'Enter a valid amount.'
          : null;
    },
  );

  Future<bool> _edit(String title, List<Widget> fields) async {
    final key = GlobalKey<FormState>();
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            scrollable: true,
            content: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final field in fields)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: field,
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) {
                    Navigator.pop(context, true);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _remove(String label, Future<void> Function() operation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove $label?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _run(operation);
  }

  @override
  Widget build(BuildContext context) {
    final budgets = ref.watch(budgetProgressProvider(_month));
    final goals = ref.watch(savingsGoalsProvider);
    final categoriesReady = ref.watch(categoriesProvider).hasValue;
    final tracked = ref.watch(trackedPaymentsProvider);
    final suggestions = ref.watch(recurringSuggestionsProvider);
    final total =
        budgets.value?.fold<int>(0, (n, row) => n + row.budget.limitPaise) ?? 0;
    final spent = budgets.value?.fold<int>(0, (n, row) => n + row.spent) ?? 0;
    final left = total - spent;
    final month = DateFormat.yMMMM().format(_month);
    return Scaffold(
      appBar: AppBar(title: const Text('Plan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          if (total > 0)
            SummaryPanel(
              label: '${left < 0 ? "Over budget" : "Budget left"} · $month',
              amount: MoneyFormatter.format(left.abs()),
              bottom: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: (spent / total).clamp(0.0, 1.0),
                    minHeight: 10,
                    color: Color(left < 0 ? 0xFFFFB8A7 : 0xFF7CE9C4),
                    backgroundColor: Colors.white24,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${MoneyFormatter.format(spent)} spent of ${MoneyFormatter.format(total)}',
                  ),
                ],
              ),
            )
          else if (budgets.hasValue)
            SummaryPanel(
              label: 'Monthly plan',
              amount: month,
              bottom: const Text(
                'Set category limits to track your remaining budget.',
              ),
            ),
          _section(
            'Monthly budgets',
            'Set limit',
            categoriesReady ? _editBudget : null,
          ),

          ..._rows(budgets, 'Set a spending limit for a category.', (entry) {
            final left = entry.budget.limitPaise - entry.spent;
            return _progress(
              entry.category,
              '${MoneyFormatter.format(entry.spent)} of ${MoneyFormatter.format(entry.budget.limitPaise)}',
              left < 0
                  ? '${MoneyFormatter.format(-left)} over budget'
                  : '${MoneyFormatter.format(left)} left',
              entry.spent / entry.budget.limitPaise,
              onEdit: () => _editBudget(entry),
              onRemove: () => _remove(
                'budget',
                () => ref
                    .read(planningRepositoryProvider)
                    .removeBudget(entry.budget.id),
              ),
              overBudget: left < 0,
            );
          }),

          _section('Savings goals', 'Add goal', _editGoal),
          ..._rows(goals, 'Create a goal and update the amount saved as you go.', (
            goal,
          ) {
            return _progress(
              goal.name,
              '${MoneyFormatter.format(goal.savedPaise)} of ${MoneyFormatter.format(goal.targetPaise)}',
              goal.isCompleted
                  ? 'Goal reached'
                  : goal.targetDate == null
                  ? ''
                  : 'Target date ${DateFormat.yMMMd().format(goal.targetDate!)}',
              goal.savedPaise / goal.targetPaise,
              onEdit: () => _editGoal(goal),
              onRemove: () => _remove(
                'goal',
                () => ref.read(planningRepositoryProvider).removeGoal(goal.id),
              ),
            );
          }),

          _section('Recurring payments', null, null),
          ..._rows(
            tracked,
            '',
            (payment) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(payment.name),
              subtitle: Text(
                '${payment.frequency} · ${MoneyFormatter.format(payment.expectedAmountPaise)}'
                '${payment.nextExpectedAt == null ? '' : '\nExpected ${DateFormat.MMMd().format(payment.nextExpectedAt!)}'}',
              ),
              trailing: IconButton(
                tooltip: 'Stop tracking',
                icon: const Icon(Icons.more_horiz),
                onPressed: () => _remove(
                  'tracked payment',
                  () => ref
                      .read(recurringRepositoryProvider)
                      .stopTracking(payment.id),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ..._rows(
            suggestions,
            'Suggestions appear after three similar payments to the same merchant.',
            (item) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.last.description),
              subtitle: Text(
                'Possible ${item.frequency.toLowerCase()} payment · ${MoneyFormatter.format(item.last.amountPaise)}',
              ),
              trailing: PopupMenuButton<bool>(
                tooltip: 'Review suggestion',
                onSelected: (track) => _run(
                  () => ref
                      .read(recurringRepositoryProvider)
                      .decide(item, track: track),
                ),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: true, child: Text('Track payment')),
                  PopupMenuItem(value: false, child: Text('Dismiss')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _rows<T>(
    AsyncValue<List<T>> state,
    String empty,
    Widget Function(T) row,
  ) => state.when(
    data: (items) => items.isEmpty
        ? [
            if (empty.isNotEmpty)
              Panel(
                inset: 18,
                child: Row(
                  children: [
                    const Glyph(Icons.tips_and_updates_outlined),
                    const SizedBox(width: 12),
                    Expanded(child: Text(empty)),
                  ],
                ),
              ),
          ]
        : [
            Panel(
              child: Column(
                children: [
                  for (final (index, item) in items.indexed) ...[
                    if (index > 0) const Divider(indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: row(item),
                    ),
                  ],
                ],
              ),
            ),
          ],
    loading: () => [const LinearProgressIndicator()],
    error: (_, _) => [const Text('Could not load this section.')],
  );

  Widget _section(String title, String? action, VoidCallback? onPressed) =>
      BlockTitle(title, action: action, onTap: onPressed);

  Widget _progress(
    String name,
    String amount,
    String detail,
    double progress, {
    required VoidCallback onEdit,
    required VoidCallback onRemove,
    bool overBudget = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(name, style: Theme.of(context).textTheme.titleSmall),
          subtitle: Text(detail.isEmpty ? amount : '$amount\n$detail'),
          onTap: onEdit,
          trailing: PopupMenuButton<bool>(
            onSelected: (remove) => remove ? onRemove() : onEdit(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: false, child: Text('Edit')),
              PopupMenuItem(value: true, child: Text('Remove')),
            ],
          ),
        ),
        LinearProgressIndicator(
          value: progress.clamp(0.0, 1.0),
          color: overBudget
              ? Theme.of(context).colorScheme.error
              : Theme.of(context).colorScheme.secondary,
        ),
      ],
    ),
  );
}
