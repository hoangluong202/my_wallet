import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/transactions/presentation/list/transactions_page.dart';
import 'package:my_wallet/features/transactions/presentation/list/transaction_item_card.dart';

import 'package:my_wallet/features/transactions/presentation/viewmodel/transactions_viewmodel.dart';
import 'package:my_wallet/features/transactions/presentation/list/transaction_summary_card.dart';
import 'package:my_wallet/features/transactions/presentation/list/transactions_tab_content.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: db);
    await db.customStatement(
      "INSERT INTO wallets VALUES ('w','Cash',0,1,0,1,1)",
    );
    await db.customStatement(
      "INSERT INTO categories VALUES ('c','Food',1,'expense',NULL,NULL,1,1)",
    );
    final now = DateTime.now();
    await db.transaction(() async {
      for (int i = 0; i <= 60; i++) {
        final date =
            DateTime(now.year, now.month - i, 1).millisecondsSinceEpoch ~/ 1000;
        await db.customStatement(
          "WITH RECURSIVE seq(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<100) INSERT INTO transactions SELECT '$i-'||n,'c','w',100,NULL,$date+n,1,1 FROM seq",
        );
      }
    });
  });
  tearDown(() async {
    await getIt.reset();
    await db.close();
  });
  testWidgets('open transaction history and browse months', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Increase with --dart-define=OPEN_RUNS=4 for repeatable manual measurements.
    for (
      var i = 0;
      i < const int.fromEnvironment('OPEN_RUNS', defaultValue: 1);
      i++
    ) {
      final timer = Stopwatch()..start();
      await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
      await tester.pumpAndSettle();
      timer.stop();
      final cards = find.byType(TransactionItemCard);
      debugPrint(
        'open: ${timer.elapsedMilliseconds} ms, mounted: ${cards.evaluate().length}',
      );
      expect(cards, findsWidgets);
      expect(cards.evaluate().length, lessThan(20));
      expect(
        tester
            .widget<TransactionsTabContent>(find.byType(TransactionsTabContent))
            .transactions
            .length,
        100,
      );
      expect(
        tester
            .widget<TransactionsSummaryCard>(
              find.byType(TransactionsSummaryCard),
            )
            .totalExpense,
        10000,
      );
      expect(
        tester.widget<TransactionItemCard>(cards.first).transaction.id,
        '0-100',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the visible period updates after deletion and swiping', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
    await tester.pumpAndSettle();
    await db.transactionDao.deleteTransaction('0-100');
    await tester.pumpAndSettle();
    final cards = find.byType(TransactionItemCard);
    expect(
      tester.widget<TransactionItemCard>(cards.first).transaction.id,
      '0-99',
    );
    expect(
      tester
          .widget<TransactionsSummaryCard>(find.byType(TransactionsSummaryCard))
          .totalExpense,
      9900,
    );
    await tester.fling(find.byType(TabBarView), const Offset(600, 0), 1500);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TransactionItemCard>(cards.first).transaction.id,
      '1-100',
    );
  });

  test(
    'local month boundaries separate history, current and future transactions',
    () async {
      final vm = getIt<TransactionsViewModel>();
      final now = DateTime.now();
      final current = DateTime(now.year, now.month);
      final next = DateTime(now.year, now.month + 1);
      final boundary = next.millisecondsSinceEpoch ~/ 1000;
      await db.customStatement(
        "INSERT INTO transactions VALUES ('last','c','w',1,NULL,$boundary-1,1,1),('next','c','w',1,NULL,$boundary,1,1),('later','c','w',1,NULL,$boundary+4000000,1,1)",
      );
      final history = await vm.watchPastMonths(current).first;
      expect(history.length, 60);
      expect(history.last, DateTime(current.year, current.month - 1));
      final visible = await vm.watchPeriod(current, future: false).first;
      expect(visible.length, 101);
      expect(visible.first.id, 'last');
      final future = await vm.watchPeriod(next, future: true).first;
      expect(future.map((row) => row.id), unorderedEquals(['next', 'later']));
    },
  );
}
