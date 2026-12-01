import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;

Future<Uint8List> createPdfReport(
  AnalyticsSummary summary,
  DateTime start,
  DateTime end,
) {
  final document = pdf.Document(
    title: 'Money Matters financial report',
    author: 'Money Matters',
  );
  String amount(int value) =>
      MoneyFormatter.format(value).replaceAll('₹', 'INR ');
  final dateFormat = DateFormat('d MMM yyyy', 'en_US');
  final dates = '${dateFormat.format(start)} - ${dateFormat.format(end)}';
  document.addPage(
    pdf.MultiPage(
      pageFormat: PdfPageFormat.a4,
      footer: (context) => pdf.Align(
        alignment: pdf.Alignment.centerRight,
        child: pdf.Text('Page ${context.pageNumber} of ${context.pagesCount}'),
      ),
      build: (context) => [
        pdf.Header(level: 0, child: pdf.Text('Money Matters')),
        pdf.Text('Financial report | $dates'),
        pdf.SizedBox(height: 20),
        pdf.Text('Income: ${amount(summary.incomePaise)}'),
        pdf.Text('Expenses: ${amount(summary.expensePaise)}'),
        pdf.Text('Net cash flow: ${amount(summary.netPaise)}'),
        pdf.SizedBox(height: 20),
        pdf.Header(level: 1, child: pdf.Text('Spending by category')),
        if (summary.categories.isEmpty)
          pdf.Text('No recorded expenses in this period.'),
        if (summary.categories.isNotEmpty)
          pdf.TableHelper.fromTextArray(
            headers: ['Category', 'Amount'],
            data: [
              for (final row in summary.categories)
                [
                  row.name.replaceAll(RegExp(r'[^\x20-\x7E]'), '?'),
                  amount(row.amountPaise),
                ],
            ],
          ),
      ],
    ),
  );
  return document.save();
}
