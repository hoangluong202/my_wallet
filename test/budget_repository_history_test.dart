import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/database/app_database.dart';
import 'package:my_wallet/features/budget/data/repositories/budget_repository_impl.dart';
import 'package:my_wallet/features/budget/domain/budget.dart';
import 'package:my_wallet/features/categories/domain/category.dart';

void main() {
  late AppDatabase database;
  late BudgetRepositoryImpl repository;
  final createdAt = DateTime(2026, 11, 1);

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
    startDate: DateTime(2026, 11, 1),
    endDate: DateTime(2026, 11, 30),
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
        (await repository.watchBudgetsForMonth(DateTime(2026, 11)).first)
            .single
            .estimatedAmount,
        500,
      );
      expect(
        (await repository.watchBudgetsForMonth(DateTime(2026, 12)).first)
            .single
            .estimatedAmount,
        700,
      );
      expect(
        (await repository.watchBudgetsForMonth(DateTime(2027, 1)).first)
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
