import 'package:drift/drift.dart';
import 'budgets_table.dart';
import 'categories_table.dart';

@DataClassName('BudgetRevisionData')
class BudgetRevisions extends Table {
  TextColumn get id => text()();
  TextColumn get budgetId =>
      text().references(Budgets, #id, onDelete: KeyAction.cascade)();
  TextColumn get categoryId => text().references(Categories, #id)();
  DateTimeColumn get effectiveMonth => dateTime()();
  IntColumn get amount => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'UNIQUE(budget_id, effective_month)',
    'CHECK(amount > 0)',
  ];
}
