import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/analytics/domain/entities/date_range_selection.dart';
import 'package:money_matters/features/analytics/domain/repositories/analytics_repository.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/planning/data/planning_repository.dart';
import 'package:money_matters/features/planning/data/recurring_repository.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

typedef FinanceAnswer = ({String text, Map<String, Object> aggregates});

class FinanceAssistant {
  FinanceAssistant(this.analytics, this.plans, this.recurring, this.db);
  final AnalyticsRepository analytics;
  final PlanningRepository plans;
  final RecurringRepository recurring;
  final AppDatabase db;

  Future<FinanceAnswer> answer(
    String question,
    DateRangeSelection selected,
  ) async {
    final query = question.trim().toLowerCase();
    final now = DateTime.now();
    final lastMonth = DateRangeSelection(
      preset: DateRangePreset.custom,
      start: DateTime(now.year, now.month - 1),
      endExclusive: DateTime(now.year, now.month),
    );

    if (query.contains('budget')) {
      final values = await plans.watchBudgets(now).first;
      return (
        text: values.isEmpty
            ? 'You have no monthly budgets. Set one in Plan.'
            : values
                  .map(
                    (entry) =>
                        '${entry.category}: ${MoneyFormatter.format(entry.spent)} of ${MoneyFormatter.format(entry.budget.limitPaise)}',
                  )
                  .join('\n'),
        aggregates: {
          'budgets': [
            for (final entry in values)
              {
                'spent_paise': entry.spent,
                'limit_paise': entry.budget.limitPaise,
              },
          ],
        },
      );
    }
    if (query.contains('recurring') || query.contains('subscription')) {
      final payments = await recurring.watchTracked().first;
      return (
        text: payments.isEmpty
            ? 'You have no tracked payments. Review suggestions in Plan.'
            : payments
                  .map(
                    (item) =>
                        '${item.name}: ${MoneyFormatter.format(item.expectedAmountPaise)} · ${item.frequency}',
                  )
                  .join('\n'),
        aggregates: {'tracked_count': payments.length},
      );
    }

    final compare =
        RegExp(r'compare|versus|\bvs\b').hasMatch(query) ||
        (query.contains('last month') && query.contains('this month'));
    final DateRangeSelection range;
    if (compare || query.contains('this month')) {
      range = DateRangeSelection.forPreset(DateRangePreset.month, now: now);
    } else if (query.contains('last month')) {
      range = lastMonth;
    } else if (query.contains('this week')) {
      range = DateRangeSelection.forPreset(DateRangePreset.week, now: now);
    } else if (query.contains('this year')) {
      range = DateRangeSelection.forPreset(DateRangePreset.year, now: now);
    } else {
      range = selected;
    }
    if (!RegExp(
      r'spend|spent|expense|income|cash flow|summary|summari[sz]e|merchant|earning|compare|category|insight',
    ).hasMatch(query)) {
      return (
        text: 'Try asking about spending, income, top merchants, budgets, or recurring payments. Choose a period in Home or say “last month”.',
        aggregates: const <String, Object>{},
      );
    }

    final summary = await analytics
        .watchSummary(start: range.start, endExclusive: range.endExclusive)
        .first;
    final dates =
        '${DateFormat.yMMMd().format(range.start)} – ${DateFormat.yMMMd().format(range.endInclusive)}';
    final categories = await db.select(db.categories).get();
    final category = categories
        .where(
          (item) =>
              item.kind == 'expense' &&
              item.name
                  .toLowerCase()
                  .split(' & ')
                  .any(
                    (part) =>
                        part.length >= 4 &&
                        RegExp('\\b${RegExp.escape(part)}\\b').hasMatch(query),
                  ),
        )
        .firstOrNull;
    final amount = category == null
        ? summary.expensePaise
        : summary.categories
                  .where((row) => row.categoryId == category.id)
                  .firstOrNull
                  ?.amountPaise ??
              0;
    final info = <String, Object>{
      'period': dates,
      'expense_paise': amount,
      if (category == null) 'income_paise': summary.incomePaise,
      if (category == null) 'net_paise': summary.netPaise,
    };
    final String response;
    if (compare) {
      final earlier = await analytics
          .watchSummary(
            start: lastMonth.start,
            endExclusive: lastMonth.endExclusive,
          )
          .first;
      final incomeQuery = query.contains('income') || query.contains('earning');
      final previous = incomeQuery
          ? earlier.incomePaise
          : category == null
          ? earlier.expensePaise
          : earlier.categories
                    .where((row) => row.categoryId == category.id)
                    .firstOrNull
                    ?.amountPaise ??
                0;
      info[incomeQuery
              ? 'previous_month_income_paise'
              : 'previous_month_expense_paise'] =
          previous;
      response =
          '${incomeQuery ? 'Income' : category?.name ?? 'Spending'}: ${MoneyFormatter.format(incomeQuery ? summary.incomePaise : amount)} this month and ${MoneyFormatter.format(previous)} last month.';
    } else if (query.contains('merchant')) {
      final entries = db.transactions;
      final merchants = db.merchants;
      final adjustment =
          entries.direction.equals('refund') &
          entries.originalTransactionId.isNotNull();
      final spending = adjustment
          .caseMatch<int>(
            when: {
              const Constant(true): entries.amountPaise * const Constant(-1),
            },
            orElse: entries.amountPaise,
          )
          .sum();
      final rows =
          await (db.select(merchants).join([
                  innerJoin(
                    entries,
                    entries.merchantId.equalsExp(merchants.id),
                    useColumns: false,
                  ),
                ])
                ..addColumns([spending])
                ..where(
                  (entries.direction.equals('expense') | adjustment) &
                      entries.status.equals('posted') &
                      entries.needsReview.equals(false) &
                      entries.isExcluded.equals(false) &
                      entries.occurredAt.isBiggerOrEqualValue(range.start) &
                      entries.occurredAt.isSmallerThanValue(range.endExclusive),
                )
                ..groupBy([merchants.id])
                ..orderBy([OrderingTerm.desc(spending)])
                ..limit(3))
              .get();
      response = rows.isEmpty
          ? 'No identified merchants in this period.'
          : rows
                .map(
                  (row) =>
                      '${row.readTable(merchants).displayName}: ${MoneyFormatter.format(row.read(spending) ?? 0)}',
                )
                .join('\n');
    } else if (category != null) {
      response = '${category.name}: ${MoneyFormatter.format(amount)} spent.';
    } else if (query.contains('income') || query.contains('earning')) {
      response = 'Income: ${MoneyFormatter.format(summary.incomePaise)}.';
    } else {
      final top = summary.categories.firstOrNull;
      response =
          'Income ${MoneyFormatter.format(summary.incomePaise)} · Spending ${MoneyFormatter.format(summary.expensePaise)}\n'
          'Net cash flow ${MoneyFormatter.format(summary.netPaise, showSign: true)}'
          '${top == null ? '' : '\nLargest spending category: ${top.name} (${MoneyFormatter.format(top.amountPaise)}).'}';
    }
    return (text: '$dates\n$response', aggregates: info);
  }
}

enum CloudProvider { openai, gemini }

abstract interface class CloudExplanation {
  Future<String> explain(
    String model,
    String key,
    String question,
    Map<String, Object> aggregates,
  );
}

class ProviderExplanation implements CloudExplanation {
  ProviderExplanation(this.provider);
  final CloudProvider provider;

  @override
  Future<String> explain(
    String model,
    String key,
    String question,
    Map<String, Object> aggregates,
  ) async {
    final openai = provider == CloudProvider.openai;
    final url = openai
        ? Uri.https('api.openai.com', '/v1/chat/completions')
        : Uri.https(
            'generativelanguage.googleapis.com',
            '/v1beta/models/$model:generateContent',
          );
    const instructions =
        'Briefly explain these personal finance aggregates. Amounts are integer paise. Do not invent figures, request private data, or give investment advice.';
    final data = jsonEncode({
      'question': question,
      'approved_aggregates': aggregates,
    });
    final body = openai
        ? {
            'model': model,
            'store': false,
            'messages': [
              {'role': 'system', 'content': instructions},
              {'role': 'user', 'content': data},
            ],
          }
        : {
            'systemInstruction': {
              'parts': [
                {'text': instructions},
              ],
            },
            'contents': [
              {
                'parts': [
                  {'text': data},
                ],
              },
            ],
          };
    final request = http.Request('POST', url)
      ..followRedirects = false
      ..headers.addAll({
        'content-type': 'application/json',
        if (openai) 'authorization': 'Bearer $key' else 'x-goog-api-key': key,
      })
      ..body = jsonEncode(body);
    final client = http.Client();
    try {
      final response = await (() async => http.Response.fromStream(
        await client.send(request),
      ))().timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        throw const FormatException('The provider did not accept the request.');
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final answer = openai
          ? decoded['choices'][0]['message']['content'] as String?
          : (decoded['candidates'][0]['content']['parts'] as List)
                .map((part) => part['text'] as String? ?? '')
                .join('\n');
      if (answer == null || answer.trim().isEmpty) {
        throw const FormatException('Empty response.');
      }
      return answer.trim();
    } finally {
      client.close();
    }
  }
}

final financeAssistantProvider = Provider<FinanceAssistant>(
  (ref) => FinanceAssistant(
    ref.watch(analyticsRepositoryProvider),
    ref.watch(planningRepositoryProvider),
    ref.watch(recurringRepositoryProvider),
    ref.watch(databaseProvider),
  ),
);
const assistantKeyStorage = FlutterSecureStorage();
String assistantKey(CloudProvider provider) =>
    'money_matters_cloud_${provider.name}';

final assistantSettingsProvider = StreamProvider.autoDispose<AiSetting>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.aiSettings).watchSingle();
});
