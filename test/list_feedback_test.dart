import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/core/widgets/list_feedback.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/budget/presentation/list/budget_page.dart';
import 'package:my_wallet/features/budget/presentation/form/add_budget_page.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/categories/presentation/list/categories_page.dart';
import 'package:my_wallet/features/categories/presentation/form/add_category_page.dart';
import 'package:my_wallet/features/wallets/presentation/list/wallets_page.dart';
import 'package:my_wallet/features/wallets/presentation/form/wallet_form_page.dart';

void main() {
  testWidgets(
    'retry hides internal errors and reconnects once on a short screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 260));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var attempts = 0;
      Widget app() => MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: LiveData<int>(
              label: 'wallets',
              load: () {
                attempts++;
                return attempts == 1
                    ? Stream.error(StateError('SQLite private details'))
                    : Stream.value(42);
              },
              builder: (_, value) => Text('Result $value'),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.textContaining('SQLite'), findsNothing);
      expect(find.text('Could not load wallets'), findsOneWidget);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Result 42'), findsOneWidget);
      expect(attempts, 2);
      expect(tester.takeException(), isNull);
    },
  );

  group('empty lists', () {
    late AppDatabase db;
    setUp(() async {
      await getIt.reset();
      db = AppDatabase.forTesting(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      await setupDependencies(database: db);
    });
    tearDown(() async {
      await getIt.reset();
      await db.close();
    });
    Future<void> open(WidgetTester tester, Widget page) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pumpAndSettle();
    }

    testWidgets('empty wallet action opens creation', (tester) async {
      await open(tester, const WalletsPage());
      await tester.tap(find.text('Add wallet'));
      await tester.pumpAndSettle();
      expect(find.byType(AddWalletPage), findsOneWidget);
    });
    testWidgets('selected category type is carried into creation', (
      tester,
    ) async {
      await open(tester, const CategoriesPage());
      await tester.tap(find.text('Income'));
      await tester.pumpAndSettle();
      expect(find.text('No income categories yet'), findsOneWidget);
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AddCategoryPage>(find.byType(AddCategoryPage))
            .preselectedType,
        CategoryType.income,
      );
    });
    testWidgets('budget action follows the selected month', (tester) async {
      final now = DateTime.now();
      await open(tester, const BudgetPage());
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add budget'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add budget'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AddBudgetPage>(find.byType(AddBudgetPage))
            .initialStartDate,
        DateTime(now.year, now.month + 1),
      );
    });
  });
}
