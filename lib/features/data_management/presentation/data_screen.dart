import 'dart:typed_data';

import 'package:go_router/go_router.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/data_management/data/pdf_report.dart';
import 'package:money_matters/features/data_management/data/portable_backup.dart';
import 'package:money_matters/features/data_management/data/transaction_files.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class DataScreen extends ConsumerStatefulWidget {
  const DataScreen({super.key});

  @override
  ConsumerState<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends ConsumerState<DataScreen> {
  var _busy = false;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final message = await action();
      if (mounted && message != null) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } on Object catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Could not complete this file operation.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List?> _pick(String extension, int limit) async {
    final file = await FilePicker.pickFile(
      type: extension == 'csv' ? FileType.custom : FileType.any,
      allowedExtensions: extension == 'csv' ? [extension] : null,
    );
    if (file == null) return null;
    final length = await file.length();
    if (length != null && length > limit) {
      throw const FormatException('This file exceeds the import size limit.');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.readAsByteStream()) {
      if (bytes.length + chunk.length > limit) {
        throw const FormatException('This file exceeds the import size limit.');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  Future<String?> _password({required bool restore}) async {
    final key = GlobalKey<FormState>();
    var password = '';
    var confirmation = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(restore ? 'Restore and replace ledger?' : 'Encrypt backup'),
        scrollable: true,
        content: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                restore
                    ? 'Restoring replaces this device’s ledger, accounts, and plans with the backup.'
                    : 'Use at least 12 characters. Keep this passphrase to restore your backup.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'Passphrase'),
                onChanged: (value) => password = value,
                validator: (value) => (value?.length ?? 0) < 12
                    ? 'Enter at least 12 characters.'
                    : null,
              ),
              if (!restore) ...[
                const SizedBox(height: 12),
                TextFormField(
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Confirm passphrase',
                  ),
                  onChanged: (value) => confirmation = value,
                  validator: (value) =>
                      confirmation != password ? 'Passphrases differ.' : null,
                ),
              ],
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
                Navigator.pop(context, password);
              }
            },
            child: Text(restore ? 'Restore backup' : 'Choose where to save'),
          ),
        ],
      ),
    );
  }

  Future<String?> _exportBackup() async {
    final service = PortableBackup(ref.read(databaseProvider));
    final password = await _password(restore: false);
    if (password == null) return null;
    final bytes = await service.export(password);
    final saved = await FilePicker.saveFile(
      fileName: 'money-matters-backup.mmb',
      bytes: bytes,
    );
    return saved == null ? null : 'Encrypted backup saved.';
  }

  Future<String?> _restore() async {
    final service = PortableBackup(ref.read(databaseProvider));
    final bytes = await _pick('mmb', PortableBackup.maxSize);
    if (bytes == null || !mounted) return null;
    final password = await _password(restore: true);
    if (password == null) return null;
    await service.restore(bytes, password);
    return 'Ledger restored.';
  }

  Future<String?> _exportCsv() async {
    final file = await TransactionFiles(ref.read(databaseProvider)).exportCsv();
    final saved = await FilePicker.saveFile(
      fileName: 'money-matters-transactions.csv',
      bytes: file,
    );
    return saved == null ? null : 'CSV saved.';
  }

  Future<String?> _importCsv() async {
    final service = TransactionFiles(ref.read(databaseProvider));
    final bytes = await _pick('csv', TransactionFiles.maxSize);
    if (bytes == null) return null;
    final result = await service.importCsv(bytes);
    return '${result.imported} imported · ${result.skipped} duplicates or transfer rows skipped';
  }

  Future<String?> _exportPdf() async {
    final range = ref.read(dateRangeProvider);
    final summary = await ref
        .read(analyticsRepositoryProvider)
        .watchSummary(start: range.start, endExclusive: range.endExclusive)
        .first;
    final file = await createPdfReport(
      summary,
      range.start,
      range.endInclusive,
    );
    final saved = await FilePicker.saveFile(
      fileName: 'money-matters-report.pdf',
      bytes: file,
    );
    return saved == null ? null : 'PDF report saved.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Backup and reports')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (_busy) const LinearProgressIndicator(),
        const BlockTitle('Encrypted backup'),
        Panel(
          child: Column(
            children: [
              _tile(
                'Save backup',
                'Protect your accounts, ledger, and plans with a passphrase.',
                Icons.backup_outlined,
                _exportBackup,
              ),
              _tile(
                'Restore backup',
                'Replace your local ledger from a Money Matters backup.',
                Icons.restore,
                _restore,
              ),
            ],
          ),
        ),
        const BlockTitle('Bank statements'),
        Panel(
          child: MenuRow(
            Icons.account_balance_outlined,
            'Match a bank statement',
            'Review a bank CSV or PDF before saving.',
            _busy ? null : () => context.push('/more/statement'),
          ),
        ),
        const BlockTitle('Financial files'),
        const Text('CSV and PDF files are readable wherever you save them.'),
        const SizedBox(height: 10),
        Panel(
          child: Column(
            children: [
              _tile(
                'Export transactions to CSV',
                'Save a spreadsheet-ready ledger.',
                Icons.table_view_outlined,
                _exportCsv,
              ),
              _tile(
                'Import transactions from CSV',
                'Use date, direction, amount_paise and description columns.',
                Icons.upload_file_outlined,
                _importCsv,
              ),
              _tile(
                'Export financial report to PDF',
                'Summarize the date range selected in Home.',
                Icons.picture_as_pdf_outlined,
                _exportPdf,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tile(
    String title,
    String subtitle,
    IconData icon,
    Future<String?> Function() action,
  ) => MenuRow(icon, title, subtitle, _busy ? null : () => _run(action));
}
