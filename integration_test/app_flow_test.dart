import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide LockState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/core/security/app_lock.dart';
import 'package:money_matters/features/sms_intelligence/data/services/sms_platform_service.dart';
import 'package:money_matters/features/transactions/presentation/screens/transaction_form_screen.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class _UnlockedTestApp extends AppLock {
  @override
  Future<LockState> build() async => (enabled: false, locked: false);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('checks the SMS channel and records a dashboard expense', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    expect(await SmsPlatformService().isSupported(), isTrue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appLockProvider.overrideWith(_UnlockedTestApp.new),
        ],
        child: const MoneyMattersBootstrap(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Net cash flow'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(NavigationDestination, 'Transactions'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '125.50');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Integration lunch',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final account = find.byType(DropdownButtonFormField<String>).first;
    await tester.ensureVisible(account);
    await tester.tap(account);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash').last);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save transaction');
    await tester.scrollUntilVisible(
      save,
      200,
      scrollable: find
          .descendant(
            of: find.byType(TransactionFormScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Integration lunch'), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Home'));
    await tester.pumpAndSettle();
    expect(find.text('-₹125.50'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
