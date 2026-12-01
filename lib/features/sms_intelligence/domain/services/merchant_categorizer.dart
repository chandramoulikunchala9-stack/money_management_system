import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

class MerchantCategorizer {
  MerchantCategorizer(this._database);

  final AppDatabase _database;

  Future<String> categorize(ParsedSmsTransaction parsed) async {
    final searchable = '${parsed.merchant ?? ''} ${parsed.raw.body}'
        .toLowerCase();
    final rules =
        await (_database.select(_database.merchantRules)
              ..where((table) => table.isActive.equals(true))
              ..orderBy([(table) => OrderingTerm.desc(table.priority)]))
            .get();
    for (final rule in rules) {
      final matches = switch (rule.matchType) {
        'exact' => searchable.trim() == rule.pattern.toLowerCase().trim(),
        'regex' => _safeRegex(rule.pattern, searchable),
        _ => searchable.contains(rule.pattern.toLowerCase()),
      };
      if (matches) return rule.categoryId;
    }

    if (parsed.direction == TransactionDirection.refund) return 'income-refund';
    if (parsed.direction == TransactionDirection.income) {
      if (searchable.contains('salary')) return 'income-salary';
      if (searchable.contains('interest')) return 'income-interest';
      return 'income-other';
    }

    const keywordCategories = <String, List<String>>{
      'expense-food': ['swiggy', 'zomato', 'restaurant', 'cafe', 'food'],
      'expense-groceries': [
        'bigbasket',
        'blinkit',
        'zepto',
        'grocery',
        'supermarket',
      ],
      'expense-transport': [
        'uber',
        'ola',
        'rapido',
        'metro',
        'irctc',
        'petrol',
        'fuel',
      ],
      'expense-shopping': ['amazon', 'flipkart', 'myntra', 'ajio'],
      'expense-bills': [
        'electricity',
        'airtel',
        'jio',
        'vodafone',
        'broadband',
        'utility',
      ],
      'expense-health': ['hospital', 'pharmacy', 'medical', 'apollo'],
      'expense-housing': ['rent', 'maintenance', 'housing'],
    };
    for (final entry in keywordCategories.entries) {
      if (entry.value.any(searchable.contains)) return entry.key;
    }
    return 'expense-other';
  }

  bool _safeRegex(String pattern, String value) {
    try {
      return RegExp(pattern, caseSensitive: false).hasMatch(value);
    } on FormatException {
      return false;
    }
  }
}
