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

  Future<List<Budget>> _resolveBudgetsForMonth(
    List<BudgetData> data,
    DateTime month,
  ) async {
    final target = _monthStart(month);
    final categoryMap = await _getCategoryMap();
    final result = <Budget>[];
    for (final item in data) {
      // A budget belongs only to the month containing both its start and end
      // dates. Do not carry it into later months through its revisions.
      if (_monthStart(item.startDate) != target ||
          _monthStart(item.endDate) != target) {
        continue;
      }
      final revisions = await _database.budgetRevisionDao.getForBudget(item.id);
      final effective =
          revisions
              .where(
                (revision) =>
                    !_monthStart(revision.effectiveMonth).isAfter(target),
              )
              .toList()
            ..sort((a, b) => a.effectiveMonth.compareTo(b.effectiveMonth));
      if (effective.isEmpty) continue;
      final resolved = BudgetModel.toEntity(
        item,
        category: categoryMap[item.categoryId],
      );
      result.add(
        resolved.copyWith(
          categoryId: effective.last.categoryId,
          estimatedAmount: effective.last.amount,
          startDate: target,
          endDate: _monthEnd(target),
          category: categoryMap[effective.last.categoryId],
        ),
      );
    }
    return result;
  }

  Future<void> _validateBudget(Budget candidate, {String? excludingId}) async {
    final categories = await _getCategoryMap();
    final category = categories[candidate.categoryId];
    if (category == null || category.type != CategoryType.expense) {
      throw StateError('Budgets can only be assigned to expense categories');
    }

    final existingData = await _database.budgetDao.getAllBudgets();
    final latestStart = existingData
        .map((item) => _monthStart(item.startDate))
        .fold(
          _monthStart(candidate.startDate),
          (latest, date) => date.isAfter(latest) ? date : latest,
        );
    final existing = await _resolveBudgetsForMonth(existingData, latestStart);
    for (final item in existing) {
      if (item.id == excludingId ||
          !_parentChildOverlap(
            item.categoryId,
            candidate.categoryId,
            categories,
          )) {
        continue;
      }
      throw StateError(
        'A parent and child category cannot both have budgets in the same month',
      );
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
  Stream<List<Budget>> watchBudgetsForMonth(DateTime month) => _database
      .budgetDao
      .watchAllBudgets()
      .asyncMap((data) => _resolveBudgetsForMonth(data, month));

  @override
  Future<Budget?> getBudgetById(String id) async {
    final data = await _database.budgetDao.getBudgetById(id);
    if (data == null) return null;
    final resolved = await _resolveBudgetsForMonth([data], DateTime.now());
    return resolved.firstOrNull;
  }

  @override
  Stream<Budget?> watchBudgetById(String id) {
    return watchBudgetsForMonth(
      DateTime.now(),
    ).map((budgets) => budgets.where((budget) => budget.id == id).firstOrNull);
  }

  @override
  Future<void> addBudget(Budget budget) async {
    await _validateBudget(budget);
    await _database.transaction(() async {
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
    });
  }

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
    await _validateBudget(budget, excludingId: budget.id);
    await _database.transaction(() async {
      final existing = await _database.budgetDao.getBudgetById(budget.id);
      if (existing == null) throw StateError('Budget not found');
      final nowMonth = _monthStart(DateTime.now());
      final startMonth = _monthStart(existing.startDate);
      final effectiveMonth = startMonth.isAfter(nowMonth)
          ? startMonth
          : nowMonth;
      await _database.budgetRevisionDao.upsert(
        BudgetRevisionsCompanion.insert(
          id: 'revision-${budget.id}-${effectiveMonth.year}-${effectiveMonth.month}',
          budgetId: budget.id,
          categoryId: budget.categoryId,
          effectiveMonth: effectiveMonth,
          amount: budget.estimatedAmount,
        ),
      );
      await _database.budgetDao.updateBudget(
        BudgetsCompanion(
          id: Value(existing.id),
          categoryId: Value(existing.categoryId),
          estimatedAmount: Value(existing.estimatedAmount),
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
