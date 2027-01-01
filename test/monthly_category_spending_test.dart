import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/auth/presentation/home/widgets/daily_income_expense_chart.dart';
import 'package:my_wallet/features/categories/presentation/list/categories_viewmodel.dart';
import 'package:my_wallet/features/transactions/presentation/model/monthly_spending.dart';
import 'package:my_wallet/features/transactions/presentation/viewmodel/transactions_viewmodel.dart';

void main() {
  late AppDatabase db;
  late TransactionsViewModel vm;
  setUp(() async {
    db = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: db);
    vm = getIt<TransactionsViewModel>();
    await db.customStatement(
      "INSERT INTO wallets VALUES ('w','Cash',0,1,0,1,1)",
    );
    await db.customStatement(
      "INSERT INTO categories VALUES ('f','Food',1,'expense',NULL,NULL,1,1),('c','Lunch',1,'expense',NULL,'f',1,1),('r','Rent',1,'expense',NULL,NULL,1,1),('s','Salary',1,'income',NULL,NULL,1,1),('l','Loan',1,'loan',NULL,NULL,1,1)",
    );
  });
  tearDown(() async {
    await getIt.reset();
    await db.close();
  });
  Future<void> add(String id, String category, DateTime date, int amount) =>
      db.customStatement(
        'INSERT INTO transactions VALUES (?,?,?, ?,NULL,?,1,1)',
        [id, category, 'w', amount, date.millisecondsSinceEpoch ~/ 1000],
      );
  test(
    'months span New Year and include empty months, parent and direct child only once',
    () async {
      await add('1', 'c', DateTime(2025, 12, 31, 23, 59, 59), 100);
      await add('2', 'f', DateTime(2025, 12), 50);
      await add('3', 'r', DateTime(2026, 2), 500);
      await add('4', 's', DateTime(2026, 2), 300);
      await add('5', 'l', DateTime(2026, 2), 400);
      await add('6', 'f', DateTime(2026, 3), 900);
      final data = MonthlySpending(
        await vm.watchAllTransactions().first,
        await getIt<CategoriesViewModel>().loadCategories,
        DateTime(2026, 2),
        3,
      );
      expect(data.selection([]), ['r', 'f']);
      expect(data.selection(['c', 'f', 's', 'l']), ['c']);
      expect(data.total('f'), 150);
      expect(data.value('c', 0), 100);
      expect(data.value('r', 1), 0);
      expect(data.value('r', 2), 500);
      expect(data.expenses.keys, unorderedEquals(['f', 'c', 'r']));
    },
  );
  testWidgets(
    'compare, select a child, switch periods, and refresh after deletion',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await add('1', 'c', DateTime.now(), 10000);
      await add('2', 'f', DateTime.now(), 5000);
      await add('3', 'r', DateTime.now(), 25000);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [DailyIncomeExpenseChart(transactionsViewModel: vm)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      List<BarChartGroupData> bars() =>
          tester.widget<BarChart>(find.byType(BarChart)).data.barGroups;
      await tap('By category');
      expect(bars(), hasLength(6));
      expect(bars().last.barRods.map((r) => r.toY), [25000, 15000]);
      await tap('Choose categories');
      expect(find.text('Overlaps a selected category'), findsOneWidget);
      await tap('Clear');
      await tap('Food › Lunch');
      await tap('Apply');
      await tap('12M');
      expect(bars(), hasLength(12));
      expect(bars().last.barRods.single.toY, 10000);
      await tap('Overview');
      await tap('By category');
      expect(bars().last.barRods.single.toY, 10000);
      await db.transactionDao.deleteTransaction('1');
      await tester.pumpAndSettle();
      expect(find.text('No spending in this period.'), findsOneWidget);
    },
  );
}
