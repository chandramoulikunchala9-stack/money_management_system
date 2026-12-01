import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class CategorySpending {
  const CategorySpending({
    required this.categoryId,
    required this.name,
    required this.colorValue,
    required this.amountPaise,
  });

  final String categoryId;
  final String name;
  final int colorValue;
  final int amountPaise;
}

class CashFlowPoint {
  const CashFlowPoint({
    required this.date,
    required this.incomePaise,
    required this.expensePaise,
  });

  final DateTime date;
  final int incomePaise;
  final int expensePaise;
}

class AnalyticsSummary {
  const AnalyticsSummary({
    required this.incomePaise,
    required this.expensePaise,
    required this.categories,
    required this.cashFlow,
    required this.recentTransactions,
  });

  final int incomePaise;
  final int expensePaise;
  final List<CategorySpending> categories;
  final List<CashFlowPoint> cashFlow;
  final List<LedgerTransaction> recentTransactions;

  int get netPaise => incomePaise - expensePaise;
  bool get isEmpty => incomePaise == 0 && expensePaise == 0;
}
