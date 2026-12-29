import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';

void main() {
  testWidgets('app starts on the private empty dashboard', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          analyticsSummaryProvider.overrideWith(
            (ref) => Stream.value(
              const AnalyticsSummary(
                incomePaise: 0,
                expensePaise: 0,
                categories: [],
                cashFlow: [],
                recentTransactions: [],
              ),
            ),
          ),
        ],
        child: const MoneyMattersBootstrap(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Money Matters'), findsOneWidget);
    expect(find.text('Net cash flow'), findsOneWidget);
    expect(find.text('Your ledger is ready'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('populated dashboard renders the recent ledger entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          analyticsSummaryProvider.overrideWith(
            (ref) => Stream.value(
              AnalyticsSummary(
                incomePaise: 0,
                expensePaise: 12550,
                categories: const [],
                cashFlow: const [],
                recentTransactions: [
                  LedgerTransaction(
                    id: 'sample-entry',
                    accountId: 'cash',
                    accountName: 'Cash',
                    amountPaise: 12550,
                    direction: TransactionDirection.expense,
                    status: 'posted',
                    source: 'manual',
                    description: 'Sample lunch',
                    occurredAt: DateTime(2026, 12, 1),
                    isExcluded: false,
                    needsReview: false,
                  ),
                ],
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sample lunch'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
