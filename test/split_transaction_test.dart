import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/transactions/presentation/detail/transaction_details_page.dart';
import 'package:my_wallet/features/transactions/presentation/form/transaction_payload.dart';
import 'package:my_wallet/features/transactions/presentation/model/transaction_view_data.dart';
import 'package:my_wallet/features/transactions/presentation/viewmodel/transactions_viewmodel.dart';
import 'package:my_wallet/features/transactions/data/repositories/transaction_repository.dart';

void main() {
  late AppDatabase db;
  late TransactionsViewModel vm;
  late TransactionRepository repo;
  final date = DateTime(2026, 1, 31, 23, 59, 59);

  setUp(() async {
    db = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await setupDependencies(database: db);
    repo = getIt<TransactionRepository>();
    vm = getIt<TransactionsViewModel>();
    await db.customStatement(
      "INSERT INTO wallets VALUES ('w','Cash',0,1,0,1,1)",
    );
    for (final id in ['expense', 'food', 'income', 'debt', 'loan']) {
      await db.customStatement(
        'INSERT INTO categories VALUES (?,?,1,?,NULL,NULL,1,1)',
        [id, id, id == 'food' ? 'expense' : id],
      );
    }
  });
  tearDown(() async {
    await getIt.reset();
    await db.close();
  });

  Future<TransactionViewData> seed(String type) async {
    await vm.addTransaction(
      TransactionPayload(
        id: 'tx',
        categoryId: type,
        walletId: 'w',
        amount: 101,
        note: 'original',
        transactionDate: date,
        createdAt: date,
        updatedAt: date,
      ),
    );
    return TransactionViewData.fromDomain(
      (await repo.getTransactionById('tx'))!,
    );
  }

  Future<int> balance() async =>
      (await db.walletDao.getWalletById('w'))!.balance;
  const first = (categoryId: 'expense', amount: 50, note: 'one');
  const second = (categoryId: 'food', amount: 51, note: 'two');

  test(
    'preserves original identity, dates and balance, and edits are independent',
    () async {
      final tx = await seed('expense');
      await vm.splitTransaction(tx, [first, second]);
      final all = await repo.getAllTransactions();
      expect(all, hasLength(2));
      expect(
        all.every((t) => t.wallet.id == 'w' && t.transactionDate == date),
        isTrue,
      );
      final original = all.singleWhere((t) => t.id == 'tx');
      expect(original.createdAt, date);
      expect(original.amount, 50);
      expect(original.note, 'one');
      final other = all.singleWhere((t) => t.id != 'tx');
      expect(other.category.id, 'food');
      expect(other.note, 'two');
      expect(await balance(), -101);
      await expectLater(
        vm.splitTransaction(tx, [first, second]),
        throwsStateError,
      );
      await vm.deleteTransaction(other.id);
      expect(await balance(), -50);
      expect((await repo.getTransactionById('tx'))!.amount, 50);
    },
  );

  test('three income parts retain income total', () async {
    final tx = await seed('income');
    await vm.splitTransaction(tx, [
      for (final n in [33, 34, 34])
        (categoryId: 'income', amount: n, note: null),
    ]);
    expect(await repo.getAllTransactions(), hasLength(3));
    expect(await balance(), 101);
  });

  test(
    'rejects invalid totals, amounts, categories and archived wallet',
    () async {
      final tx = await seed('expense');
      await expectLater(vm.splitTransaction(tx, [first]), throwsStateError);
      for (final part in [
        (categoryId: 'income', amount: 51, note: null),
        (categoryId: 'missing', amount: 51, note: null),
        (categoryId: 'food', amount: 0, note: null),
        (categoryId: 'food', amount: 50, note: null),
        (categoryId: 'food', amount: 52, note: null),
      ]) {
        await expectLater(
          vm.splitTransaction(tx, [first, part]),
          throwsStateError,
        );
      }
      await db.walletDao.setArchived('w', true);
      await expectLater(
        vm.splitTransaction(tx, [first, second]),
        throwsStateError,
      );
      expect((await repo.getAllTransactions()).single.amount, 101);
      expect(await balance(), -101);
    },
  );

  for (final type in ['loan', 'debt']) {
    test('rejects $type', () async {
      final tx = await seed(type);
      await expectLater(
        vm.splitTransaction(tx, [
          for (final n in [50, 51]) (categoryId: type, amount: n, note: null),
        ]),
        throwsStateError,
      );
      expect((await repo.getAllTransactions()).single.amount, 101);
    });
  }

  test(
    'rolls back original and previous inserts if the last insert fails',
    () async {
      final tx = await seed('expense');
      await db.customStatement(
        "CREATE TRIGGER fail_insert BEFORE INSERT ON transactions WHEN NEW.amount=11 BEGIN SELECT RAISE(ABORT,'test failure'); END",
      );
      await expectLater(
        vm.splitTransaction(tx, [
          first,
          (categoryId: 'food', amount: 40, note: null),
          (categoryId: 'food', amount: 11, note: null),
        ]),
        throwsA(predicate((e) => e.toString().contains('test failure'))),
      );
      final original = (await repo.getAllTransactions()).single;
      expect(original.amount, 101);
      expect(original.note, 'original');
      expect(await balance(), -101);
    },
  );

  testWidgets(
    'equal split, automatic remainder, cancellation and confirmation',
    (tester) async {
      await seed('expense');
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const TransactionDetailsPage(transactionId: 'tx'),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tap('Open');
      await tap('Split transaction');
      Finder amount(int index) => find.byKey(ValueKey('amount-$index'));
      String value(int index) =>
          tester.widget<TextField>(amount(index)).controller!.text;
      expect(value(0), '51');
      expect(value(1), '50');
      await tap('Add part');
      await tap('Split equally');
      expect([value(0), value(1), value(2)], ['34', '34', '33']);
      await tester.tap(find.byTooltip('Remove part').last);
      await tester.pumpAndSettle();
      expect(value(1), '67');
      await tester.enterText(amount(0), '102');
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.enterText(amount(0), '70');
      await tester.pumpAndSettle();
      expect(value(1), '31');
      await tap('Split into 2 transactions');
      await tap('Cancel');
      expect((await repo.getAllTransactions()).single.amount, 101);
      await tap('Split into 2 transactions');
      await tap('Split');
      expect(find.text('Open'), findsOneWidget);
      expect(
        (await repo.getAllTransactions()).map((t) => t.amount),
        unorderedEquals([70, 31]),
      );
      expect(await balance(), -101);
    },
  );
}
