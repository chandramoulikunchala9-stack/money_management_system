import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';

class AccountFormLoader extends ConsumerWidget {
  const AccountFormLoader({this.accountId, super.key});

  final String? accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (accountId == null) return const AccountFormScreen();
    return ref
        .watch(accountProvider(accountId!))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (error, stack) => const Scaffold(
            body: Center(child: Text('This account could not be loaded.')),
          ),
          data: (account) =>
              AccountFormScreen(key: ValueKey(account?.id), initial: account),
        );
  }
}

class AccountFormScreen extends ConsumerStatefulWidget {
  const AccountFormScreen({this.initial, super.key});

  final LedgerAccount? initial;

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _institutionController;
  late final TextEditingController _numberController;
  late final TextEditingController _balanceController;
  late final TextEditingController _limitController;
  late AccountType _type;
  var _saving = false;
  int? _statementDay;
  int? _dueDay;

  @override
  void initState() {
    super.initState();
    final account = widget.initial;
    _nameController = TextEditingController(text: account?.name);
    _institutionController = TextEditingController(text: account?.institution);
    _numberController = TextEditingController(text: account?.maskedNumber);
    _balanceController = TextEditingController(
      text: account == null
          ? ''
          : (account.openingBalancePaise / 100).toStringAsFixed(2),
    );
    _limitController = TextEditingController(
      text: account?.creditLimitPaise == null
          ? ''
          : (account!.creditLimitPaise! / 100).toStringAsFixed(2),
    );
    _type = account?.type ?? AccountType.bank;
    _statementDay = account?.statementDay;
    _dueDay = account?.paymentDueDay;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _institutionController.dispose();
    _numberController.dispose();
    _balanceController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final draft = AccountDraft(
        name: _nameController.text,
        type: _type,
        institution: _institutionController.text,
        maskedNumber: _numberController.text,
        openingBalancePaise:
            MoneyFormatter.parseToPaise(_balanceController.text) ?? 0,
        creditLimitPaise: _type == AccountType.creditCard
            ? MoneyFormatter.parseToPaise(_limitController.text)
            : null,
        statementDay: _type == AccountType.creditCard ? _statementDay : null,
        paymentDueDay: _type == AccountType.creditCard ? _dueDay : null,
      );
      final repository = ref.read(accountRepositoryProvider);
      if (widget.initial == null) {
        await repository.create(draft);
      } else {
        await repository.update(widget.initial!.id, draft);
      }
      if (mounted) context.pop();
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException
                ? error.message
                : 'Account could not be saved.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initial == null ? 'Add account' : 'Edit account'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            DropdownButtonFormField<AccountType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Account type'),
              items: [
                for (final type in AccountType.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: (value) => setState(() => _type = value ?? _type),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Account name'),
              textCapitalization: TextCapitalization.words,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter an account name.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _institutionController,
              decoration: const InputDecoration(
                labelText: 'Bank or institution',
                hintText: 'Optional',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _numberController,
              decoration: const InputDecoration(
                labelText: 'Last four digits',
                hintText: 'Optional',
              ),
              keyboardType: TextInputType.number,
              maxLength: 4,
            ),
            const SizedBox(height: 4),
            TextFormField(
              controller: _balanceController,
              decoration: InputDecoration(
                labelText: 'Opening balance',
                prefixText: '₹ ',
                helperText: _type == AccountType.creditCard
                    ? 'Enter existing card debt as a negative balance.'
                    : null,
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              validator: (value) =>
                  value != null &&
                      value.trim().isNotEmpty &&
                      MoneyFormatter.parseToPaise(value) == null
                  ? 'Enter a valid balance.'
                  : null,
            ),
            if (_type == AccountType.creditCard) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _limitController,
                decoration: const InputDecoration(
                  labelText: 'Credit limit',
                  prefixText: '₹ ',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) =>
                    (MoneyFormatter.parseToPaise(value ?? '') ?? 0) <= 0
                    ? 'Enter a credit limit.'
                    : null,
              ),
              const SizedBox(height: 16),
              _billingDay(
                'Statement day',
                _statementDay,
                (day) => _statementDay = day,
              ),
              const SizedBox(height: 16),
              _billingDay('Payment due day', _dueDay, (day) => _dueDay = day),
            ],
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save account'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _billingDay(String label, int? initial, ValueChanged<int?> change) =>
      TextFormField(
        initialValue: initial?.toString(),
        decoration: InputDecoration(
          labelText: label,
          hintText: 'Optional, 1–31',
        ),
        keyboardType: TextInputType.number,
        onChanged: (value) => change(int.tryParse(value)),
        validator: (value) {
          if (value == null || value.isEmpty) return null;
          final day = int.tryParse(value);
          return day == null || day < 1 || day > 31
              ? 'Enter a day from 1 to 31.'
              : null;
        },
      );
}
