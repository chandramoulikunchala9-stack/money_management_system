import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/app/app.dart';

void main() {
  testWidgets('app starts on the private empty dashboard', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(child: MoneyMattersBootstrap()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Money Matters'), findsOneWidget);
    expect(find.text('Net cash flow'), findsOneWidget);
    expect(find.text('Your ledger is ready'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
