import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/accounts/presentation/providers/account_providers.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';
import 'package:money_matters/features/imports/data/statement_reader.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/sms_import_summary.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class StatementScreen extends ConsumerStatefulWidget {
  const StatementScreen({super.key});
  @override
  ConsumerState<StatementScreen> createState() => _StatementState();
}

class _StatementState extends ConsumerState<StatementScreen> {
  String? _account;
  StatementReader? _data;
  String _source = 'statement';
  bool _busy = false;
  String? _error;
  final _omit = <int>{};
  SmsImportSummary? _done;

  Future<String?> _password() async {
    var password = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unlock statement'),
        scrollable: true,
        content: TextField(
          autofocus: true,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          onChanged: (v) => password = v,
          decoration: const InputDecoration(
            labelText: 'PDF password',
            helperText: 'Used once on this device.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, password),
            child: const Text('Open PDF'),
          ),
        ],
      ),
    );
  }

  Future<void> _pick(bool pdf) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: [pdf ? 'pdf' : 'csv'],
      );
      if (file == null || !mounted) return;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > 8 * 1024 * 1024) {
          throw const FormatException('Choose a file under 8 MB.');
        }
        bytes.add(chunk);
      }
      final input = bytes.takeBytes();
      StatementReader data;
      if (pdf) {
        String? password;
        while (true) {
          try {
            final text = await importChannel.invokeMethod<String>('pdf', {
              'bytes': input,
              'password': password,
            });
            data = StatementReader.pdf(text ?? '');
            break;
          } on PlatformException catch (e) {
            if (e.code != 'password' || !mounted) {
              throw const FormatException(
                'Use a readable PDF of up to 100 pages, or export a bank CSV.',
              );
            }
            if (password != null) {
              throw const FormatException(
                'Incorrect password. Choose the file and try again.',
              );
            }
            password = await _password();
            if (password == null) return;
          }
        }
      } else {
        data = StatementReader.csv(utf8.decode(input));
      }
      if (data.entries.isEmpty) {
        throw const FormatException(
          'No supported rows. Try a bank CSV with separate debit and credit columns.',
        );
      }
      if (mounted) {
        setState(() {
          _data = data;
          _source = pdf ? 'pdf' : 'statement';
          _omit.clear();
          _done = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is FormatException
              ? e.message
              : 'Could not read this file. Try a different export.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final account = _account!;
    final items = _data!.entries;
    final service = ref.read(smsImportServiceProvider);
    final db = ref.read(databaseProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await db.transaction(() async {
        var summary = const SmsImportSummary();
        final seen = <String, int>{};
        for (final (i, row) in items.indexed) {
          final index = seen.update(
            row.identity,
            (n) => n + 1,
            ifAbsent: () => 0,
          );
          if (_omit.contains(i)) continue;
          summary = summary.add(
            await service.importParsed(
              row.parsed(
                account,
                _source,
                index,
                mismatch: _data!.mismatches.contains(i),
              ),
              accountId: account,
            ),
          );
        }
        return summary;
      });
      if (mounted) {
        setState(() {
          _done = result;
          _data = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Import rolled back. Check the account and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? [];
    final data = _data;
    final done = _done;
    final selected = accounts.any((a) => a.id == _account);
    final count = (data?.entries.length ?? 0) - _omit.length;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bank statement')),
      bottomNavigationBar: data == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: _busy || !selected || count < 1 ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(_busy ? 'Matching…' : 'Match $count entries'),
              ),
            ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        itemCount: 1 + (data?.entries.length ?? 0),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (done != null) ...[
                  Panel(
                    inset: 18,
                    child: Column(
                      children: [
                        const Glyph(Icons.done_all_rounded),
                        const SizedBox(height: 10),
                        Text(
                          '${done.imported} new · ${done.duplicates} matched',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text('${done.needsReview} need review'),
                        TextButton(
                          onPressed: () => context.push('/more/sms/review'),
                          child: const Text('Review imports'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Compare your bank’s records with the ledger. Exact matches stay linked and possible duplicates wait for review.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  initialValue: selected ? _account : null,
                  isExpanded: true,
                  items: [
                    for (final a in accounts)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Statement account',
                    prefixIcon: Icon(Icons.account_balance_outlined),
                  ),
                  onChanged: _busy ? null : (v) => setState(() => _account = v),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => context.push('/more/accounts/add'),
                    child: const Text('Add account'),
                  ),
                ),
                Panel(
                  child: Column(
                    children: [
                      MenuRow(
                        Icons.table_chart_outlined,
                        'Bank CSV',
                        'Date, description, debit and credit, or amount with DR/CR.',
                        _busy ? null : () => _pick(false),
                      ),
                      const Divider(indent: 70),
                      MenuRow(
                        Icons.picture_as_pdf_outlined,
                        'Text PDF',
                        'Dated rows with DR/CR or explicit debit, credit and balance columns.',
                        _busy ? null : () => _pick(true),
                      ),
                    ],
                  ),
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                if (data == null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Files stay on this device. Scanned images and some bank layouts cannot be read. Check the preview before importing.',
                  ),
                  TextButton(
                    onPressed: () => context.push('/more/data'),
                    child: const Text('Use a Money Matters CSV instead'),
                  ),
                ] else ...[
                  BlockTitle(
                    '${data.entries.length} recognized',
                    action: count == 0 ? 'Select all' : 'Clear selection',
                    onTap: _busy
                        ? null
                        : () => setState(() {
                            _omit.clear();
                            if (count > 0) {
                              _omit.addAll(
                                List.generate(data.entries.length, (i) => i),
                              );
                            }
                          }),
                  ),
                  if (data.skipped.isNotEmpty)
                    Text(
                      'Skipped ${data.skipped.length} unclear rows. Check lines ${data.skipped.take(8).join(", ")}.',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  if (data.mismatches.isNotEmpty)
                    Text(
                      'Running balance differs on ${data.mismatches.length} rows. Check for missing entries or incorrect amounts.',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  if (_source == 'pdf')
                    const Text(
                      'Only recognized rows are shown. Compare with the original PDF.',
                    ),
                  const Divider(),
                ],
              ],
            );
          }
          final i = index - 1;
          final item = data!.entries[i];
          return CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: !_omit.contains(i),
            onChanged: _busy
                ? null
                : (v) => setState(() {
                    if (v == true) {
                      _omit.remove(i);
                    } else {
                      _omit.add(i);
                    }
                  }),
            title: Text(item.description),
            secondary: data.mismatches.contains(i)
                ? Tooltip(
                    message: 'Check running balance',
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: theme.colorScheme.error,
                    ),
                  )
                : null,
            subtitle: Text(
              '${DateFormat.yMMMd().format(item.date)} · ${MoneyFormatter.format(item.signedPaise, showSign: true)}${item.balance == null ? "" : "\nBalance ${MoneyFormatter.format(item.balance!)}"}',
            ),
          );
        },
      ),
    );
  }
}
