import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/app/router.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/accounts/data/repositories/drift_account_repository.dart';
import 'package:money_matters/features/accounts/domain/entities/ledger_account.dart';
import 'package:money_matters/features/sms_intelligence/presentation/providers/sms_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:money_matters/features/sms_intelligence/domain/entities/raw_sms.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer scope;
  Future<void> start(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    db = AppDatabase(NativeDatabase.memory());
    scope = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        smsPermissionProvider.overrideWith(
          (ref) async => PermissionStatus.denied,
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: const MoneyMattersBootstrap(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    scope.dispose();
    await tester.pumpAndSettle();
    await db.close();
    await tester.pump();
  }

  testWidgets(
    'First debit opens the picker, and the next payment reuses the choice',
    (tester) async {
      await start(tester, const Size(390, 860));
      Future<void> pay(String id) async {
        await scope
            .read(smsImportServiceProvider)
            .processMessage(
              RawSms(
                id: id,
                sender: 'VM-HDFCBK',
                body: 'INR 123 debited from a/c XX1234 to GREEN SHOP. Ref $id.',
                receivedAt: DateTime.now(),
              ),
            );
        await tester.pumpAndSettle();
      }

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pay('123456');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(
        (await db.select(db.syncState).get()).where(
          (s) => s.key.startsWith('category:'),
        ),
        hasLength(1),
      );
      expect(find.text('Choose a category'), findsOneWidget);
      await tester.ensureVisible(find.text('Groceries'));
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();
      await pay('123457');
      expect(find.text('Choose a category'), findsNothing);
      final tx = await db.select(db.transactions).get();
      expect(tx, hasLength(2));
      expect(tx.every((t) => t.categoryId == 'expense-groceries'), isTrue);
      await close(tester);
    },
  );

  for (final size in [const Size(320, 680), const Size(800, 384)]) {
    testWidgets('Navigation and import screens fit $size in dark mode', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await start(tester, size);
      for (final path in [
        '/home',
        '/transactions',
        '/plan',
        '/insights',
        '/more',
        '/more/sms',
        '/more/statement',
        '/more/accounts',
        '/more/assistant',
        '/more/data',
        '/more/privacy',
        '/more/accounts/add',
        '/more/categories',
        '/more/preferences',
        '/more/sms/review',
        '/transactions/transfer',
        '/transactions/add',
      ]) {
        scope.read(routerProvider).go(path);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: path);
      }
      await close(tester);
    });
  }
  testWidgets(
    'Pasted email is held until approved and appears with its source',
    (tester) async {
      await start(tester, const Size(412, 960));
      await DriftAccountRepository(db).create(
        const AccountDraft(
          name: 'Main',
          type: AccountType.bank,
          maskedNumber: '1234',
          institution: 'HDFC Bank',
        ),
      );
      Future<void> tap(String text) async {
        final finder = find.text(text);
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap('Import');
      await tester.ensureVisible(find.text('Paste email alert'));
      await tester.tap(find.text('Paste email alert'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(
        find.byType(TextField),
        'HDFC Bank INR 250 debited from account XX1234 to METRO. Ref 123456789.',
      );
      await tap('Check alert');
      final item = await db.select(db.transactions).getSingle();
      expect(item.needsReview, isTrue);
      await tap('1 to review');
      await tap('Approve');
      final approved = await db.select(db.transactions).getSingle();
      expect(approved.needsReview, isFalse);
      expect(approved.reviewReason, isNull);
      scope.read(routerProvider).go('/transactions/view/${approved.id}');
      await tester.pumpAndSettle();
      expect(find.text('Email'), findsOneWidget);
      await close(tester);
    },
  );
}
