import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/budget/data/repositories/budget_repository_impl.dart';
import 'package:my_wallet/features/budget/domain/budget.dart';
import 'package:my_wallet/features/budget/presentation/form/add_budget_page.dart';
import 'package:my_wallet/features/budget/presentation/list/budget_page.dart';
import 'package:my_wallet/features/budget/presentation/list/widgets/budget_card.dart';
import 'package:my_wallet/features/budget/presentation/list/widgets/monthly_summary_card.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    await getIt.reset();
    database = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: database);
  });

  tearDown(() async {
    await getIt.reset();
    await database.close();
  });

  testWidgets('copy draft totals, selection and cancel leave source intact', (
    tester,
  ) async {
    final now = DateTime.now();
    final repo = BudgetRepositoryImpl(database);
    await database.categoryDao.insertCategory(
      CategoriesCompanion.insert(
        id: 'rent',
        name: 'Rent',
        iconCode: 1,
        type: 'expense',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repo.addBudget(
      Budget(
        id: 'old',
        categoryId: 'rent',
        estimatedAmount: 500,
        startDate: DateTime(now.year, now.month - 1),
        endDate: DateTime(now.year, now.month, 0),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: BudgetPage()));
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byIcon(Icons.copy_rounded));
    expect(find.text('Spent 0 đ'), findsOneWidget);
    await tap(find.text('Deselect all'));
    expect(find.text('Selected total  0 đ'), findsOneWidget);
    await tap(find.text('Select all'));
    await tester.enterText(find.byType(TextFormField), '1500');
    await tester.pump();
    expect(find.text('Selected total  1.500 đ'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(await repo.getBudgetsForMonth(now), isEmpty);
    await tap(find.byIcon(Icons.copy_rounded));
    await tap(find.text('Create 1 budget'));
    expect((await repo.getBudgetsForMonth(now)).single.estimatedAmount, 500);
    expect((await repo.getBudgetById('old'))!.estimatedAmount, 500);
  });

  testWidgets('the list and summary follow the arrows and month picker', (
    tester,
  ) async {
    final now = DateTime.now();
    final repo = BudgetRepositoryImpl(database);
    Future<void> seed(String category, int offset, int amount) async {
      await database.categoryDao.insertCategory(
        CategoriesCompanion.insert(
          id: category,
          name: category,
          iconCode: 1,
          type: 'expense',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repo.addBudget(
        Budget(
          id: 'budget-$category',
          categoryId: category,
          estimatedAmount: amount,
          startDate: DateTime(now.year, now.month + offset),
          endDate: DateTime(now.year, now.month + offset + 1, 0),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    await seed('Travel', -1, 400);
    await seed('Food', 0, 700);
    await tester.pumpWidget(const MaterialApp(home: BudgetPage()));
    await tester.pumpAndSettle();

    void expectMonth(String category, int limit) {
      final summary = tester.widget<MonthlySummaryCard>(
        find.byType(MonthlySummaryCard),
      );
      expect(summary.budgets.map((b) => b.categoryName), [category]);
      expect(summary.budgets.single.estimatedAmount, limit);
      expect(
        tester.widget<BudgetCard>(find.byType(BudgetCard)).budget.categoryName,
        category,
      );
    }

    expectMonth('Food', 700);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetCard), findsNothing);
    expect(find.text('No budget this month'), findsOneWidget);
    await tester.tap(find.text('Budget period'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Current month'));
    await tester.pumpAndSettle();
    expectMonth('Food', 700);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    expectMonth('Travel', 400);
  });

  testWidgets(
    'new budget defaults to the selected month and rolls across years',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: AddBudgetPage(initialStartDate: DateTime(2026, 12))),
      );
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('Selected month only'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsOneWidget);
    },
  );

  testWidgets(
    'edit explains the effective period without offering ignored dates',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AddBudgetPage(
            budgetId: 'food',
            initialEstimatedAmount: 500000,
            initialStartDate: DateTime(2026, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Changes apply only to December 2026.'), findsOneWidget);
      expect(find.text('500.000'), findsOneWidget);
      expect(find.text('Date Range'), findsNothing);
    },
  );
}
