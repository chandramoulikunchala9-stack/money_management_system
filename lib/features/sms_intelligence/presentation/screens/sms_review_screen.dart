import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class SmsReviewScreen extends ConsumerWidget {
  const SmsReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(smsReviewQueueProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Review imported transactions')),
      body: queue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            const Center(child: Text('The review queue could not be loaded.')),
        data: (items) => items.isEmpty
            ? const _EmptyReviewQueue()
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) =>
                    _ReviewCard(transaction: items[index]),
              ),
      ),
    );
  }
}

class _ReviewCard extends ConsumerWidget {
  const _ReviewCard({required this.transaction});

  final LedgerTransaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  transaction.description,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text(
                MoneyFormatter.format(
                  transaction.signedAmountPaise,
                  showSign: true,
                ),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: transaction.direction.isCredit
                      ? colors.secondary
                      : colors.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${transaction.accountName} · '
            '${transaction.categoryName ?? 'Uncategorized'} · '
            '${DateFormat.MMMd().format(transaction.occurredAt)}',
          ),
          if (transaction.status != 'posted') ...[
            const SizedBox(height: 8),
            Chip(label: Text(transaction.status.toUpperCase())),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () =>
                    ref.read(smsImportServiceProvider).exclude(transaction.id),
                child: const Text('Exclude'),
              ),
              TextButton(
                onPressed: () =>
                    context.push('/transactions/${transaction.id}/edit'),
                child: const Text('Edit'),
              ),
              FilledButton(
                onPressed: transaction.status == 'posted'
                    ? () => ref
                          .read(smsImportServiceProvider)
                          .approve(transaction.id)
                    : null,
                child: const Text('Approve'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyReviewQueue extends StatelessWidget {
  const _EmptyReviewQueue();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.verified_outlined,
              size: 52,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'You’re all caught up',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text('No SMS transactions need review.'),
          ],
        ),
      ),
    );
  }
}
