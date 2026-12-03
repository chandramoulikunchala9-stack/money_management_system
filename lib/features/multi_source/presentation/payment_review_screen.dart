import 'package:file_picker/file_picker.dart';
import '../domain/local_import.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';
import '../data/evidence_import.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../domain/payment_evidence.dart';

class PaymentReviewScreen extends ConsumerStatefulWidget {
  const PaymentReviewScreen({super.key});
  @override
  ConsumerState<PaymentReviewScreen> createState() => _PaymentReviewScreenState();
}

class _PaymentReviewScreenState extends ConsumerState<PaymentReviewScreen> {
  static const channel = MethodChannel('money_matters/payment_notifications');
  List<PaymentEvidence> items = [];
  String? accountId;
  String? error;
  bool busy = false;

  Future<void> invoke(String method) async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try {
      if (method == 'snapshot') {
        final rows = await channel.invokeListMethod<dynamic>(method) ?? [];
        final parser = PaymentNotificationParser();
        final parsed = <PaymentEvidence>[];
        for (final row in rows) {
          if (row is! Map) continue;
          final package = row['packageName'];
          final text = row['text'];
          final time = row['time'];
          if (package is! String || text is! String || time is! int) continue;
          final item = parser.parse(packageName: package, text: text,
            observedAt: DateTime.fromMillisecondsSinceEpoch(time));
          if (item != null) parsed.add(item);
        }
        if (mounted) setState(() => items = parsed);
      } else {
        await channel.invokeMethod<void>(method);
        if (method == 'clear' && mounted) setState(() => items = []);
      }
    } on Object {
      if (mounted) setState(() => error = 'Notification access is unavailable.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> statement(String source) async {
    final account = accountId;
    if (busy || account == null) return;
    setState(() { busy = true; error = null; });
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.custom,
        allowedExtensions: ['csv'], withData: true);
      if (picked == null) return;
      final bytes = picked.files.single.bytes;
      if (bytes == null) throw const FormatException('File unavailable.');
      final parsed = LocalImport.statement(bytes, source, account);
      if (mounted) setState(() => items = parsed);
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } on Object {
      if (mounted) setState(() => error = 'Statement could not be opened.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> email() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(context: context, builder: (ctx) =>
      AlertDialog(title: const Text('Paste one transaction email'),
        content: TextField(controller: controller, maxLines: 5),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Next'))]));
    controller.dispose();
    if (!mounted || text == null) return;
    final date = await showDatePicker(context: context, initialDate: DateTime.now(),
      firstDate: DateTime(2000), lastDate: DateTime.now());
    if (!mounted || date == null) return;
    final item = LocalImport.email(text, date);
    setState(() {
      if (item == null) {
        error = 'No unambiguous payment found.';
      } else {
        items = [...items, item];
        error = null;
      }
    });
  }

  Future<void> save(PaymentEvidence item) async {
    final account = item.accountId ?? accountId;
    if (busy || account == null) return;
    setState(() { busy = true; error = null; });
    try {
      final saved = await EvidenceImport(ref.read(databaseProvider)).save(item, account);
      if (mounted) setState(() {
        if (saved) {
          items.remove(item);
        } else {
          error = 'Possible duplicate. Check the existing ledger before adding manually.';
        }
      });
    } on Object {
      if (mounted) setState(() => error = 'Payment could not be saved.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Transaction imports')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Optional Android notification access. Only supported payment apps are inspected. Candidates are temporary until you confirm them. Disable access in Android settings at any time.'),
      OutlinedButton(onPressed: busy ? null : () => invoke('settings'), child: const Text('Notification access settings')),
      FilledButton(onPressed: busy ? null : () => invoke('snapshot'), child: const Text('Refresh detected payments')),
      TextButton(onPressed: busy ? null : () => invoke('clear'), child: const Text('Clear temporary candidates')),
      DropdownButtonFormField<String>(
        initialValue: accountId,
        decoration: const InputDecoration(labelText: 'Confirm payment account'),
        items: [
          for (final account in ref.watch(accountsProvider).value ?? const [])
            DropdownMenuItem(value: account.id, child: Text(account.name)),
        ],
        onChanged: busy ? null : (value) => setState(() => accountId = value),
      ),
      const Text('Statement CSV columns: date (YYYY-MM-DD), debit, credit, optional reference. Select the account before importing. Review each row.'),
      OutlinedButton(onPressed: busy || accountId == null ? null : () => statement('bank_statement'), child: const Text('Import bank CSV')),
      OutlinedButton(onPressed: busy || accountId == null ? null : () => statement('upi_statement'), child: const Text('Import UPI CSV')),
      OutlinedButton(onPressed: busy ? null : email, child: const Text('Paste email alert')),
      if (error != null) Text(error!),
      if (items.isEmpty) const Text('No payment candidates loaded.'),
      for (final item in items)
        ListTile(
          title: Text('₹${(item.amountPaise / 100).toStringAsFixed(2)} · ${item.direction.name}'),
          trailing: TextButton(onPressed: busy || (item.accountId ?? accountId) == null ? null : () => save(item), child: const Text('Confirm')),
          subtitle: Text('${item.source}\n${item.observedAt.toLocal()}\nAccount: ${item.accountId ?? accountId ?? 'Not selected'}'),
        ),
    ]),
  );
}
