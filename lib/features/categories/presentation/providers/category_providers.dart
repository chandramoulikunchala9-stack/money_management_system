import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/features/categories/domain/entities/finance_category.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

final categoriesProvider = StreamProvider<List<FinanceCategory>>((ref) {
  final database = ref.watch(databaseProvider);
  final query = database.select(database.categories)
    ..orderBy([(table) => OrderingTerm.asc(table.sortOrder)]);
  return query.watch().map(
    (rows) => [
      for (final row in rows)
        FinanceCategory(
          id: row.id,
          name: row.name,
          kind: row.kind,
          iconName: row.iconName,
          colorValue: row.colorValue,
        ),
    ],
  );
});
