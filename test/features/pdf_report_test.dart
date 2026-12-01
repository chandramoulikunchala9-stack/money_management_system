import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/data_management/data/pdf_report.dart';

void main() {
  test(
    'builds a PDF report for an empty period without network fonts',
    () async {
      final bytes = await createPdfReport(
        const AnalyticsSummary(
          incomePaise: 0,
          expensePaise: 0,
          categories: [],
          cashFlow: [],
          recentTransactions: [],
        ),
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
      );
      expect(ascii.decode(bytes.take(4).toList()), '%PDF');
    },
  );
}
