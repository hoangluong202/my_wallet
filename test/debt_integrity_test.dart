import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/di/injector.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/auth/presentation/home/widgets/daily_income_expense_chart.dart';
import 'package:my_wallet/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:my_wallet/features/transactions/presentation/form/transaction_payload.dart';
import 'package:my_wallet/features/transactions/presentation/list/transaction_summary_card.dart';
import 'package:my_wallet/features/transactions/presentation/list/transactions_tab_content.dart';
import 'package:my_wallet/features/transactions/presentation/model/transaction_view_data.dart';
import 'package:my_wallet/features/transactions/presentation/viewmodel/transactions_viewmodel.dart';
import 'package:my_wallet/features/wallets/data/repositories/debt_repository_impl.dart';
import 'package:my_wallet/features/wallets/data/repositories/wallet_repository_impl.dart';
import 'package:my_wallet/features/wallets/domain/debt_obligation.dart';
import 'package:my_wallet/features/wallets/domain/debt_repayment.dart';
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

  Future<void> addBank() => db.walletDao.insertWallet(
    WalletsCompanion.insert(
      id: 'bank',
      name: 'Bank',
      iconCode: 2,
      createdAt: date,
      updatedAt: date,
    ),
  );

  Future<int> balance(String wallet) async =>
      (await db.walletDao.getWalletById(wallet))!.balance;

  test('invalid principal edits preserve payments and both wallets', () async {
    await addBank();
    final id = await create('debt');
    final payment = await debts.addRepayment(
      obligationId: id,
      walletId: 'cash',
      amount: 200,
      date: date,
    );
    for (final (category, amount) in [('loan', 500), ('debt', 199)]) {
      await expectLater(
        transactions.updateTransaction(
          TransactionPayload(
            id: 'tx-debt',
            categoryId: category,
            walletId: 'bank',
            amount: amount,
            transactionDate: date,
            createdAt: date,
            updatedAt: date,
          ),
        ),
        throwsA(isA<Exception>()),
      );
      expect((await debts.watchObligations().first).single.remaining, 300);
      expect((await debts.watchRepayments(id).first).single.id, payment);
      expect(await balance('cash'), 300);
      expect(await balance('bank'), 0);
    }
  });

  testWidgets(
    'summary and monthly chart exclude principal and payment amounts',
    (tester) async {
      final id = await create('debt');
      await create('loan');
      await debts.addRepayment(
        obligationId: id,
        walletId: 'cash',
        amount: 200,
        date: date,
      );
      for (final type in ['income', 'expense']) {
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
        await transactions.createTransaction(
          TransactionPayload(
            id: 'tx-$type',
            walletId: 'cash',
            categoryId: type,
            amount: type == 'income' ? 120 : 70,
            transactionDate: date,
            createdAt: date,
            updatedAt: date,
          ),
        );
      }
      final viewModel = TransactionsViewModel(transactions);
      final items = (await transactions.getAllTransactions())
          .map(TransactionViewData.fromDomain)
          .toList();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionsTabContent(
              transactions: items,
              walletsStream: const Stream.empty(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final summary = tester.widget<TransactionsSummaryCard>(
        find.byType(TransactionsSummaryCard),
      );
      expect(summary.totalIncome, 120);
      expect(summary.totalExpense, 70);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailyIncomeExpenseChart(transactionsViewModel: viewModel),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(chart.data.barGroups.first.barRods.map((rod) => rod.toY), [
        120,
        70,
      ]);
      expect(await balance('cash'), -150);
    },
  );

  test(
    'moving and correcting a payment preserves its identity and date',
    () async {
      await addBank();
      final id = await create('loan');
      final payment = await debts.addRepayment(
        obligationId: id,
        walletId: 'cash',
        amount: 120,
        date: date,
      );
      final old = (await debts.watchRepayments(id).first).single;
      DebtRepayment edit(int amount) => DebtRepayment(
        id: payment,
        obligationId: id,
        walletId: 'bank',
        amount: amount,
        repaymentDate: old.repaymentDate,
        createdAt: old.createdAt,
        updatedAt: date,
        note: 'Correction',
      );
      await db.walletDao.setArchived('bank', true);
      await expectLater(debts.updateRepayment(edit(180)), throwsStateError);
      expect(await balance('cash'), -380);
      expect(await balance('bank'), 0);
      await db.walletDao.setArchived('bank', false);
      await debts.updateRepayment(edit(180));
      expect(await balance('cash'), -500);
      expect(await balance('bank'), 180);
      await db.walletDao.setArchived('bank', true);
      await debts.updateRepayment(edit(90));
      expect(await balance('bank'), 90);
      final latest = (await debts.watchRepayments(id).first).single;
      expect(latest.id, payment);
      expect(latest.repaymentDate, date);
      expect(latest.walletName, 'Bank');
      expect(latest.note, 'Correction');
      expect((await debts.watchObligations().first).single.remaining, 410);
      await debts.deleteRepayment(payment);
      expect(await balance('bank'), 0);
      expect(await balance('cash'), -500);
    },
  );

  for (final type in ['debt', 'loan']) {
    final sign = type == 'debt' ? 1 : -1;
    test(
      'deleting a $type reverses each wallet after moving the principal',
      () async {
        await addBank();
        await db.walletDao.updateBalance('cash', 800);
        await db.walletDao.updateBalance('bank', 40);
        final id = await create(type);
        final payment = await debts.addRepayment(
          obligationId: id,
          walletId: 'cash',
          amount: 175,
          date: date,
          note: 'First',
        );
        final newDate = date.add(const Duration(days: 2));
        await db.walletDao.setArchived('cash', true);
        await transactions.updateTransaction(
          TransactionPayload(
            id: 'tx-$type',
            categoryId: type,
            walletId: 'bank',
            amount: 600,
            transactionDate: newDate,
            createdAt: date,
            updatedAt: newDate,
            note: 'Moved',
          ),
        );
        final wallets = WalletRepositoryImpl(db);
        expect((await db.walletDao.getWalletById('cash'))!.isArchived, isTrue);
        await expectLater(
          wallets.deleteWallet('cash'),
          throwsA(isA<Exception>()),
        );
        expect(await balance('cash'), 800 - sign * 175);
        expect(await balance('bank'), 40 + sign * 600);
        final next = await debts.addRepayment(
          obligationId: id,
          walletId: 'bank',
          amount: 125,
          date: newDate,
        );
        final history = await debts.watchRepayments(id).first;
        expect(history.map((p) => p.id), [next, payment]);
        expect(history.map((p) => p.walletName), ['Bank', 'Cash']);
        expect(history.last.note, 'First');
        final item = (await debts.watchObligations().first).single;
        expect(item.remaining, 300);
        expect(item.walletName, 'Bank');
        expect(item.note, 'Moved');
        expect(item.createdAt, newDate);
        expect(await balance('bank'), 40 + sign * 475);

        final detail = StreamIterator(
          TransactionsViewModel(transactions).watchTransactionById('tx-$type'),
        );
        addTearDown(detail.cancel);
        expect(await detail.moveNext(), isTrue);
        expect(detail.current?.amount, 600);
        await debts.deleteObligation(id);
        expect(await detail.moveNext(), isTrue);
        expect(detail.current, isNull);
        expect(await debts.watchRepayments(id).first, isEmpty);
        expect(await db.debtDao.getObligation(id), isNull);
        expect(await db.transactionDao.getTransactionById('tx-$type'), isNull);
        await expectLater(debts.deleteObligation(id), throwsStateError);
        expect(await balance('cash'), 800);
        expect(await balance('bank'), 40);
        expect((await db.walletDao.getWalletById('cash'))!.isArchived, isTrue);
        await wallets.deleteWallet('cash');
        expect(await db.walletDao.getWalletById('cash'), isNull);
      },
    );

    test('deleting an unpaid $type preserves another principal', () async {
      final id = await create(type);
      final other = await create(type == 'debt' ? 'loan' : 'debt');
      await debts.deleteObligation(id);
      expect(await balance('cash'), -sign * 500);
      expect((await db.debtDao.getAllObligations()).single.id, other);
      expect(await db.transactionDao.getTransactionById('tx-$type'), isNull);
    });

    testWidgets('confirm or cancel deleting a fully settled $type', (
      tester,
    ) async {
      await db.customStatement('PRAGMA foreign_keys = ON');
      final id = await create(type);
      for (final amount in [150, 350]) {
        await debts.addRepayment(
          obligationId: id,
          walletId: 'cash',
          amount: amount,
          date: date,
        );
      }
      await showDebts(tester);
      expect(find.text('Remaining: 0'), findsOneWidget);
      expect(
        find.text(type == 'debt' ? 'Repaid: 500' : 'Collected: 500'),
        findsOneWidget,
      );
      expect(find.textContaining('Cash ·'), findsNWidgets(3));
      await tester.tap(find.byTooltip('Delete $type'));
      await tester.pumpAndSettle();
      expect(find.textContaining('all its payments'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await db.debtDao.getRepayments(id), hasLength(2));
      expect(await transactions.getTransactionById('tx-$type'), isNotNull);
      await tester.tap(find.byTooltip('Delete $type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('No debts or loans recorded'), findsOneWidget);
      expect(await db.debtDao.getRepayments(id), isEmpty);
      expect(await transactions.getTransactionById('tx-$type'), isNull);
      expect(await balance('cash'), 0);
    });
  }

  test(
    'failed final delete rolls back the balance and all payment history',
    () async {
      final id = await create('loan');
      final payment = await debts.addRepayment(
        obligationId: id,
        walletId: 'cash',
        amount: 175,
        date: date,
      );
      await db.customStatement('''
      CREATE TRIGGER prevent_delete BEFORE DELETE ON transactions
      BEGIN SELECT RAISE(ABORT, 'fixture error'); END
    ''');
      await expectLater(debts.deleteObligation(id), throwsA(isA<Exception>()));
      expect((await debts.watchObligations().first).single.remaining, 325);
      expect((await debts.watchRepayments(id).first).single.id, payment);
      expect(await transactions.getTransactionById('tx-loan'), isNotNull);
      expect(await balance('cash'), -325);
    },
  );

  test(
    'missing payment wallet and mismatched principal cannot change balances',
    () async {
      await addBank();
      final id = await create('debt');
      await debts.addRepayment(
        obligationId: id,
        walletId: 'bank',
        amount: 150,
        date: date,
      );
      await db.walletDao.deleteWallet('bank');
      expect(
        (await debts.watchObligations().first).single.missingLink,
        MissingDebtLink.paymentWallet,
      );
      await expectLater(debts.deleteObligation(id), throwsStateError);
      await db.customStatement(
        "UPDATE transactions SET amount = 800 WHERE id = 'tx-debt'",
      );
      expect(
        (await debts.watchObligations().first).single.missingLink,
        MissingDebtLink.inconsistentPrincipal,
      );
      await expectLater(debts.deleteObligation(id), throwsStateError);
      expect(await balance('cash'), 500);
      expect((await debts.watchRepayments(id).first).single.amount, 150);
    },
  );

  testWidgets('deleting one payment updates remaining, history and wallet', (
    tester,
  ) async {
    final id = await create('loan');
    await debts.addRepayment(
      obligationId: id,
      walletId: 'cash',
      amount: 175,
      date: date,
    );
    await showDebts(tester);
    await tester.tap(find.byTooltip('Delete repayment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await balance('cash'), -325);
    await tester.tap(find.byTooltip('Delete repayment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(await balance('cash'), -500);
    expect(find.text('Remaining: 500'), findsOneWidget);
    expect(find.text('175'), findsNothing);
    expect(find.text('Record collection'), findsOneWidget);
    expect(await db.debtDao.getRepayments(id), isEmpty);
    expect(await transactions.getTransactionById('tx-loan'), isNotNull);
  });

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
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    await db.walletDao.setArchived('cash', false);
    await tester.pumpAndSettle();
    expect(find.text('Cash'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Remaining: 375'), findsOneWidget);
    expect((await db.debtDao.getRepayments(id)).single.amount, 125);
  });

  Future<void> selectWallet(WidgetTester tester, String name) async {
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
  }

  testWidgets('cancel a wallet change on an archived payment', (tester) async {
    final id = await create('loan');
    await addBank();
    await debts.addRepayment(
      obligationId: id,
      walletId: 'bank',
      amount: 100,
      date: date,
    );
    await db.walletDao.setArchived('bank', true);
    await showDebts(tester);
    await tester.tap(find.byTooltip('Edit repayment'));
    await tester.pumpAndSettle();
    expect(find.text('Bank (archived)'), findsOneWidget);
    await selectWallet(tester, 'Cash');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await db.debtDao.getRepayments(id)).single.walletId, 'bank');
    expect(await balance('cash'), -500);
    expect(await balance('bank'), 100);
  });

  testWidgets(
    'an archived principal wallet requires an explicit active choice',
    (tester) async {
      final id = await create('debt');
      await addBank();
      await db.walletDao.setArchived('cash', true);
      await showDebts(tester);
      await tester.tap(find.text('Record repayment'));
      await tester.pumpAndSettle();
      expect(find.text('Select a wallet'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '100');
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Wallet'));
      await tester.pumpAndSettle();
      expect(find.text('Cash'), findsNothing);
      await tester.tap(find.text('Bank'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect((await db.debtDao.getRepayments(id)).single.walletId, 'bank');
      expect(await balance('cash'), 500);
      expect(await balance('bank'), -100);
    },
  );

  for (final type in ['debt', 'loan']) {
    testWidgets('choose and edit the payment wallet for a $type', (
      tester,
    ) async {
      final id = await create(type);
      await addBank();
      await showDebts(tester);
      final record = find.text(
        type == 'debt' ? 'Record repayment' : 'Record collection',
      );
      final sign = type == 'debt' ? 1 : -1;
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(find.text('Cash'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '150');
      await selectWallet(tester, 'Bank');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final payment = (await db.debtDao.getRepayments(id)).single;
      expect(payment.walletId, 'bank');
      expect(payment.amount, 150);
      expect(await balance('cash'), sign * 500);
      expect(await balance('bank'), -sign * 150);
      expect(find.text('Remaining: 350'), findsOneWidget);
      expect(find.textContaining('Bank ·'), findsOneWidget);

      // A new payment follows the principal again, not the last payment.
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(find.text('Cash'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit repayment'));
      await tester.pumpAndSettle();
      expect(find.text('Bank'), findsOneWidget);
      await selectWallet(tester, 'Cash');
      await tester.enterText(find.byType(TextField), '200');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final edited = (await db.debtDao.getRepayments(id)).single;
      expect(edited.id, payment.id);
      expect(edited.walletId, 'cash');
      expect(edited.amount, 200);
      expect(await balance('cash'), sign * 300);
      expect(await balance('bank'), 0);
      expect(find.textContaining('Bank ·'), findsNothing);
      expect(find.text('Remaining: 300'), findsOneWidget);
    });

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
