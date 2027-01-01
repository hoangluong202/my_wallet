import '../../domain/budget.dart';

abstract class BudgetRepository {
  Future<List<Budget>> getAllBudgets();
  Future<List<Budget>> getBudgetsForMonth(DateTime month);
  Stream<List<Budget>> watchAllBudgets();
  Stream<List<Budget>> watchBudgetsForMonth(DateTime month);
  Future<Budget?> getBudgetById(String id);
  Stream<Budget?> watchBudgetById(String id, {DateTime? month});
  Future<void> addBudget(Budget budget);
  Future<void> addBudgets(List<Budget> budgets);
  Future<void> updateBudget(Budget budget);
  Future<void> deleteBudget(String id);
}
