import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_matters/app/app.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/data_management/data/transaction_files.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

void main() {
  Future<AppDatabase> start(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase(NativeDatabase.memory());
    final day = DateTime.now().toIso8601String().split('T').first;
    await TransactionFiles(db).importCsv(
      Uint8List.fromList(
        utf8.encode(
          'id,date,direction,amount_paise,description\n'
          '$id,$day,expense,45000,Imported lunch',
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MoneyMattersBootstrap(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Imported lunch'), findsOneWidget);
    return db;
  }

  Future<void> close(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await db.close();
    await tester.pump();
  }

  testWidgets('Cash flow strip is visible with a posted expense', (
    tester,
  ) async {
    final db = await start(tester, 'lunch');
    final strip = find.descendant(
      of: find.byWidgetPredicate((w) => w is SizedBox && w.height == 12),
      matching: find.byType(ColoredBox),
    );
    expect(strip, findsOneWidget);
    final size = tester.getSize(strip);
    await close(tester, db);
    expect(size.height, 12, reason: 'Actual expense bar size is $size');
  });
  testWidgets('Tapping a CSV entry whose ID is add opens that transaction', (
    tester,
  ) async {
    final db = await start(tester, 'add');
    await tester.ensureVisible(find.text('Imported lunch'));
    await tester.tap(find.text('Imported lunch'));
    await tester.pumpAndSettle();
    final titles = tester
        .widgetList<Text>(
          find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
        )
        .map((t) => t.data)
        .toList();
    await close(tester, db);
    expect(titles, contains('Transaction details'));
  });
}
