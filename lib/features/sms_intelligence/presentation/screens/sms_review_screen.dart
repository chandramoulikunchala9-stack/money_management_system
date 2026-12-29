import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:money_matters/features/transactions/data/transfer_service.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';

class SmsReviewScreen extends ConsumerWidget {
  const SmsReviewScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(smsReviewQueueProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Review imports')),
      body: queue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: OutlinedButton(
            onPressed: () => ref.invalidate(smsReviewQueueProvider),
            child: const Text('Retry review queue'),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Glyph(Icons.done_all_rounded),
                      const SizedBox(height: 18),
                      Text(
                        'You’re all caught up',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text('No payments need review.'),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                itemCount: items.length + 1,
                itemBuilder: (ctx, i) => i == 0
                    ? const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'These entries are outside your totals. Check the account, amount and direction before approving.',
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _Entry(
                          items[i - 1],
                          key: ValueKey(items[i - 1].id),
                        ),
                      ),
              ),
      ),
    );
  }
}

class _Entry extends ConsumerStatefulWidget {
  const _Entry(this.t, {super.key});
  final LedgerTransaction t;
  @override
  ConsumerState<_Entry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<_Entry> {
  bool busy = false;
  Future<void> _act(Future<void> Function() run) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await run();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? e.message
                  : 'Could not update the entry. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _settle() async {
    final t = widget.t;
    final accounts = ref.read(accountsProvider).value ?? [];
    final other = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            Text(
              t.direction.isCredit
                  ? 'Choose paying account'
                  : 'Choose receiving account',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Text(
              'Create the other side of this ${MoneyFormatter.format(t.amountPaise)} transfer. Use Match entries if both sides already exist.',
            ),
            for (final a in accounts.where((a) => a.id != t.accountId))
              ListTile(
                leading: const Icon(Icons.account_balance_outlined),
                title: Text(a.name),
                onTap: () => Navigator.pop(ctx, a.id),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('Add account'),
            ),
          ],
        ),
      ),
    );
    if (other == null || !mounted) return;
    if (other.isEmpty) {
      context.push('/more/accounts/add');
      return;
    }
    await ref.read(transferServiceProvider).settle(t.id, other);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final service = ref.read(smsImportServiceProvider);
    final theme = Theme.of(context);
    final match = t.possibleDuplicateId == null
        ? null
        : ref.watch(transactionProvider(t.possibleDuplicateId!)).value;
    final transfer = [
      'Card settlement',
      'ATM withdrawal',
    ].contains(t.reviewReason);
    final canPost = t.status == 'posted' && !t.isExcluded;
    final choose = t.reviewReason == 'Choose account';
    return Panel(
      inset: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${sourceLabel(t.source)} · ${t.reviewReason ?? "Check details"}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          Text(t.description, style: theme.textTheme.titleMedium),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              MoneyFormatter.format(t.signedAmountPaise, showSign: true),
              style: theme.textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${DateFormat.yMMMd().format(t.occurredAt)} · ${choose ? "Unassigned" : t.accountName} · ${t.categoryName ?? t.direction.label}',
          ),
          if (t.externalReference != null)
            Text(
              'Ref ${t.externalReference}',
              style: theme.textTheme.bodySmall,
            ),
          if (match != null) ...[
            const SizedBox(height: 12),
            const Divider(),
            const BlockTitle('Possible match'),
            LedgerRow(match, showSource: true),
            OutlinedButton.icon(
              onPressed: busy ? null : () => _act(() => service.merge(t.id)),
              icon: const Icon(Icons.link_rounded),
              label: const Text('Link to this entry'),
            ),
          ],
          if (transfer && canPost)
            Wrap(
              spacing: 6,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : () => _act(_settle),
                  child: const Text('Record transfer'),
                ),
                TextButton(
                  onPressed: () =>
                      context.push('/transactions/transfer?match=true'),
                  child: const Text('Match entries'),
                ),
              ],
            ),
          if (!canPost)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'This payment is excluded. Dismiss to keep it outside totals.',
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                TextButton(
                  onPressed: busy
                      ? null
                      : () => _act(() => service.exclude(t.id)),
                  child: Text(canPost ? 'Exclude' : 'Dismiss'),
                ),
                if (canPost)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => context.push('/transactions/view/${t.id}/edit'),
                    child: Text(choose ? 'Choose account' : 'Edit'),
                  ),
                if (canPost && !choose && !transfer)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => _act(() => service.approve(t.id)),
                    child: Text(match != null ? 'Keep both' : 'Approve'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
