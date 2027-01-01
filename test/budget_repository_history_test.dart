import 'package:drift/drift.dart' show Value;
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

  Budget inMonth(Budget item, DateTime month) => item.copyWith(
    startDate: DateTime(month.year, month.month),
    endDate: DateTime(month.year, month.month + 1, 0),
  );

  test(
    'each month has its own limit and editing history leaves other months alone',
    () async {
      await addCategory('food');
      final old = budget('old', 'food', 500);
      final today = inMonth(budget('today', 'food', 700), current);
      await repository.addBudgets([old, today]);
      await repository.updateBudget(old.copyWith(estimatedAmount: 600));
      expect(
        (await repository.watchBudgetsForMonth(previous).first)
            .single
            .estimatedAmount,
        600,
      );
      expect(
        (await repository.watchBudgetsForMonth(current).first)
            .single
            .estimatedAmount,
        700,
      );
      expect(await repository.watchBudgetsForMonth(next).first, isEmpty);
      expect((await repository.getBudgetById('old'))?.estimatedAmount, 600);
      expect(
        await repository.watchBudgetById('old', month: current).first,
        isNull,
      );
    },
  );

  test(
    'a later revision cannot extend a stored budget into another year',
    () async {
      await addCategory('food');
      final december = DateTime(2026, 12);
      final january = DateTime(2027);
      await repository.addBudget(inMonth(budget('dec', 'food', 500), december));
      await database.budgetRevisionDao.insert(
        BudgetRevisionsCompanion.insert(
          id: 'later',
          budgetId: 'dec',
          categoryId: 'food',
          effectiveMonth: january,
          amount: 750,
        ),
      );
      expect(
        (await repository.watchBudgetsForMonth(DateTime(2026, 12, 31)).first)
            .single
            .estimatedAmount,
        500,
      );
      expect(await repository.watchBudgetsForMonth(january).first, isEmpty);
      expect(
        await repository.watchBudgetsForMonth(DateTime(2027, 12)).first,
        isEmpty,
      );
      await repository.addBudget(inMonth(budget('jan', 'food', 800), january));
      expect(
        (await repository.watchBudgetsForMonth(january).first).single.id,
        'jan',
      );
      expect(
        await database.budgetRevisionDao.getForBudget('dec'),
        hasLength(2),
      );
    },
  );

  test('edits reuse a migrated revision dated within the month', () async {
    await addCategory('food');
    final item = budget('mid-month', 'food', 300).copyWith(
      startDate: DateTime(2024, 2, 10),
      endDate: DateTime(2024, 2, 29),
    );
    await database.budgetDao.insertBudget(
      BudgetsCompanion.insert(
        id: item.id,
        categoryId: 'food',
        estimatedAmount: 300,
        startDate: item.startDate,
        endDate: item.endDate,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.budgetRevisionDao.insert(
      BudgetRevisionsCompanion.insert(
        id: 'legacy-mid-month',
        budgetId: item.id,
        categoryId: 'food',
        effectiveMonth: item.startDate,
        amount: 300,
      ),
    );
    await repository.updateBudget(item.copyWith(estimatedAmount: 400));
    expect(
      (await repository.watchBudgetsForMonth(DateTime(2024, 2, 29)).first)
          .single
          .estimatedAmount,
      400,
    );
    expect(
      await database.budgetRevisionDao.getForBudget(item.id),
      hasLength(1),
    );
    expect(
      await repository.watchBudgetsForMonth(DateTime(2024, 3)).first,
      isEmpty,
    );
  });

  test(
    'legacy cross-month periods stay stored and are not shown in either month',
    () async {
      await addCategory('food');
      await database.budgetDao.insertBudget(
        BudgetsCompanion.insert(
          id: 'legacy',
          categoryId: 'food',
          estimatedAmount: 500,
          startDate: previous,
          endDate: current,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await database.budgetRevisionDao.insert(
        BudgetRevisionsCompanion.insert(
          id: 'legacy-revision',
          budgetId: 'legacy',
          categoryId: 'food',
          effectiveMonth: previous,
          amount: 500,
        ),
      );
      expect(await repository.watchBudgetsForMonth(previous).first, isEmpty);
      expect(await repository.watchBudgetsForMonth(current).first, isEmpty);
      expect(await database.budgetDao.getBudgetById('legacy'), isNotNull);
      await expectLater(
        repository.addBudget(
          budget('invalid', 'food', 200).copyWith(endDate: current),
        ),
        throwsStateError,
      );
    },
  );

  test('parent and child budgets cannot overlap in one month', () async {
    await addCategory('parent');
    await addCategory('child', parentId: 'parent');
    await repository.addBudget(budget('parent-budget', 'parent', 500));

    await expectLater(
      repository.addBudget(budget('child-budget', 'child', 250)),
      throwsA(isA<StateError>()),
    );
  });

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
        (await repository.watchBudgetById('monthly', month: current).first)
            ?.estimatedAmount,
        750,
      );
    },
  );

  test(
    'detail and conflicts use the edited category in its own month',
    () async {
      await addCategory('food');
      await addCategory('lunch', parentId: 'food');
      await addCategory('travel');
      final old = budget('old', 'food', 500);
      final today = inMonth(budget('today', 'food', 600), current);
      await repository.addBudgets([old, today]);
      await repository.updateBudget(
        today.copyWith(categoryId: 'travel', estimatedAmount: 700),
      );
      final historical = await repository
          .watchBudgetById('old', month: previous)
          .first;
      expect(historical?.category?.id, 'food');
      expect(historical?.estimatedAmount, 500);
      final edited = await repository
          .watchBudgetById('today', month: current)
          .first;
      expect(edited?.category?.id, 'travel');
      expect(edited?.estimatedAmount, 700);

      final lunch = budget('child', 'lunch', 250);
      await expectLater(repository.addBudget(lunch), throwsStateError);
      await repository.addBudget(inMonth(lunch, current));
      await expectLater(repository.updateBudget(today), throwsStateError);
      expect(
        (await repository.watchBudgetsForMonth(current).first).map(
          (b) => b.categoryId,
        ),
        unorderedEquals(['lunch', 'travel']),
      );
    },
  );

  test(
    'a future budget only blocks duplicates and parent overlaps in that month',
    () async {
      await addCategory('food');
      await addCategory('lunch', parentId: 'food');
      await repository.addBudget(inMonth(budget('child', 'lunch', 100), next));
      final parent = budget('parent', 'food', 500);
      final duplicate = budget('duplicate', 'lunch', 200);
      await expectLater(
        repository.addBudget(inMonth(parent, next)),
        throwsStateError,
      );
      await expectLater(
        repository.addBudget(inMonth(duplicate, next)),
        throwsStateError,
      );
      await repository.addBudget(parent);
      await repository.addBudget(inMonth(duplicate, current));
      expect(
        (await repository.watchBudgetsForMonth(current).first).single.id,
        'duplicate',
      );
    },
  );

  test(
    'a monthly parent budget counts direct and child expenses once and allows overspending',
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
      await repository.addBudgets([
        budget('previous', 'food', 900000),
        inMonth(budget('monthly', 'food', 1000000), current),
      ]);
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
      final plan = await model.loadPlan(next, current);
      expect(plan.selected.single.source!.spentAmount, 1100000);
      expect(plan.total, 1000000);
      expect((await model.loadPlan(current, previous)).selected, isEmpty);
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

  test(
    'copy across years skips overlaps and saves only selected limits',
    () async {
      final dec = DateTime(2026, 12);
      final jan = DateTime(2027);
      for (final id in ['food', 'rent', 'bus', 'books', 'gym']) {
        await addCategory(id);
      }
      await addCategory('lunch', parentId: 'food');
      await repository.addBudgets([
        for (final id in ['food', 'rent', 'bus', 'books'])
          inMonth(budget(id, id, 500), dec),
        inMonth(budget('existing', 'lunch', 200), jan),
        inMonth(budget('lease', 'rent', 800), jan),
      ]);
      final vm = BudgetViewModel(
        repository,
        CategoriesRepositoryImpl(database),
        TransactionRepositoryImpl(database),
      );
      addTearDown(vm.dispose);
      final draft = await vm.loadPlan(jan, dec);
      expect(
        draft.selected.map((l) => l.category.id),
        unorderedEquals(['bus', 'books']),
      );
      draft.lines.firstWhere((l) => l.category.id == 'books').selected = false;
      draft.selected.single.amount = '1.200';
      draft.add(draft.available.firstWhere((c) => c.id == 'gym'));
      draft.lines.first.amount = '300';
      expect(draft.total, 1500);
      expect(await repository.watchBudgetsForMonth(jan).first, hasLength(2));
      expect(await vm.addBudgets(draft.payloads()), isTrue);
      final saved = await repository.watchBudgetsForMonth(jan).first;
      expect(
        {for (final b in saved) b.categoryId: b.estimatedAmount},
        {'lunch': 200, 'rent': 800, 'bus': 1200, 'gym': 300},
      );
      expect(saved.firstWhere((b) => b.categoryId == 'bus').id, isNot('bus'));
      expect((await repository.getBudgetById('bus'))!.estimatedAmount, 500);
      expect((await vm.loadPlan(jan, DateTime(2025))).lines, isEmpty);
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
