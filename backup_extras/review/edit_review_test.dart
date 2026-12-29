import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/transactions/data/repositories/drift_transaction_repository.dart';
import 'package:money_matters/features/transactions/domain/entities/ledger_transaction.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

void main() {
  testWidgets(
    'Saving just the description after editing the amount keeps the new amount',
    (tester) async {
      tester.view.physicalSize = const Size(412, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftTransactionRepository(db);
      final id = await repo.create(
        TransactionDraft(
          accountId: 'cash-account',
          amountPaise: 10000,
          direction: TransactionDirection.expense,
          description: 'Test lunch',
          occurredAt: DateTime.now(),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: const MoneyMattersBootstrap(),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.widgetWithText(NavigationDestination, 'Transactions'));
      await tap(find.text('Test lunch'));
      await tap(find.byTooltip('Edit transaction'));
      await tester.enterText(find.byType(TextFormField).at(0), '250.00');
      await tap(find.text('Save transaction'));
      final first = (await repo.getById(id))!;
      expect(first.amountPaise, 25000);
      debugPrint(
        'After saving, details show ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(" / ")}',
      );
      await tap(find.byTooltip('Edit transaction'));
      await tester.enterText(find.byType(TextFormField).at(1), 'Updated lunch');
      await tap(find.text('Save transaction'));
      final second = (await repo.getById(id))!;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await db.close();
      await tester.pump();
      expect(second.description, 'Updated lunch');
      expect(second.amountPaise, 25000);
    },
  );
}
