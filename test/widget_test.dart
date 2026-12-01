import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/features/analytics/domain/entities/analytics_summary.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';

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
}
