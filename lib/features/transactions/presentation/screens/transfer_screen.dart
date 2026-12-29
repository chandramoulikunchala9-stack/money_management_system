import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';
import 'package:money_matters/features/transactions/data/transfer_service.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';

final _transferCandidates = StreamProvider.autoDispose<List<LedgerTransaction>>(
  (ref) => ref
      .watch(transactionRepositoryProvider)
      .watchAll(
        TransactionFilter(
          start: DateTime.now().subtract(const Duration(days: 90)),
        ),
      ),
);

class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({this.match = false, super.key});
  final bool match;

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  final _amount = TextEditingController();
  var _date = DateTime.now();
  late bool _link = widget.match;
  var _busy = false;
  String? _from;
  String? _to;
  String? _debit;
  String? _credit;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final service = ref.read(transferServiceProvider);
    setState(() => _busy = true);
    try {
      if (_link) {
        await service.link(_debit!, _credit!);
      } else {
        await service.create(
          _from!,
          _to!,
          MoneyFormatter.parseToPaise(_amount.text) ?? 0,
          _date,
        );
      }
      if (mounted) context.pop();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Could not save transfer.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _select(
    String label,
    Map<String, String> options,
    String? value,
    ValueChanged<String?> update,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      initialValue: options.containsKey(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final item in options.entries)
          DropdownMenuItem(
            value: item.key,
            child: Text(item.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _busy || options.isEmpty ? null : update,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? [];
    final accountOptions = {
      for (final account in accounts) account.id: account.name,
    };
    final recent = _link
        ? ref.watch(_transferCandidates).value ?? <LedgerTransaction>[]
        : <LedgerTransaction>[];
    final eligible = recent.where(
      (entry) =>
          entry.status == 'posted' &&
          !entry.isExcluded &&
          entry.reviewReason != 'Choose account' &&
          entry.transferGroupId == null,
    );
    final debit = eligible.where((entry) => entry.id == _debit).firstOrNull;
    String label(LedgerTransaction entry) =>
        '${DateFormat.MMMd().format(entry.occurredAt)} · ${entry.accountName} · ${MoneyFormatter.format(entry.amountPaise)} · ${entry.description}';
    final credits = {
      if (debit != null)
        for (final entry in eligible)
          if (entry.direction == TransactionDirection.income &&
              entry.accountId != debit.accountId &&
              entry.amountPaise == debit.amountPaise &&
              entry.occurredAt.difference(debit.occurredAt).abs() <=
                  const Duration(hours: 72))
            entry.id: label(entry),
    };
    final canSave = _link
        ? debit != null && credits.containsKey(_credit)
        : accountOptions.containsKey(_from) &&
              accountOptions.containsKey(_to) &&
              _from != _to;
    return Scaffold(
      appBar: AppBar(title: const Text('Account transfer')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Record transfer')),
              ButtonSegment(value: true, label: Text('Match entries')),
            ],
            selected: {_link},
            onSelectionChanged: _busy
                ? null
                : (selection) => setState(() => _link = selection.single),
          ),
          const SizedBox(height: 20),
          Text(
            _link
                ? 'Choose a debit and a matching credit from the past 90 days.'
                : 'Move money between your accounts or record a credit card payment.',
          ),
          const SizedBox(height: 16),
          if (_link) ...[
            _select(
              'Debit',
              {
                for (final entry in eligible)
                  if (entry.direction == TransactionDirection.expense)
                    entry.id: label(entry),
              },
              _debit,
              (id) => setState(() {
                _debit = id;
                _credit = null;
              }),
            ),
            _select(
              'Matching credit',
              credits,
              _credit,
              (id) => setState(() => _credit = id),
            ),
            if (debit != null && credits.isEmpty)
              const Text('No matching credit found.'),
          ] else ...[
            _select(
              'From account',
              accountOptions,
              _from,
              (id) => setState(() => _from = id),
            ),
            _select(
              'To account',
              accountOptions,
              _to,
              (id) => setState(() => _to = id),
            ),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(DateFormat.yMMMd().format(_date)),
              leading: const Icon(Icons.event_outlined),
              onTap: _busy
                  ? null
                  : () async {
                      final chosen = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (mounted && chosen != null) {
                        setState(() => _date = chosen);
                      }
                    },
            ),
            if (accounts.length < 2)
              TextButton(
                onPressed: () => context.push('/more/accounts/add'),
                child: const Text('Add another account'),
              ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: canSave && !_busy ? _save : null,
            child: Text(_link ? 'Match entries' : 'Save transfer'),
          ),
        ],
      ),
    );
  }
}
