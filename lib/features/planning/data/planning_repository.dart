import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/shared/providers/database_provider.dart';
import 'package:uuid/uuid.dart';

typedef BudgetProgress = ({Budget budget, String category, int spent});

class PlanningRepository {
  PlanningRepository(this.db);
  final AppDatabase db;

  Stream<List<BudgetProgress>> watchBudgets(DateTime month) {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1);
    final budgets = db.budgets;
    final entries = db.transactions;
    final categories = db.categories;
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
    final query =
        db.select(budgets).join([
            innerJoin(categories, categories.id.equalsExp(budgets.categoryId)),
            leftOuterJoin(
              entries,
              entries.categoryId.equalsExp(budgets.categoryId) &
                  (entries.direction.equals('expense') | adjustment) &
                  entries.status.equals('posted') &
                  entries.isExcluded.equals(false) &
                  entries.needsReview.equals(false) &
                  entries.occurredAt.isBiggerOrEqualValue(start) &
                  entries.occurredAt.isSmallerThanValue(end),
              useColumns: false,
            ),
          ])
          ..addColumns([spending])
          ..where(budgets.startsOn.isSmallerThanValue(end))
          ..groupBy([budgets.id])
          ..orderBy([OrderingTerm.asc(categories.name)]);

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            budget: row.readTable(budgets),
            category: row.readTable(categories).name,
            spent: row.read(spending) ?? 0,
          ),
      ],
    );
  }

  Future<void> saveBudget(String categoryId, int limit, DateTime month) async {
    if (limit <= 0) throw ArgumentError('Enter a positive budget.');
    await db.transaction(() async {
      final existing = await (db.select(
        db.budgets,
      )..where((row) => row.categoryId.equals(categoryId))).getSingleOrNull();
      await db
          .into(db.budgets)
          .insertOnConflictUpdate(
            BudgetsCompanion.insert(
              id: existing?.id ?? const Uuid().v4(),
              categoryId: categoryId,
              limitPaise: limit,
              startsOn: existing?.startsOn ?? DateTime(month.year, month.month),
              createdAt: existing?.createdAt ?? DateTime.now(),
            ),
          );
    });
  }

  Future<void> removeBudget(String id) =>
      (db.delete(db.budgets)..where((row) => row.id.equals(id))).go();

  Stream<List<SavingsGoal>> watchGoals() =>
      (db.select(db.savingsGoals)..orderBy([
            (row) => OrderingTerm.asc(row.isCompleted),
            (row) => OrderingTerm.asc(row.createdAt),
          ]))
          .watch();

  Future<void> saveGoal({
    SavingsGoal? existing,
    required String name,
    required int target,
    required int saved,
    DateTime? targetDate,
  }) async {
    if (name.trim().isEmpty || target <= 0 || saved < 0) {
      throw ArgumentError('Enter a name and valid savings amounts.');
    }
    final now = DateTime.now();
    await db
        .into(db.savingsGoals)
        .insertOnConflictUpdate(
          SavingsGoalsCompanion.insert(
            id: existing?.id ?? const Uuid().v4(),
            name: name.trim(),
            targetPaise: target,
            savedPaise: Value(saved),
            targetDate: Value(targetDate),
            accountId: Value(existing?.accountId),
            isCompleted: Value(saved >= target),
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
  }

  Future<void> removeGoal(String id) =>
      (db.delete(db.savingsGoals)..where((row) => row.id.equals(id))).go();
}

final planningRepositoryProvider = Provider<PlanningRepository>(
  (ref) => PlanningRepository(ref.watch(databaseProvider)),
);

final budgetProgressProvider = StreamProvider.autoDispose
    .family<List<BudgetProgress>, DateTime>(
      (ref, month) => ref.watch(planningRepositoryProvider).watchBudgets(month),
    );

final savingsGoalsProvider = StreamProvider.autoDispose<List<SavingsGoal>>(
  (ref) => ref.watch(planningRepositoryProvider).watchGoals(),
);
