import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/data_management/data/transaction_files.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class StatementEntry {
  const StatementEntry(
    this.date,
    this.description,
    this.signedPaise,
    this.reference, {
    this.balance,
  });
  final DateTime date;
  final String description;
  final int signedPaise;
  final String? reference;
  final int? balance;
  String get identity => jsonEncode([
    date.toIso8601String(),
    signedPaise,
    description,
    reference,
    balance,
  ]);
  ParsedSmsTransaction parsed(
    String account,
    String source,
    int occurrence, {
    bool mismatch = false,
  }) {
    final key = sha256
        .convert(
          utf8.encode(jsonEncode([source, account, identity, occurrence])),
        )
        .toString();
    final atm =
        RegExp(r'\bATM\b', caseSensitive: false).hasMatch(description) &&
        signedPaise < 0;
    final settlement = RegExp(
      r'(?:credit card|cc|card)\s*(?:bill\s*)?(?:payment|pymt|settlement)',
      caseSensitive: false,
    ).hasMatch(description);
    return ParsedSmsTransaction(
      raw: RawSms(
        id: key,
        sender: source == 'pdf' ? 'Bank PDF' : 'Bank CSV',
        source: source,
        body: description,
        receivedAt: date,
      ),
      disposition: SmsParseDisposition.parsed,
      fingerprint: key,
      occurredAt: date,
      amountPaise: signedPaise.abs(),
      direction: signedPaise < 0
          ? TransactionDirection.expense
          : RegExp(r'\brefund', caseSensitive: false).hasMatch(description)
          ? TransactionDirection.refund
          : TransactionDirection.income,
      reference: reference,
      merchant: description,
      status: 'posted',
      confidence: 1,
      reason: atm
          ? 'ATM withdrawal'
          : settlement
          ? 'Card settlement'
          : mismatch
          ? 'Check running balance'
          : null,
    );
  }
}

class StatementReader {
  final entries = <StatementEntry>[];
  final skipped = <int>[];
  final mismatches = <int>{};
  void _checkBalances() {
    // A statement may run newest-first. Only check when dates establish its order.
    if (entries.length < 2) return;
    final order = entries.first.date.compareTo(entries.last.date);
    if (order == 0) return;
    final step = order < 0 ? 1 : -1;
    for (
      var i = order < 0 ? 1 : entries.length - 2;
      i >= 0 && i < entries.length;
      i += step
    ) {
      final previous = entries[i - step], current = entries[i];
      if (previous.date.isAfter(current.date)) {
        mismatches.clear();
        return;
      }
      if (previous.balance != null &&
          current.balance != null &&
          previous.balance! + current.signedPaise != current.balance) {
        mismatches.add(i);
      }
    }
  }

  static final _date = RegExp(
    r'^(\d{1,4})[-/.](\d{1,2})[-/.](\d{2,4})(?:$|[ T])',
  );
  static DateTime? _parseDate(String text) {
    final m = _date.firstMatch(text);
    if (m == null) return null;
    final iso = m[1]!.length == 4;
    final d = int.parse(m[iso ? 3 : 1]!);
    final month = int.parse(m[2]!);
    var year = int.parse(m[iso ? 1 : 3]!);
    if (year < 100) year += 2000;
    if (!TransactionFiles.validDay(year, month, d) ||
        year < 1900 ||
        year > 2200) {
      return null;
    }
    return DateTime(year, month, d);
  }

  static int? _money(String amount) => MoneyFormatter.parseToPaise(
    amount
        .replaceFirst(RegExp(r'^(?:INR|Rs\.?|₹)\s*', caseSensitive: false), '')
        .trim(),
  );
  static String? _ref(String raw) {
    final ref = raw.trim().toUpperCase();
    return RegExp(r'^(?=[A-Z0-9-]*\d)[A-Z0-9-]{6,40}$').hasMatch(ref)
        ? ref
        : null;
  }

  void _add(
    int row,
    DateTime? day,
    String name,
    int? amount,
    String reference, [
    int? balance,
  ]) {
    if (RegExp(
          r'^(?:opening|closing|available|brought forward|carried forward)\s*(?:balance|bal)\b',
          caseSensitive: false,
        ).hasMatch(name.trim()) ||
        day == null ||
        name.trim().isEmpty ||
        name.length > 240 ||
        amount == null ||
        amount == 0) {
      skipped.add(row);
      return;
    }
    final embedded = RegExp(
      r'(?:\bUPI[/-]|\bUTR[: ]+|\bREF[: ]+)([a-z0-9]{6,40})\b',
      caseSensitive: false,
    ).firstMatch(name);
    entries.add(
      StatementEntry(
        day,
        name.trim(),
        amount,
        _ref(reference) ?? _ref(embedded?[1] ?? ''),
        balance: balance,
      ),
    );
  }

  static int? _columns(String debit, String credit) {
    int? parse(String v) => ['', '-', '--'].contains(v) ? 0 : _money(v);
    final d = parse(debit), c = parse(credit);
    if (d == null || c == null || d < 0 || c < 0 || (d > 0) == (c > 0)) {
      return null;
    }
    return c - d;
  }

  StatementReader.csv(String text) {
    final lines = Csv(autoDetect: true).decode(text.replaceFirst('\uFEFF', ''));
    String normalize(Object? s) => s
        .toString()
        .toLowerCase()
        .replaceAll(RegExp('[^a-z]'), '')
        .replaceAll('inr', '');
    int column(List<String> list, String names) =>
        list.indexWhere((v) => names.split(' ').contains(v));
    const dates = 'date valuedate transactiondate txndate trandate postingdate';
    final start = lines.indexWhere(
      (row) =>
          column(row.map(normalize).toList(), dates) >= 0 && row.length >= 3,
    );
    if (start < 0) {
      throw const FormatException(
        'Choose a bank CSV with a date, description and debit or credit columns.',
      );
    }
    final headers = lines[start].map(normalize).toList();
    final day = column(headers, dates);
    final name = column(
      headers,
      'description narration remarks transactiondetails particulars details merchant transactiondescription',
    );
    final debit = column(
      headers,
      'debit debitamount debitamt withdrawal withdrawalamt withdrawalamount withdrawals dr dramount',
    );
    final credit = column(
      headers,
      'credit creditamount creditamt deposit depositamt depositamount deposits cr cramount',
    );
    final ref = column(
      headers,
      'reference referenceno ref refno chqrefno txnid transactionid utr utrno',
    );
    final total = column(
      headers,
      'balance closingbalance closingbal runningbalance',
    );
    final amount = column(headers, 'amount transactionamount signedamount');
    final status = column(headers, 'status transactionstatus txnstatus');
    final type = column(
      headers,
      'type drcr crdr debitcredit transactiontype direction',
    );
    if (name < 0 || (debit < 0 && credit < 0 && amount < 0)) {
      throw const FormatException(
        'Use a description with separate Debit and Credit columns, or Amount and Type (DR/CR).',
      );
    }
    for (var i = start + 1; i < lines.length; i++) {
      final row = lines[i];
      String cell(int col) =>
          col < 0 || col >= row.length ? '' : row[col].toString().trim();
      if (row.every((v) => v.toString().trim().isEmpty)) continue;
      if (status >= 0 &&
          ![
            'posted',
            'completed',
            'success',
            'successful',
            'settled',
            'cleared',
          ].contains(cell(status).toLowerCase())) {
        skipped.add(i + 1);
        continue;
      }
      int? signed;
      if (debit >= 0 || credit >= 0) {
        signed = _columns(cell(debit), cell(credit));
      } else {
        final value = _money(cell(amount));
        if (value != null) {
          signed = switch (cell(type).toLowerCase()) {
            'dr' || 'debit' || 'expense' => -value.abs(),
            'cr' || 'credit' || 'income' => value.abs(),
            _ => headers[amount] == 'signedamount' ? value : null,
          };
        }
      }
      _add(
        i + 1,
        _parseDate(cell(day)),
        cell(name),
        signed,
        cell(ref),
        _money(cell(total)),
      );
    }
    _checkBalances();
  }
  // Parse only explicit direction markers or two unambiguous money columns.
  // Never infer a payment from the rightmost number (usually the balance).
  StatementReader.pdf(String text) {
    const money = r'(?:[\d,]+\.\d{2}|-|0)';
    final marked = RegExp(
      '^(.+?)\\s+($money)\\s*(DR|CR|DEBIT|CREDIT)(?:\\s+($money))?'
      r'$',
      caseSensitive: false,
    );
    final prefixed = RegExp(
      '^(.+?)\\s+(DR|CR|DEBIT|CREDIT)\\s+($money)(?:\\s+($money))?'
      r'$',
      caseSensitive: false,
    );
    final columns = RegExp(
      '^(.+?)\\s+($money)\\s+($money)\\s+($money)'
      r'$',
    );
    final lines = const LineSplitter().convert(text);
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim().replaceAll(RegExp(r'\s+'), ' ');
      final date = _date.firstMatch(line);
      if (date == null) continue;
      final day = _parseDate(line);
      final rest = line.substring(date.end).trim();
      final suffix = marked.firstMatch(rest);
      final marker = suffix ?? prefixed.firstMatch(rest);
      if (marker != null) {
        if (RegExp(r'(?:^| )[\d,]+\.\d{2}$').hasMatch(marker[1]!)) {
          skipped.add(i + 1);
          continue;
        }
        final value = _money(marker[suffix == null ? 3 : 2]!);
        final debit = marker[suffix == null ? 2 : 3]!.toUpperCase().startsWith(
          'D',
        );
        _add(
          i + 1,
          day,
          marker[1]!,
          debit
              ? value == null
                    ? null
                    : -value
              : value,
          '',
          _money(marker[4] ?? ''),
        );
      } else {
        final c = columns.firstMatch(rest);
        if (c == null) {
          skipped.add(i + 1);
          continue;
        }
        _add(i + 1, day, c[1]!, _columns(c[2]!, c[3]!), '', _money(c[4]!));
      }
    }
    _checkBalances();
  }
}
