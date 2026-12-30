import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/budget/data/repositories/budget_repository_impl.dart';
import 'package:my_wallet/features/budget/domain/budget.dart';
import 'package:my_wallet/features/budget/presentation/viewmodel/budget_viewmodel.dart';
import 'package:my_wallet/features/categories/data/repositories/categories_repository_impl.dart';
import 'package:my_wallet/features/categories/domain/category.dart';
import 'package:my_wallet/features/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:my_wallet/features/transactions/presentation/form/transaction_payload.dart';

void main() {
  late AppDatabase database;
  late BudgetRepositoryImpl repository;
  final now = DateTime.now();
  final current = DateTime(now.year, now.month);
  final previous = DateTime(now.year, now.month - 1);
  final next = DateTime(now.year, now.month + 1);
  final createdAt = previous;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = BudgetRepositoryImpl(database);
  });

  tearDown(() async => database.close());

  Future<void> addCategory(String id, {String? parentId}) async {
    await database.categoryDao.insertCategory(
      CategoriesCompanion.insert(
        id: id,
        name: id,
        iconCode: 1,
        type: CategoryType.expense.name,
        parentCategoryId: Value(parentId),
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );
  }

  Budget budget(String id, String categoryId, int amount) => Budget(
    id: id,
    categoryId: categoryId,
    estimatedAmount: amount,
    startDate: previous,
    endDate: DateTime(now.year, now.month, 0),
    createdAt: createdAt,
    updatedAt: createdAt,
  );

  test(
    'budget changes keep prior months and apply current value forward',
    () async {
      await addCategory('food');
      await repository.addBudget(budget('food-budget', 'food', 500));
      await repository.updateBudget(budget('food-budget', 'food', 700));

      expect(
        (await repository.watchBudgetsForMonth(previous).first)
            .single
            .estimatedAmount,
        500,
      );
      expect(
        (await repository.watchBudgetsForMonth(current).first)
            .single
            .estimatedAmount,
        700,
      );
      expect(
        (await repository.watchBudgetsForMonth(next).first)
            .single
            .estimatedAmount,
        700,
      );
    },
  );

  test(
    'parent and child budgets cannot overlap as recurring schedules',
    () async {
      await addCategory('parent');
      await addCategory('child', parentId: 'parent');
      await repository.addBudget(budget('parent-budget', 'parent', 500));

      await expectLater(
        repository.addBudget(budget('child-budget', 'child', 250)),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'editing in the start month updates one revision, including repeated edits',
    () async {
      await addCategory('food');
      final initial = budget('monthly', 'food', 500).copyWith(
        startDate: current,
        endDate: DateTime(now.year, now.month + 1, 0),
      );
      await repository.addBudget(initial);
      await repository.updateBudget(initial.copyWith(estimatedAmount: 600));
      await repository.updateBudget(initial.copyWith(estimatedAmount: 750));
      expect(await repository.watchBudgetsForMonth(previous).first, isEmpty);
      expect(
        (await database.budgetRevisionDao.getForBudget(
          'monthly',
        )).single.amount,
        750,
      );
      expect(
        (await repository.watchBudgetById('monthly', month: next).first)
            ?.estimatedAmount,
        750,
      );
    },
  );

  test(
    'budget detail and overlap checks use the category effective in each month',
    () async {
      await addCategory('food');
      await addCategory('lunch', parentId: 'food');
      await addCategory('travel');
      await repository.addBudget(budget('monthly', 'food', 500));
      await repository.updateBudget(budget('monthly', 'travel', 700));
      final old = await repository
          .watchBudgetById('monthly', month: previous)
          .first;
      expect(old?.category?.id, 'food');
      expect(old?.estimatedAmount, 500);
      expect(
        (await repository.watchBudgetById('monthly').first)?.category?.id,
        'travel',
      );
      final lunch = budget('child', 'lunch', 250);
      await expectLater(repository.addBudget(lunch), throwsStateError);
      await repository.addBudget(
        lunch.copyWith(
          startDate: current,
          endDate: DateTime(now.year, now.month + 1, 0),
        ),
      );
      expect(
        (await repository.watchBudgetsForMonth(next).first).map(
          (b) => b.categoryId,
        ),
        unorderedEquals(['lunch', 'travel']),
      );
    },
  );

  test('a future schedule cannot overlap a new recurring budget', () async {
    await addCategory('food');
    await addCategory('lunch', parentId: 'food');
    await repository.addBudget(
      budget('child', 'lunch', 100).copyWith(
        startDate: next,
        endDate: DateTime(next.year, next.month + 1, 0),
      ),
    );
    await expectLater(
      repository.addBudget(budget('parent', 'food', 500)),
      throwsStateError,
    );
    await expectLater(
      repository.addBudget(budget('duplicate', 'lunch', 200)),
      throwsStateError,
    );
    expect(await repository.watchBudgetsForMonth(current).first, isEmpty);
  });

  test(
    'a recurring parent budget counts direct and child expenses once and allows overspending',
    () async {
      await addCategory('food');
      await addCategory('lunch', parentId: 'food');
      await database.categoryDao.insertCategory(
        CategoriesCompanion.insert(
          id: 'loan',
          name: 'Loan',
          iconCode: 1,
          type: CategoryType.loan.name,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await database.walletDao.insertWallet(
        WalletsCompanion.insert(
          id: 'cash',
          name: 'Cash',
          iconCode: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repository.addBudget(budget('monthly', 'food', 1000000));
      final transactions = TransactionRepositoryImpl(database);
      final model = BudgetViewModel(
        repository,
        CategoriesRepositoryImpl(database),
        transactions,
      );
      addTearDown(model.dispose);

      Future<void> record(String category, int amount, DateTime date) async {
        await transactions.createTransaction(
          TransactionPayload(
            id: 'tx-$category-$amount',
            categoryId: category,
            walletId: 'cash',
            amount: amount,
            transactionDate: date,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await record('lunch', 10000, previous);
      await record('food', 500000, current);
      await record('loan', 750000, current);
      await record('lunch', 600000, next.subtract(const Duration(seconds: 1)));

      final summary = (await model.watchAllBudgets(current).first).single;
      expect(summary.spentAmount, 1100000);
      expect(summary.isOverBudget, isTrue);
      expect(summary.remainingAmount, -100000);
      final entries = await model.watchBudgetTransactions(summary).first;
      expect(
        entries.map((entry) => entry.amount),
        unorderedEquals([500000, 600000]),
      );
      expect(
        (await model.watchAllBudgets(previous).first).single.spentAmount,
        10000,
      );
    },
  );

  test('schema 13 migration backfills the first budget revision', () async {
    await database.close();
    final executor = NativeDatabase.memory(
      setup: (sqlite) {
        sqlite.execute(
          'CREATE TABLE categories (id TEXT PRIMARY KEY NOT NULL)',
        );
        sqlite.execute('''
          CREATE TABLE budgets (
            id TEXT PRIMARY KEY NOT NULL,
            category_id TEXT NOT NULL,
            estimated_amount INTEGER NOT NULL,
            start_date INTEGER NOT NULL,
            end_date INTEGER NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        sqlite.execute("INSERT INTO categories (id) VALUES ('food')");
        sqlite.execute('''
          INSERT INTO budgets
            (id, category_id, estimated_amount, start_date, end_date, created_at, updated_at)
          VALUES ('legacy-budget', 'food', 850, 1793491200000, 1796083200000, 1, 1)
        ''');
        sqlite.execute('PRAGMA user_version = 13');
      },
    );
    final migrated = AppDatabase.forTesting(executor);
    database = migrated;
    final revisions = await migrated.budgetRevisionDao.getForBudget(
      'legacy-budget',
    );

    expect(revisions, hasLength(1));
    expect(revisions.single.categoryId, 'food');
    expect(revisions.single.amount, 850);
  });

  test('schema 10 upgrades through all migrations without losing records', () async {
    await database.close();
    final executor = NativeDatabase.memory(
      setup: (sqlite) {
        sqlite.execute('''CREATE TABLE wallets (
          id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL,
          balance INTEGER NOT NULL DEFAULT 0, icon_code INTEGER NOT NULL,
          created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
        )''');
        sqlite.execute('''CREATE TABLE categories (
          id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL,
          icon_code INTEGER NOT NULL, type TEXT NOT NULL,
          description TEXT, parent_category_id TEXT,
          created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
        )''');
        sqlite.execute('''CREATE TABLE transactions (
          id TEXT PRIMARY KEY NOT NULL, category_id TEXT NOT NULL,
          wallet_id TEXT NOT NULL, amount INTEGER NOT NULL, note TEXT,
          transaction_date INTEGER NOT NULL, created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''');
        sqlite.execute('''CREATE TABLE budgets (
          id TEXT PRIMARY KEY NOT NULL, category_id TEXT NOT NULL,
          estimated_amount INTEGER NOT NULL, start_date INTEGER NOT NULL,
          end_date INTEGER NOT NULL, created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''');
        sqlite.execute(
          "INSERT INTO wallets VALUES ('wallet-1', 'Cash', 1200, 1, 1, 1)",
        );
        sqlite.execute(
          "INSERT INTO categories VALUES ('food', 'Food', 1, 'expense', NULL, NULL, 1, 1)",
        );
        sqlite.execute(
          "INSERT INTO transactions VALUES ('tx-1', 'food', 'wallet-1', 300, NULL, 1, 1, 1)",
        );
        sqlite.execute(
          "INSERT INTO budgets VALUES ('budget-1', 'food', 900, 1793491200000, 1796083200000, 1, 1)",
        );
        sqlite.execute('PRAGMA user_version = 10');
      },
    );
    final migrated = AppDatabase.forTesting(executor);
    database = migrated;

    final wallet = await migrated.walletDao.getWalletById('wallet-1');
    final transactionCount = await migrated
        .customSelect('SELECT COUNT(*) AS count FROM transactions')
        .getSingle();
    final revisions = await migrated.budgetRevisionDao.getForBudget('budget-1');
    final debtCount = await migrated.debtDao.getAllObligations();

    expect(wallet?.balance, 1200);
    expect(wallet?.isArchived, isFalse);
    expect(transactionCount.read<int>('count'), 1);
    expect(revisions.single.amount, 900);
    expect(debtCount, isEmpty);
  });
}
