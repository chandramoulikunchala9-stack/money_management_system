import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../domain/payment_evidence.dart';

class PaymentReviewScreen extends StatefulWidget {
  const PaymentReviewScreen({super.key});
  @override
  State<PaymentReviewScreen> createState() => _PaymentReviewScreenState();
}

class _PaymentReviewScreenState extends State<PaymentReviewScreen> {
  static const channel = MethodChannel('money_matters/payment_notifications');
  List<PaymentEvidence> items = [];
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment notifications')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Optional Android notification access. Only supported payment apps are inspected. Candidates are temporary and do not change your ledger. Disable access in Android settings at any time.'),
      OutlinedButton(onPressed: busy ? null : () => invoke('settings'), child: const Text('Notification access settings')),
      FilledButton(onPressed: busy ? null : () => invoke('snapshot'), child: const Text('Refresh detected payments')),
      TextButton(onPressed: busy ? null : () => invoke('clear'), child: const Text('Clear temporary candidates')),
      if (error != null) Text(error!),
      if (items.isEmpty) const Text('No payment candidates loaded.'),
      for (final item in items)
        ListTile(
          title: Text('₹${(item.amountPaise / 100).toStringAsFixed(2)} · ${item.direction.name}'),
          subtitle: Text('${item.source}\n${item.observedAt.toLocal()}'),
        ),
    ]),
  );
}
