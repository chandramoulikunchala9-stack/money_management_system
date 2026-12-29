import 'package:drift/drift.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/sms_intelligence/domain/entities/parsed_sms_transaction.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

import 'package:money_matters/features/sms_intelligence/domain/services/payment_identity.dart';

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
    final merchant = parsed.merchant?.trim().toLowerCase();
    final ai = await _database.select(_database.aiSettings).getSingle();
    final kind = parsed.direction?.isCredit == true ? 'income' : 'expense';
    if (merchant != null && ai.onDeviceEnabled) {
      for (final rule in rules.where(
        (r) => r.matchType == 'chosen' || r.matchType == 'learned',
      )) {
        if (PaymentIdentity.merchantKey(rule.pattern) !=
            PaymentIdentity.merchantKey(merchant)) {
          continue;
        }
        final c =
            await (_database.select(_database.categories)..where(
                  (c) => c.id.equals(rule.categoryId) & c.kind.equals(kind),
                ))
                .getSingleOrNull();
        if (c != null) return c.id;
      }
    }
    for (final rule in rules) {
      final matches = switch (rule.matchType) {
        'exact' => merchant == rule.pattern.toLowerCase().trim(),
        'regex' => _safeRegex(rule.pattern, searchable),
        'chosen' || 'learned' => false,
        _ => searchable.contains(rule.pattern.toLowerCase()),
      };
      if (matches) return rule.categoryId;
    }

    if (merchant != null && !merchant.contains('@') && ai.onDeviceEnabled) {
      final tokens = _tokens(merchant);
      final scores = <String, double>{};
      for (final sample in rules.where((rule) => rule.matchType == 'learned')) {
        final sampleTokens = _tokens(sample.pattern);
        if (sampleTokens.isEmpty || tokens.isEmpty) continue;
        final score =
            tokens.intersection(sampleTokens).length /
            tokens.union(sampleTokens).length;
        if (score >= 0.67 && score > (scores[sample.categoryId] ?? 0)) {
          scores[sample.categoryId] = score;
        }
      }
      final ranked = scores.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final best = ranked.firstOrNull;
      final expectedKind = parsed.direction?.isCredit == true
          ? 'income'
          : 'expense';
      if (best != null &&
          (ranked.length == 1 || best.value > ranked[1].value)) {
        final category =
            await (_database.select(_database.categories)..where(
                  (row) =>
                      row.id.equals(best.key) & row.kind.equals(expectedKind),
                ))
                .getSingleOrNull();
        if (category != null) return category.id;
      }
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

  Set<String> _tokens(String name) =>
      RegExp(r'[a-z]{3,}')
          .allMatches(name.toLowerCase())
          .map((match) => match[0]!)
          .toSet();
}
