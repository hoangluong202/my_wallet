import 'package:drift/drift.dart';
import '../../../../database/app_database.dart';
import '../../../categories/domain/category.dart';
import '../../domain/budget.dart';
import '../models/budget_model.dart';
import 'budget_repository.dart';

class BudgetRepositoryImpl implements BudgetRepository {
  final AppDatabase _database;

  BudgetRepositoryImpl(this._database);

  // Helper: fetch all categories and build a lookup map
  Future<Map<String, Category>> _getCategoryMap() async {
    final categoryDataList = await _database.categoryDao.getAllCategories();
    return {
      for (final c in categoryDataList)
        c.id: Category(
          id: c.id,
          name: c.name,
          type: CategoryType.values.firstWhere(
            (e) => e.name == c.type,
            orElse: () => CategoryType.expense,
          ),
          iconCode: c.iconCode,
          description: c.description,
          parentCategoryId: c.parentCategoryId,
          createdAt: c.createdAt,
          updatedAt: c.updatedAt,
        ),
    };
  }

  bool _parentChildOverlap(
    String leftId,
    String rightId,
    Map<String, Category> categories,
  ) {
    return categories[leftId]?.parentCategoryId == rightId ||
        categories[rightId]?.parentCategoryId == leftId;
  }

  DateTime _monthStart(DateTime date) => DateTime(date.year, date.month);
  DateTime _monthEnd(DateTime date) => DateTime(date.year, date.month + 1, 0);

  Future<BudgetRevisionData?> _revisionForPeriod(BudgetData item) async {
    final month = _monthStart(item.startDate);
    final revisions = await _database.budgetRevisionDao.getForBudget(item.id);
    return revisions
        .where((r) => _monthStart(r.effectiveMonth) == month)
        .lastOrNull;
  }

  Future<Budget> _resolveBudget(
    BudgetData item,
    Map<String, Category> categories,
  ) async {
    final revision = await _revisionForPeriod(item);
    final categoryId = revision?.categoryId ?? item.categoryId;
    return BudgetModel.toEntity(
      item,
      category: categories[categoryId],
    ).copyWith(
      categoryId: categoryId,
      estimatedAmount: revision?.amount ?? item.estimatedAmount,
      startDate: _monthStart(item.startDate),
      endDate: _monthEnd(item.startDate),
    );
  }

  Future<List<Budget>> _resolveMonthlyBudgets(List<BudgetData> data) async {
    if (data.isEmpty) return const [];
    final categories = await _getCategoryMap();
    return [for (final item in data) await _resolveBudget(item, categories)];
  }

  Future<void> _validateBudget(Budget candidate, {String? excludingId}) async {
    if (_monthStart(candidate.startDate) != _monthStart(candidate.endDate)) {
      throw StateError('A budget must start and end in the same month');
    }
    final categories = await _getCategoryMap();
    if (categories[candidate.categoryId]?.type != CategoryType.expense) {
      throw StateError('Budgets can only be assigned to expense categories');
    }

    final rows = await _database.budgetDao.forMonth(candidate.startDate).get();
    for (final row in rows) {
      if (row.id == excludingId) continue;
      final item = await _resolveBudget(row, categories);
      if (item.categoryId == candidate.categoryId) {
        throw StateError('Each category can only have one budget per month');
      }
      if (_parentChildOverlap(
        item.categoryId,
        candidate.categoryId,
        categories,
      )) {
        throw StateError(
          'A parent and child category cannot both have budgets in the same month',
        );
      }
    }
  }

  @override
  Future<List<Budget>> getAllBudgets() async {
    final dataList = await _database.budgetDao.getAllBudgets();
    final categoryMap = await _getCategoryMap();
    return BudgetModel.toEntityList(dataList, categoryMap: categoryMap);
  }

  @override
  Stream<List<Budget>> watchAllBudgets() {
    return _database.budgetDao.watchAllBudgets().asyncMap((dataList) async {
      final categoryMap = await _getCategoryMap();
      return BudgetModel.toEntityList(dataList, categoryMap: categoryMap);
    });
  }

  @override
  Future<List<Budget>> getBudgetsForMonth(DateTime month) async =>
      _resolveMonthlyBudgets(await _database.budgetDao.forMonth(month).get());

  @override
  Stream<List<Budget>> watchBudgetsForMonth(DateTime month) => _database
      .budgetDao
      .forMonth(month)
      .watch()
      .asyncMap(_resolveMonthlyBudgets);

  @override
  Future<Budget?> getBudgetById(String id) async {
    final data = await _database.budgetDao.getBudgetById(id);
    if (data == null) return null;
    return _resolveBudget(data, await _getCategoryMap());
  }

  @override
  Stream<Budget?> watchBudgetById(String id, {DateTime? month}) {
    if (month != null) {
      return watchBudgetsForMonth(month).map(
        (budgets) => budgets.where((budget) => budget.id == id).firstOrNull,
      );
    }
    return _database.budgetDao.watchBudgetById(id).asyncMap((row) async {
      if (row == null) return null;
      return _resolveBudget(row, await _getCategoryMap());
    });
  }

  @override
  Future<void> addBudget(Budget budget) => addBudgets([budget]);

  @override
  Future<void> addBudgets(List<Budget> budgets) async {
    await _database.transaction(() async {
      for (final budget in budgets) {
        await _validateBudget(budget);
        await _database.budgetDao.insertBudget(BudgetModel.toCompanion(budget));
        await _database.budgetRevisionDao.insert(
          BudgetRevisionsCompanion.insert(
            id: 'initial-${budget.id}',
            budgetId: budget.id,
            categoryId: budget.categoryId,
            effectiveMonth: _monthStart(budget.startDate),
            amount: budget.estimatedAmount,
          ),
        );
      }
    });
  }

  @override
  Future<void> updateBudget(Budget budget) async {
    await _database.transaction(() async {
      final existing = await _database.budgetDao.getBudgetById(budget.id);
      if (existing == null) throw StateError('Budget not found');
      final effectiveMonth = _monthStart(existing.startDate);
      if (_monthStart(budget.startDate) != effectiveMonth) {
        throw StateError('Cannot move an existing budget to another month');
      }
      await _validateBudget(budget, excludingId: existing.id);
      // The v14 migration used the exact start date, sometimes mid-month.
      final revision = await _revisionForPeriod(existing);
      await _database.budgetRevisionDao.upsert(
        BudgetRevisionsCompanion.insert(
          id: 'revision-${budget.id}-${effectiveMonth.year}-${effectiveMonth.month}',
          budgetId: budget.id,
          categoryId: budget.categoryId,
          effectiveMonth: revision?.effectiveMonth ?? effectiveMonth,
          amount: budget.estimatedAmount,
        ),
      );
      await _database.budgetDao.updateBudget(
        BudgetsCompanion(
          id: Value(existing.id),
          categoryId: Value(budget.categoryId),
          estimatedAmount: Value(budget.estimatedAmount),
          startDate: Value(existing.startDate),
          endDate: Value(existing.endDate),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  @override
  Future<void> deleteBudget(String id) async {
    await _database.budgetDao.deleteBudget(id);
  }
}
