import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:my_wallet/features/transactions/presentation/form/transaction_payload.dart';
import 'package:my_wallet/features/transactions/presentation/viewmodel/transactions_viewmodel.dart';
import 'package:my_wallet/features/wallets/data/repositories/debt_repository_impl.dart';
import 'package:my_wallet/features/wallets/domain/debt_repayment.dart';

void main() {
  late AppDatabase database;
  late TransactionRepositoryImpl repository;
  final now = DateTime(2026, 1, 1);

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = TransactionRepositoryImpl(database);
  });

  tearDown(() async => database.close());

  Future<void> seed({int balance = 1000}) async {
    await database.walletDao.insertWallet(
      WalletsCompanion.insert(
        id: 'wallet',
        name: 'Main wallet',
        balance: Value(balance),
        iconCode: 1,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.categoryDao.insertCategory(
      CategoriesCompanion.insert(
        id: 'expense',
        name: 'Food',
        iconCode: 1,
        type: CategoryType.expense.name,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.categoryDao.insertCategory(
      CategoriesCompanion.insert(
        id: 'income',
        name: 'Salary',
        iconCode: 1,
        type: CategoryType.income.name,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  TransactionPayload payload({
    required int amount,
    String category = 'expense',
    String walletId = 'wallet',
  }) => TransactionPayload(
    id: 'transaction',
    categoryId: category,
    walletId: walletId,
    amount: amount,
    transactionDate: now,
    createdAt: now,
    updatedAt: now,
  );

  test(
    'moving an expense rolls back on archive and succeeds after restore',
    () async {
      await seed();
      await database.walletDao.insertWallet(
        WalletsCompanion.insert(
          id: 'other',
          name: 'Other',
          iconCode: 1,
          balance: const Value(100),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.createTransaction(payload(amount: 250));
      await database.walletDao.setArchived('other', true);
      final moved = payload(amount: 300, walletId: 'other');
      await expectLater(
        repository.updateTransaction(moved),
        throwsA(isA<Exception>()),
      );
      Future<int> balance(String id) async =>
          (await database.walletDao.getWalletById(id))!.balance;
      expect(await balance('wallet'), 750);
      expect(await balance('other'), 100);
      expect(
        (await database.transactionDao.getTransactionById(
          'transaction',
        ))!.transaction.walletId,
        'wallet',
      );
      await database.walletDao.setArchived('other', false);
      await repository.updateTransaction(moved);
      expect(await balance('wallet'), 1000);
      expect(await balance('other'), -200);
      await repository.deleteTransaction('transaction');
      expect(await balance('other'), 100);
    },
  );

  test(
    'non-positive amounts cannot create or overwrite a transaction',
    () async {
      await seed();
      for (final amount in [0, -100]) {
        await expectLater(
          repository.createTransaction(payload(amount: amount)),
          throwsArgumentError,
        );
      }
      await repository.createTransaction(payload(amount: 250));
      for (final amount in [0, -100]) {
        await expectLater(
          repository.updateTransaction(payload(amount: amount)),
          throwsArgumentError,
        );
      }
      expect(
        (await database.transactionDao.getTransactionById(
          'transaction',
        ))!.transaction.amount,
        250,
      );
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 750);
    },
  );

  test(
    'create, update and delete apply and reverse balance effects once',
    () async {
      await seed();

      await repository.createTransaction(payload(amount: 250));
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 750);

      await repository.updateTransaction(
        payload(amount: 400, category: 'income'),
      );
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 1400);

      await repository.deleteTransaction('transaction');
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 1000);
    },
  );

  test('expense may reduce wallet balance below zero', () async {
    await seed(balance: 100);

    await repository.createTransaction(payload(amount: 250));

    expect((await database.walletDao.getWalletById('wallet'))!.balance, -150);
  });

  test('debt and loan do not change income or expense totals', () async {
    await seed();
    await database.categoryDao.insertCategory(
      CategoriesCompanion.insert(
        id: 'debt',
        name: 'Borrowed',
        iconCode: 1,
        type: CategoryType.debt.name,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.categoryDao.insertCategory(
      CategoriesCompanion.insert(
        id: 'loan',
        name: 'Lent',
        iconCode: 1,
        type: CategoryType.loan.name,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repository.createTransaction(payload(amount: 500, category: 'debt'));
    await repository.createTransaction(
      TransactionPayload(
        id: 'loan-tx',
        categoryId: 'loan',
        walletId: 'wallet',
        amount: 200,
        transactionDate: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final daily = await repository.getDailyIncomeExpenseByMonth(2026, 1);
    expect(daily[1], {'income': 0, 'expense': 0});
    expect(await repository.getCategoryExpensesByMonth(2026, 1), isEmpty);
  });

  test(
    'child expense rolls into parent category without adding a second slice',
    () async {
      await seed();
      await database.categoryDao.insertCategory(
        CategoriesCompanion.insert(
          id: 'food-child',
          name: 'Groceries',
          iconCode: 1,
          type: CategoryType.expense.name,
          parentCategoryId: const Value('expense'),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.createTransaction(
        TransactionPayload(
          id: 'child-expense',
          categoryId: 'food-child',
          walletId: 'wallet',
          amount: 75,
          transactionDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(await repository.getCategoryExpensesByMonth(2026, 1), {
        'Food': 75,
      });
      final drillDown = await TransactionsViewModel(
        repository,
      ).watchCategoryTransactionsByMonth('Food', 2026, 1).first;
      expect(drillDown, hasLength(1));
      expect(drillDown.single.category.name, 'Groceries');
    },
  );

  test(
    'debt repayment updates outstanding and wallet balance on edit and delete',
    () async {
      await seed();
      await database.categoryDao.insertCategory(
        CategoriesCompanion.insert(
          id: 'debt',
          name: 'Borrowed',
          iconCode: 1,
          type: CategoryType.debt.name,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.createTransaction(
        payload(amount: 500, category: 'debt'),
      );
      final debtRepository = DebtRepositoryImpl(database);
      final obligation = (await debtRepository.watchObligations().first).single;
      final repaymentId = await debtRepository.addRepayment(
        obligationId: obligation.id,
        walletId: 'wallet',
        amount: 200,
        date: now,
      );
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 1300);
      expect(
        (await debtRepository.watchObligations().first).single.remaining,
        300,
      );
      await expectLater(
        repository.deleteTransaction('transaction'),
        throwsA(isA<Exception>()),
      );

      await expectLater(
        debtRepository.addRepayment(
          obligationId: obligation.id,
          walletId: 'wallet',
          amount: 301,
          date: now,
        ),
        throwsA(isA<StateError>()),
      );
      final repayment =
          (await debtRepository.watchRepayments(obligation.id).first).single;
      await debtRepository.updateRepayment(
        DebtRepayment(
          id: repayment.id,
          obligationId: repayment.obligationId,
          walletId: repayment.walletId,
          amount: 100,
          repaymentDate: repayment.repaymentDate,
          note: null,
          createdAt: repayment.createdAt,
          updatedAt: now,
        ),
      );
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 1400);
      expect(
        (await debtRepository.watchObligations().first).single.remaining,
        400,
      );

      await debtRepository.deleteRepayment(repaymentId);
      expect((await database.walletDao.getWalletById('wallet'))!.balance, 1500);
      expect(
        (await debtRepository.watchObligations().first).single.remaining,
        500,
      );
    },
  );
}
