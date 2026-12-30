import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:my_wallet/features/transactions/presentation/form/transaction_payload.dart';
import 'package:my_wallet/features/wallets/data/repositories/debt_repository_impl.dart';
import 'package:my_wallet/features/wallets/domain/debt_obligation.dart';
import 'package:my_wallet/features/wallets/presentation/list/debt_loans_page.dart';

void main() {
  late AppDatabase db;
  late TransactionRepositoryImpl transactions;
  late DebtRepositoryImpl debts;
  final date = DateTime(2026, 12, 1);

  late Directory temp;
  void open() {
    db = AppDatabase.forTesting(
      DatabaseConnection(
        NativeDatabase(File('${temp.path}/fixture.db')),
        closeStreamsSynchronously: true,
      ),
    );
    transactions = TransactionRepositoryImpl(db);
    debts = DebtRepositoryImpl(db);
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('debt-test-');
    open();
    await db.customStatement('PRAGMA foreign_keys = OFF');
    await db.walletDao.insertWallet(
      WalletsCompanion.insert(
        id: 'cash',
        name: 'Cash',
        iconCode: 1,
        createdAt: date,
        updatedAt: date,
      ),
    );
    for (final type in ['debt', 'loan']) {
      await db.categoryDao.insertCategory(
        CategoriesCompanion.insert(
          id: type,
          name: type,
          type: type,
          iconCode: 1,
          createdAt: date,
          updatedAt: date,
        ),
      );
    }
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<String> create(String type) async {
    await transactions.createTransaction(
      TransactionPayload(
        id: 'tx-$type',
        walletId: 'cash',
        categoryId: type,
        amount: 500,
        transactionDate: date,
        createdAt: date,
        updatedAt: date,
      ),
    );
    return (await db.debtDao.getByPrincipalTransaction('tx-$type'))!.id;
  }

  test('a missing principal does not break the other loan', () async {
    final debtId = await create('debt');
    final loanId = await create('loan');
    await db.transactionDao.deleteTransaction('tx-debt');
    final items = await debts.watchObligations().first;
    expect(
      items.singleWhere((item) => item.id == debtId).missingLink,
      MissingDebtLink.transaction,
    );
    expect(items.singleWhere((item) => item.id == loanId).remaining, 500);
    await debts.addRepayment(
      obligationId: loanId,
      walletId: 'cash',
      amount: 100,
      date: date,
    );
    expect((await db.walletDao.getWalletById('cash'))!.balance, 100);
  });

  test(
    'deleting an unpaid principal also removes its obligation without cascades',
    () async {
      await create('debt');
      await transactions.deleteTransaction('tx-debt');
      expect(await db.debtDao.getAllObligations(), isEmpty);
      expect((await db.walletDao.getWalletById('cash'))!.balance, 0);
    },
  );

  test(
    'a v13 upgrade preserves incomplete repayment history and balances without guessing links',
    () async {
      final id = await create('debt');
      final repaymentId = await debts.addRepayment(
        obligationId: id,
        walletId: 'cash',
        amount: 200,
        date: date,
      );
      await db.transactionDao.deleteTransaction('tx-debt');
      // An unrelated legacy transaction is not evidence of a matching principal.
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'legacy',
          walletId: 'cash',
          categoryId: 'debt',
          amount: 500,
          transactionDate: date,
          createdAt: date,
          updatedAt: date,
        ),
      );
      // The only schema change between v13 and v14 was budget_revisions.
      await db.customStatement('DROP TABLE budget_revisions');
      await db.customStatement('PRAGMA user_version = 13');
      await db.close();
      open();

      final item = (await debts.watchObligations().first).single;
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
          'user_version',
        ),
        14,
      );
      expect(item.missingLink, MissingDebtLink.transaction);
      expect(item.walletId, isNull);
      expect(item.repaid, 200);
      expect(item.principalTransactionId, 'tx-debt');
      expect(await db.debtDao.getByPrincipalTransaction('legacy'), isNull);
      final repayment = (await debts.watchRepayments(id).first).single;
      await expectLater(
        debts.addRepayment(
          obligationId: id,
          walletId: 'cash',
          amount: 50,
          date: date,
        ),
        throwsStateError,
      );
      await expectLater(debts.updateRepayment(repayment), throwsStateError);
      await expectLater(debts.deleteRepayment(repaymentId), throwsStateError);
      expect((await db.debtDao.getRepayments(id)).single.amount, 200);
      expect((await db.walletDao.getWalletById('cash'))!.balance, 300);
      expect((await db.select(db.transactions).getSingle()).id, 'legacy');
    },
  );

  test('distinguishes a missing category from a missing wallet', () async {
    await create('loan');
    await db.categoryDao.deleteCategory('loan');
    final missingCategory = (await debts.watchObligations().first).single;
    expect(missingCategory.missingLink, MissingDebtLink.category);
    expect(missingCategory.walletId, 'cash');
    await db.walletDao.deleteWallet('cash');
    final missingWallet = (await debts.watchObligations().first).single;
    expect(missingWallet.missingLink, MissingDebtLink.wallet);
    expect(missingWallet.walletId, isNull);
  });

  test('a live list updates after repayment and principal deletion', () async {
    await db.customStatement('PRAGMA foreign_keys = ON');
    final id = await create('debt');
    final stream = StreamIterator(debts.watchObligations());
    addTearDown(stream.cancel);
    expect(await stream.moveNext(), isTrue);
    expect(stream.current.single.remaining, 500);
    final repaymentId = await debts.addRepayment(
      obligationId: id,
      walletId: 'cash',
      amount: 150,
      date: date,
    );
    expect(await stream.moveNext(), isTrue);
    expect(stream.current.single.remaining, 350);
    await debts.deleteRepayment(repaymentId);
    expect(await stream.moveNext(), isTrue);
    expect(stream.current.single.remaining, 500);
    await transactions.deleteTransaction('tx-debt');
    expect(await stream.moveNext(), isTrue);
    expect(stream.current, isEmpty);
  });

  Future<void> showDebts(WidgetTester tester) async {
    await setupDependencies(database: db);
    addTearDown(() => getIt.reset());

    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: DebtLoansPage()));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 4),
    );
  }

  testWidgets(
    'opening the page deletes only empty records missing a principal',
    (tester) async {
      final orphan = await create('debt');
      final intact = await create('loan');
      await db.transactionDao.deleteTransaction('tx-debt');
      await showDebts(tester);
      expect(await db.debtDao.getObligation(orphan), isNull);
      expect((await db.debtDao.getAllObligations()).single.id, intact);
      expect(find.textContaining('Original transaction missing'), findsNothing);
      expect(find.text('Record collection'), findsOneWidget);
      expect((await db.walletDao.getWalletById('cash'))!.balance, 0);
      await expectLater(debts.deleteOrphan(intact), throwsStateError);
    },
  );

  test(
    'cleanup preserves principals with missing categories or wallets',
    () async {
      final id = await create('debt');
      await db.categoryDao.deleteCategory('debt');
      await debts.deleteEmptyOrphans();
      await expectLater(debts.deleteOrphan(id), throwsStateError);
      await db.walletDao.deleteWallet('cash');
      await debts.deleteEmptyOrphans();
      await expectLater(debts.deleteOrphan(id), throwsStateError);
      expect((await db.debtDao.getAllObligations()).single.id, id);
    },
  );

  test('if removing a record fails, history is rolled back', () async {
    final id = await create('loan');
    final payment = await debts.addRepayment(
      obligationId: id,
      walletId: 'cash',
      amount: 200,
      date: date,
    );
    await db.transactionDao.deleteTransaction('tx-loan');
    await db.customStatement('''
      CREATE TRIGGER block_delete BEFORE DELETE ON debt_obligations
      BEGIN SELECT RAISE(ABORT, 'fixture error'); END
    ''');
    await expectLater(debts.deleteOrphan(id), throwsA(isA<Exception>()));
    expect((await db.debtDao.getRepayments(id)).single.id, payment);
    expect((await db.debtDao.getAllObligations()).single.id, id);
    expect((await db.walletDao.getWalletById('cash'))!.balance, -300);
  });

  testWidgets(
    'edit checks the limit, cancel keeps the payment, and saving updates the balance',
    (tester) async {
      final id = await create('debt');
      await debts.addRepayment(
        obligationId: id,
        walletId: 'cash',
        amount: 100,
        date: date,
      );
      await showDebts(tester);
      await tester.tap(find.byTooltip('Edit repayment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '501');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter 1 to 500 VND'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Remaining: 400'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit repayment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '500');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Remaining: 0'), findsOneWidget);
      expect(find.text('Record repayment'), findsNothing);
      expect((await db.debtDao.getRepayments(id)).single.amount, 500);
      expect((await db.walletDao.getWalletById('cash'))!.balance, 0);
    },
  );

  testWidgets('failed payment stays in the dialog and can be retried', (
    tester,
  ) async {
    final id = await create('loan');
    await showDebts(tester);
    await tester.tap(find.text('Record collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '125');
    await db.walletDao.setArchived('cash', true);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Active wallet not found'), findsOneWidget);
    expect(await db.debtDao.getRepayments(id), isEmpty);
    expect((await db.walletDao.getWalletById('cash'))!.balance, -500);
    await db.walletDao.setArchived('cash', false);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Remaining: 375'), findsOneWidget);
    expect((await db.debtDao.getRepayments(id)).single.amount, 125);
  });

  for (final type in ['debt', 'loan']) {
    testWidgets('save a $type payment with the keyboard open', (tester) async {
      final id = await create(type);
      await showDebts(tester);
      await tester.tap(
        find.text(type == 'debt' ? 'Record repayment' : 'Record collection'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '125');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      // A second tap before the next frame must not create a second payment.
      await tester.tap(find.text('Save'));
      await tester.pump();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Remaining: 375'), findsOneWidget);
      expect((await db.debtDao.getRepayments(id)).single.amount, 125);
      expect(
        (await db.walletDao.getWalletById('cash'))!.balance,
        type == 'debt' ? 375 : -375,
      );
    });
  }

  testWidgets(
    'an incomplete record preserves history until confirmed deletion',
    (tester) async {
      final id = await create('debt');
      await create('loan');
      await debts.addRepayment(
        obligationId: id,
        walletId: 'cash',
        amount: 125,
        date: date,
      );
      await db.transactionDao.deleteTransaction('tx-debt');
      await showDebts(tester);
      expect(
        find.text('Original transaction missing. Payment history only.'),
        findsOneWidget,
      );
      expect(find.text('125'), findsOneWidget);
      expect(find.byTooltip('Edit repayment'), findsNothing);
      expect(find.byTooltip('Delete repayment'), findsNothing);
      expect(find.text('Record repayment'), findsNothing);
      expect(find.text('Record collection'), findsOneWidget);
      expect(find.text('Remaining: 500'), findsOneWidget);
      await tester.tap(find.text('Delete record'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect((await db.debtDao.getRepayments(id)).single.amount, 125);
      await tester.tap(find.text('Delete record'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Original transaction missing'), findsNothing);
      expect(find.text('Record collection'), findsOneWidget);
      expect(await db.debtDao.getObligation(id), isNull);
      expect(await db.debtDao.getRepayments(id), isEmpty);
      expect((await db.walletDao.getWalletById('cash'))!.balance, -125);
    },
  );
}
