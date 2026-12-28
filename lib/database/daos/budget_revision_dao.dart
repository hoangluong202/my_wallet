import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/budget_revisions_table.dart';

part 'budget_revision_dao.g.dart';

@DriftAccessor(tables: [BudgetRevisions])
class BudgetRevisionDao extends DatabaseAccessor<AppDatabase>
    with _$BudgetRevisionDaoMixin {
  BudgetRevisionDao(super.db);

  Future<int> insert(BudgetRevisionsCompanion value) =>
      into(budgetRevisions).insert(value);

  Future<int> upsert(BudgetRevisionsCompanion value) =>
      into(budgetRevisions).insertOnConflictUpdate(value);

  Future<List<BudgetRevisionData>> getForBudget(String budgetId) =>
      (select(budgetRevisions)
            ..where((item) => item.budgetId.equals(budgetId))
            ..orderBy([(item) => OrderingTerm.asc(item.effectiveMonth)]))
          .get();
}
