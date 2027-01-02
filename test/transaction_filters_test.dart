import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/transactions/presentation/list/transactions_page.dart';
import 'package:my_wallet/features/transactions/presentation/list/transactions_tab_content.dart';
import 'package:my_wallet/features/transactions/presentation/list/transaction_summary_card.dart';
import 'package:my_wallet/features/transactions/presentation/model/transaction_filter.dart';
import 'package:my_wallet/features/transactions/presentation/viewmodel/transactions_viewmodel.dart';

void main() {
  late AppDatabase db;
  final day = DateTime(2024, 2, 29);
  setUp(() async {
    db = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: db);
    await db.customStatement(
      "INSERT INTO wallets VALUES ('w','Cash',0,1,0,1,1),('old','Bank',0,1,1,1,1)",
    );
    await db.customStatement(
      "INSERT INTO categories VALUES ('c','Food',1,'expense',NULL,NULL,1,1),('sub','Lunch',1,'expense',NULL,'c',1,1),('s','Salary',1,'income',NULL,NULL,1,1),('l','Loan',1,'loan',NULL,NULL,1,1)",
    );
    Future<void> add(String id, String c, String w, DateTime date) =>
        db.customStatement(
          'INSERT INTO transactions VALUES (?,?,?,100,NULL,?,1,1)',
          [id, c, w, date.millisecondsSinceEpoch ~/ 1000],
        );
    await add('a', 'c', 'old', day);
    await add('b', 'sub', 'old', DateTime(2024, 2, 29, 23, 59, 59));
    await add('c', 'sub', 'w', day);
    await add('d', 's', 'w', day);
    await add('e', 'l', 'w', DateTime(2024, 3));
  });
  tearDown(() async {
    await getIt.reset();
    await db.close();
  });

  test(
    'day boundaries, multiple types, archived wallet and parent category',
    () async {
      final vm = getIt<TransactionsViewModel>();
      final all = await vm
          .watchPeriod(
            day,
            future: false,
            filter: const TransactionFilter(allTime: true),
          )
          .first;
      expect(all, hasLength(5));
      final parent = all.singleWhere((t) => t.id == 'a');
      final range = DateTimeRange(start: day, end: day);
      final rows = await vm
          .watchPeriod(
            DateTime(2025),
            future: false,
            filter: TransactionFilter(
              range: range,
              types: {CategoryType.expense},
              wallet: parent.wallet,
              category: parent.category,
            ),
          )
          .first;
      expect(rows.map((t) => t.id), unorderedEquals(['a', 'b']));
      final types = await vm
          .watchPeriod(
            day,
            future: false,
            filter: TransactionFilter(
              range: range,
              types: {CategoryType.income, CategoryType.loan},
            ),
          )
          .first;
      expect(types.map((t) => t.id), ['d']);
      final span = await vm
          .watchPeriod(
            day,
            future: false,
            filter: TransactionFilter(
              range: DateTimeRange(start: day, end: DateTime(2024, 3)),
              types: {CategoryType.income, CategoryType.loan},
            ),
          )
          .first;
      expect(span.map((t) => t.id), ['e', 'd']);
    },
  );

  testWidgets('apply, dismiss, live updates and clear filters', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('Filters');
    await tap('All time');
    await tap('Expense');
    await tap('All categories');
    await tap('Food');
    await tap('All wallets');
    await tap('Bank (archived)');
    await tap('Apply filters');
    expect(find.text('Bank · 23:59'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);
    expect(find.textContaining('00:00'), findsNothing);
    expect(
      tester
          .widget<TransactionsTabContent>(find.byType(TransactionsTabContent))
          .transactions,
      hasLength(2),
    );
    expect(
      tester
          .widget<TransactionsSummaryCard>(find.byType(TransactionsSummaryCard))
          .totalExpense,
      200,
    );
    await tap('Filters');
    await tap('Reset');
    await tester.tapAt(const Offset(3, 3));
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsNothing);
    await db.transactionDao.deleteTransaction('a');
    await db.transactionDao.deleteTransaction('b');
    await tester.pumpAndSettle();
    expect(find.text('No matching transactions'), findsOneWidget);
    await tap('Clear filters');
    expect(find.byType(TabBar), findsOneWidget);
  });
}
