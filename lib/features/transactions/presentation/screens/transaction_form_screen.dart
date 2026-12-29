import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';
import 'package:money_matters/features/categories/presentation/providers/category_providers.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/features/transactions/presentation/providers/transaction_providers.dart';

import 'package:money_matters/features/imports/data/account_links.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class TransactionFormLoader extends ConsumerWidget {
  const TransactionFormLoader({this.transactionId, super.key});

  final String? transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (transactionId == null) return const TransactionFormScreen();
    return ref
        .watch(transactionProvider(transactionId!))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, stack) => const Scaffold(
            body: Center(child: Text('This transaction could not be loaded.')),
          ),
          data: (transaction) => TransactionFormScreen(
            key: ValueKey(transaction?.id),
            initial: transaction,
          ),
        );
  }
}

class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({this.initial, super.key});

  final LedgerTransaction? initial;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _noteController;
  late TransactionDirection _direction;
  late DateTime _occurredAt;
  bool _rememberAccount = false;
  late String? _accountId;
  late String? _categoryId;
  late bool _isExcluded;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final transaction = widget.initial;
    _amountController = TextEditingController(
      text: transaction == null
          ? ''
          : (transaction.amountPaise / 100).toStringAsFixed(2),
    );
    _descriptionController = TextEditingController(
      text: transaction?.description,
    );
    _noteController = TextEditingController(text: transaction?.note);
    _direction = transaction?.direction ?? TransactionDirection.expense;
    _occurredAt = transaction?.occurredAt ?? DateTime.now();
    _accountId =
        transaction?.needsReview == true &&
            transaction?.reviewReason == 'Choose account'
        ? null
        : transaction?.accountId;
    _categoryId = transaction?.categoryId;
    _isExcluded = transaction?.isExcluded ?? false;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(1900),
      lastDate: _occurredAt.isAfter(DateTime.now())
          ? _occurredAt
          : DateTime.now(),
    );
    if (date == null) return;
    setState(() {
      _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        _occurredAt.hour,
        _occurredAt.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = MoneyFormatter.parseToPaise(_amountController.text);
    if (amount == null) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final draft = TransactionDraft(
        accountId: _accountId!,
        categoryId: _categoryId,
        amountPaise: amount,
        direction: _direction,
        description: _descriptionController.text,
        note: _noteController.text,
        status: widget.initial?.status ?? 'posted',
        isExcluded: _isExcluded,
        occurredAt: _occurredAt,
      );
      final repository = ref.read(transactionRepositoryProvider);
      if (widget.initial == null) {
        await repository.create(draft);
      } else {
        final db = ref.read(databaseProvider);
        await db.transaction(() async {
          if (_rememberAccount && !_isExcluded) {
            await AccountLinks(db)
                .remember(widget.initial!.id, draft.accountId);
          }
          await repository.update(widget.initial!.id, draft);
        });
      }
      if (mounted) context.pop();
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException
                ? error.message
                : 'Transaction could not be saved.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const [];
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final hint = widget.initial?.reviewReason == 'Choose account'
        ? ref.watch(accountHintProvider(widget.initial!.id)).value
        : null;
    final categoryKind = _direction == TransactionDirection.expense
        ? 'expense'
        : 'income';
    final relevantCategories = categories
        .where((category) => category.kind == categoryKind)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initial == null ? 'Add transaction' : 'Edit transaction',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SegmentedButton<TransactionDirection>(
              segments: const [
                ButtonSegment(
                  value: TransactionDirection.expense,
                  label: Text('Expense'),
                  icon: Icon(Icons.north_east),
                ),
                ButtonSegment(
                  value: TransactionDirection.income,
                  label: Text('Income'),
                  icon: Icon(Icons.south_west),
                ),
              ],
              selected: {
                _direction == TransactionDirection.refund
                    ? TransactionDirection.income
                    : _direction,
              },
              showSelectedIcon: false,
              onSelectionChanged: (selection) => setState(() {
                _direction = selection.first;
                _categoryId = null;
              }),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amountController,
              style: Theme.of(context).textTheme.headlineSmall,
              autofocus: widget.initial == null,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) =>
                  (MoneyFormatter.parseToPaise(value ?? '') ?? 0) <= 0
                  ? 'Enter an amount greater than zero.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLength: 240,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'What was this for?',
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a description.'
                  : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: accounts.any((item) => item.id == _accountId)
                  ? _accountId
                  : null,
              decoration: const InputDecoration(labelText: 'Account'),
              items: [
                for (final account in accounts)
                  DropdownMenuItem(
                    value: account.id,
                    child: Text(
                      account.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _accountId = value),
              validator: (value) => value == null ? 'Choose an account.' : null,
            ),
            if (hint != null)
              CheckboxListTile(
                value: _rememberAccount,
                contentPadding: EdgeInsets.zero,
                title: const Text('Remember this account'),
                subtitle: Text('Use for future SMS from $hint'),
                onChanged: (v) => setState(() => _rememberAccount = v == true),
              ),
            if (widget.initial?.reviewReason == 'Choose account')
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => context.push('/more/accounts/add'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add account'),
                ),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue:
                  relevantCategories.any((item) => item.id == _categoryId)
                  ? _categoryId
                  : null,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final category in relevantCategories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _categoryId = value),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Date'),
              subtitle: Text(DateFormat.yMMMMd().format(_occurredAt)),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'Optional',
              ),
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: const Text('Exclude from reports'),
              subtitle: const Text(
                'Keep it in the ledger without changing totals.',
              ),
              value: _isExcluded,
              onChanged: (widget.initial?.status ?? 'posted') != 'posted'
                  ? null
                  : (value) => setState(() => _isExcluded = value),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? 'Saving…'
                    : widget.initial?.needsReview == true && !_isExcluded
                    ? 'Save and approve'
                    : 'Save transaction',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
