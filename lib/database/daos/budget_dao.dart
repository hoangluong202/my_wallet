import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/budgets_table.dart';

part 'budget_dao.g.dart';

@DriftAccessor(tables: [Budgets])
class BudgetDao extends DatabaseAccessor<AppDatabase> with _$BudgetDaoMixin {
  BudgetDao(super.db);

  Future<List<BudgetData>> getAllBudgets() {
    return (select(budgets)..orderBy([
          (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
        ]))
        .get();
  }

  Stream<List<BudgetData>> watchAllBudgets() {
    return (select(budgets)..orderBy([
          (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
        ]))
        .watch();
  }

  // Filter the stored period before resolving revisions. A later change
  // to a limit does not create another monthly budget.
  Selectable<BudgetData> forMonth(DateTime month) {
    final first = DateTime(month.year, month.month);
    final next = DateTime(month.year, month.month + 1);
    return select(budgets)
      ..where(
        (item) =>
            item.startDate.isBiggerOrEqualValue(first) &
            item.startDate.isSmallerThanValue(next) &
            item.endDate.isBiggerOrEqualValue(first) &
            item.endDate.isSmallerThanValue(next),
      )
      ..orderBy([(item) => OrderingTerm.desc(item.createdAt)]);
  }

  Future<BudgetData?> getBudgetById(String id) {
    return (select(budgets)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Stream<BudgetData?> watchBudgetById(String id) {
    return (select(budgets)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<List<BudgetData>> getBudgetsByCategory(String categoryId) {
    return (select(
      budgets,
    )..where((t) => t.categoryId.equals(categoryId))).get();
  }

  Future<int> insertBudget(BudgetsCompanion budget) {
    return into(budgets).insert(budget);
  }

  Future<bool> updateBudget(BudgetsCompanion budget) {
    return update(budgets).replace(budget);
  }

  // Existing installations may have SQLite foreign key cascades disabled.
  Future<int> deleteBudget(String id) => transaction(() async {
    await (delete(
      attachedDatabase.budgetRevisions,
    )..where((r) => r.budgetId.equals(id))).go();
    return (delete(budgets)..where((t) => t.id.equals(id))).go();
  });

  Future<int> deleteAllBudgets() => transaction(() async {
    await delete(attachedDatabase.budgetRevisions).go();
    return delete(budgets).go();
  });
}
